import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { useToast } from '@/hooks/use-toast';
import { ApiError, fetchMatch, saveMatch, type MatchDetail, type MatchInput, type Player } from '@/lib/api';

const selectClass = 'flex h-10 w-full rounded-md border border-input bg-background px-3 py-2 text-sm';

type Props = {
  matchId: string;
  players: Player[];
  competitions: string[];
  onClose: () => void;
};

type DraftEvent = {
  key: string;
  event_type: 'goal' | 'penalty';
  player_id: string;
  assisting_player_id: string;
  penalty_minutes: number;
  comment: string;
  occurred_at?: string;
};

const PointsSummary = ({ events, players }: { events: DraftEvent[]; players: Player[] }) => {
  const goals = events.filter(event => event.event_type === 'goal');
  const scorers = players
    .map(player => ({
      ...player,
      goals: goals.filter(event => event.player_id === player.id).length,
      assists: goals.filter(event => event.assisting_player_id === player.id).length,
    }))
    .filter(player => player.goals || player.assists)
    .sort((a, b) => (b.goals + b.assists) - (a.goals + a.assists) || b.goals - a.goals || a.name.localeCompare(b.name, 'sv'));

  if (!scorers.length) return null;

  return (
    <section aria-labelledby="match-points-heading" className="rounded-lg bg-muted/50 p-3">
      <h2 id="match-points-heading" className="font-semibold">Poäng (mål + assist)</h2>
      <dl aria-live="polite" className="mt-2 grid gap-x-6 gap-y-1 text-sm sm:grid-cols-2">
        {scorers.map(player => (
          <div key={player.id} className="flex justify-between gap-3">
            <dt className="break-words min-w-0">{player.name}</dt>
            <dd className="font-semibold tabular-nums">{player.goals}+{player.assists}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
};

const localDateTime = (timestamp: string) => {
  const date = new Date(timestamp);
  return new Date(date.getTime() - date.getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
};

const MatchForm = ({ match, players, competitions, onClose }: Omit<Props, 'matchId'> & { match?: MatchDetail }) => {
  const queryClient = useQueryClient();
  const { toast } = useToast();
  const [startTime, setStartTime] = useState(match ? localDateTime(match.start_time) : '');
  const [opponent, setOpponent] = useState(match?.opponent ?? '');
  const [competition, setCompetition] = useState(match?.competition ?? '');
  const [homeGame, setHomeGame] = useState(match?.home_game ?? true);
  const [goalsFor, setGoalsFor] = useState(String(match?.goals_for ?? ''));
  const [goalsAgainst, setGoalsAgainst] = useState(String(match?.goals_against ?? ''));
  const [events, setEvents] = useState<DraftEvent[]>(() => match?.events.map(event => ({
    key: event.id,
    event_type: event.event_type,
    player_id: event.player_id,
    assisting_player_id: event.assisting_player_id ?? '',
    penalty_minutes: event.penalty_minutes ?? 2,
    comment: event.comment ?? '',
    occurred_at: event.occurred_at,
  })) ?? []);

  const completed = goalsFor !== '' && goalsAgainst !== '';
  const scoresRequired = goalsFor !== '' || goalsAgainst !== '' || events.length > 0;

  const save = useMutation({
    mutationFn: (input: MatchInput) => saveMatch(match?.id, input),
    onSuccess: () => {
      void queryClient.invalidateQueries({ queryKey: ['admin-data'] });
      void queryClient.invalidateQueries({ queryKey: ['matches'] });
      void queryClient.invalidateQueries({ queryKey: ['statistics'] });
      toast({ title: 'Match sparad', description: 'Resultat och händelser har sparats tillsammans.' });
      onClose();
    },
  });

  const addEvent = (eventType: DraftEvent['event_type']) => setEvents(current => [...current, {
    key: crypto.randomUUID(), event_type: eventType, player_id: '', assisting_player_id: '', penalty_minutes: 2, comment: '',
  }]);
  const updateEvent = (key: string, changes: Partial<DraftEvent>) => setEvents(current => current.map(event =>
    event.key === key ? { ...event, ...changes } : event,
  ));

  const submit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    save.mutate({
      start_time: new Date(startTime).toISOString(),
      opponent: opponent.trim(),
      competition,
      home_game: homeGame,
      status: completed ? 'completed' : 'scheduled',
      goals_for: completed ? Number(goalsFor) : null,
      goals_against: completed ? Number(goalsAgainst) : null,
      events: events.map(event => ({
        event_type: event.event_type,
        player_id: event.player_id,
        assisting_player_id: event.event_type === 'goal' ? event.assisting_player_id || null : null,
        penalty_minutes: event.event_type === 'penalty' ? event.penalty_minutes : null,
        comment: event.comment || null,
        occurred_at: event.occurred_at,
      })),
    });
  };

  return (
    <Card>
      <CardHeader><CardTitle>{match ? 'Redigera match' : 'Ny match'}</CardTitle></CardHeader>
      <CardContent>
        <form onSubmit={submit}>
          <fieldset disabled={save.isPending} className="space-y-6">
            <div className="grid gap-4 sm:grid-cols-2">
              <div>
                <Label htmlFor="match-start">Datum och tid</Label>
                <Input id="match-start" type="datetime-local" value={startTime} onChange={event => setStartTime(event.target.value)} required />
              </div>
              <div>
                <Label htmlFor="match-opponent">Motståndare</Label>
                <Input id="match-opponent" value={opponent} onChange={event => setOpponent(event.target.value)} required />
              </div>
              <div>
                <Label htmlFor="match-competition">Tävling</Label>
                <select id="match-competition" className={selectClass} value={competition} onChange={event => setCompetition(event.target.value)} required>
                  <option value="" disabled>{competitions.length ? 'Välj tävling' : 'Inga tävlingar finns ännu'}</option>
                  {competitions.map(name => <option key={name} value={name}>{name}</option>)}
                </select>
              </div>
              <div>
                <Label htmlFor="match-home">Plats</Label>
                <select id="match-home" className={selectClass} value={String(homeGame)} onChange={event => setHomeGame(event.target.value === 'true')}>
                  <option value="true">Hemma</option><option value="false">Borta</option>
                </select>
              </div>
              <div>
                <Label htmlFor="match-goals-for">Di Grönes mål</Label>
                <Input id="match-goals-for" type="number" min="0" value={goalsFor} onChange={event => setGoalsFor(event.target.value)} required={scoresRequired} />
              </div>
              <div>
                <Label htmlFor="match-goals-against">Motståndarens mål</Label>
                <Input id="match-goals-against" type="number" min="0" value={goalsAgainst} onChange={event => setGoalsAgainst(event.target.value)} required={scoresRequired} />
              </div>
            </div>
            <p className="text-sm text-muted-foreground" role="status">
              {completed
                ? 'Sparas som spelad.'
                : scoresRequired
                ? 'Ange båda lagens slutresultat för att spara matchen som spelad.'
                : 'Sparas som planerad. Ange resultat eller lägg till händelser för att registrera en spelad match.'}
            </p>
            <section aria-labelledby="match-events-heading" className="space-y-4">
              <h2 id="match-events-heading" className="text-lg font-semibold">Mål och utvisningar</h2>
              <p className="text-sm text-muted-foreground">
                Spelarstatistiken räknas från händelserna när matchen är spelad. Resultatet anges separat ovan.
                {' '}{events.filter(event => event.event_type === 'goal').length} mål registrerade.
              </p>
              {events.map((event, index) => (
                <div key={event.key} className="space-y-3 rounded-lg border p-3">
                  <div className="flex items-center justify-between gap-3">
                    <h3 className="font-medium">{event.event_type === 'goal' ? 'Mål' : 'Utvisning'} {index + 1}</h3>
                    <Button type="button" variant="ghost" size="sm" onClick={() => setEvents(current => current.filter(item => item.key !== event.key))} aria-label={`Ta bort händelse ${index + 1}`}>
                      Ta bort
                    </Button>
                  </div>
                  <div className="grid gap-3 sm:grid-cols-2">
                    <div>
                      <Label htmlFor={`player-${event.key}`}>{event.event_type === 'goal' ? 'Målskytt' : 'Utvisad spelare'}</Label>
                      <select id={`player-${event.key}`} className={selectClass} value={event.player_id} onChange={change => updateEvent(event.key, { player_id: change.target.value })} required>
                        <option value="">Välj spelare</option>
                        {players.map(player => <option key={player.id} value={player.id}>{player.name}</option>)}
                      </select>
                    </div>
                    {event.event_type === 'goal' ? (
                      <div>
                        <Label htmlFor={`assist-${event.key}`}>Assist</Label>
                        <select id={`assist-${event.key}`} className={selectClass} value={event.assisting_player_id} onChange={change => updateEvent(event.key, { assisting_player_id: change.target.value })}>
                          <option value="">Ingen assist</option>
                          {players.map(player => <option key={player.id} value={player.id}>{player.name}</option>)}
                        </select>
                      </div>
                    ) : (
                      <div>
                        <Label htmlFor={`minutes-${event.key}`}>Utvisningsminuter</Label>
                        <Input id={`minutes-${event.key}`} type="number" min="1" value={event.penalty_minutes} onChange={change => updateEvent(event.key, { penalty_minutes: Number(change.target.value) })} required />
                      </div>
                    )}
                  </div>
                  {event.event_type === 'penalty' && (
                    <div>
                      <Label htmlFor={`comment-${event.key}`}>Kommentar (valfritt)</Label>
                      <Input id={`comment-${event.key}`} value={event.comment} onChange={change => updateEvent(event.key, { comment: change.target.value })} />
                    </div>
                  )}
                </div>
              ))}
              {players.length === 0 && <p className="text-sm text-muted-foreground">Lägg till en spelare nedan innan du registrerar händelser.</p>}
              <div className="flex flex-wrap gap-3">
                <Button type="button" variant="outline" disabled={players.length === 0} onClick={() => addEvent('goal')}>Lägg till mål</Button>
                <Button type="button" variant="outline" disabled={players.length === 0} onClick={() => addEvent('penalty')}>Lägg till utvisning</Button>
              </div>
            </section>
            <PointsSummary events={events} players={players} />
            {save.isError && (
              <p role="alert" className="text-red-600 dark:text-red-400">
                {save.error.message}{' '}
                {save.error instanceof ApiError && save.error.status === 401 && <a href="/auth/login" className="underline">Logga in</a>}
              </p>
            )}
            <div className="flex flex-wrap gap-3">
              <Button type="submit">{save.isPending ? 'Sparar...' : 'Spara match'}</Button>
              <Button type="button" variant="outline" onClick={onClose}>Avbryt</Button>
            </div>
          </fieldset>
        </form>
      </CardContent>
    </Card>
  );
};

const MatchEditor = ({ matchId, players, competitions, onClose }: Props) => {
  const query = useQuery({
    queryKey: ['match', matchId],
    queryFn: () => fetchMatch(matchId),
    enabled: matchId !== 'new',
    gcTime: 0,
    refetchOnWindowFocus: false,
  });
  if (matchId !== 'new') {
    if (query.isPending) return <p role="status">Laddar match...</p>;
    if (query.isError) return <div role="alert"><p>Kunde inte hämta matchen.</p><Button variant="outline" onClick={onClose}>Tillbaka</Button></div>;
    if (query.data.statistics_in_historical_totals) {
      return <div className="space-y-3"><p>Historiska matcher är skrivskyddade här eftersom spelarstatistiken är importerad som totalsummor.</p><Button variant="outline" onClick={onClose}>Tillbaka</Button></div>;
    }
    if (query.data.status === 'cancelled') {
      return <div className="space-y-3"><p>Inställda matcher kan inte redigeras här.</p><Button variant="outline" onClick={onClose}>Tillbaka</Button></div>;
    }
    return <MatchForm match={query.data} players={players} competitions={competitions} onClose={onClose} />;
  }
  return <MatchForm players={players} competitions={competitions} onClose={onClose} />;
};

export default MatchEditor;
