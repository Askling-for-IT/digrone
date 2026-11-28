import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import Navigation from '@/components/Navigation';
import MatchEditor from '@/components/admin/MatchEditor';
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { useToast } from '@/hooks/use-toast';
import { ApiError, createPlayer, fetchMatches, fetchPlayers, fetchSession, logout, type Session } from '@/lib/api';

const statusLabels = { scheduled: 'Planerad', completed: 'Spelad', cancelled: 'Inställd' };

const AdminWorkspace = ({ session }: { session: Session }) => {
  const queryClient = useQueryClient();
  const { toast } = useToast();
  const [editing, setEditing] = useState<string | null>(null);
  const [playerName, setPlayerName] = useState('');
  const query = useQuery({
    queryKey: ['admin-data'],
    queryFn: async () => {
      const [players, matches] = await Promise.all([fetchPlayers(), fetchMatches()]);
      return { players, matches };
    },
  });
  const signOut = useMutation({
    mutationFn: logout,
    onSuccess: () => {
      queryClient.setQueryData(['session'], null);
      queryClient.removeQueries({ queryKey: ['admin-data'] });
      queryClient.removeQueries({ queryKey: ['match'] });
    },
  });
  const addPlayer = useMutation({
    mutationFn: createPlayer,
    onSuccess: () => {
      setPlayerName('');
      void queryClient.invalidateQueries({ queryKey: ['admin-data'] });
      void queryClient.invalidateQueries({ queryKey: ['statistics'] });
      toast({ title: 'Spelare tillagd' });
    },
  });

  const submitPlayer = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (playerName.trim()) addPlayer.mutate(playerName.trim());
  };

  return (
    <>
      <div className="mb-6 flex flex-wrap items-center justify-between gap-3">
        <p className="text-sm text-muted-foreground">Inloggad som {session.username}</p>
        <Button variant="outline" disabled={signOut.isPending} onClick={() => signOut.mutate()}>
          Logga ut
        </Button>
      </div>
      {signOut.isError && <p role="alert" className="mb-4 text-red-600 dark:text-red-400">Kunde inte logga ut. Försök igen.</p>}
      {query.isPending ? <p role="status">Laddar matcher och spelare...</p> : query.isError ? (
        <p role="alert">Kunde inte hämta matcher och spelare. Försök igen senare.</p>
      ) : (
        <div className="space-y-6">
          {editing !== null ? (
            <MatchEditor
              key={editing}
              matchId={editing}
              players={query.data.players}
              competitions={[...new Set(query.data.matches.map(match => match.competition))].sort((a, b) => a.localeCompare(b, 'sv'))}
              onClose={() => setEditing(null)}
            />
          ) : (
            <>
              <Button onClick={() => setEditing('new')}>Ny match</Button>
              <Card>
                <CardHeader><CardTitle>Matcher</CardTitle></CardHeader>
                <CardContent className="space-y-3">
                  {query.data.matches.length === 0 && <p className="text-muted-foreground">Inga matcher registrerade ännu.</p>}
                  {[...query.data.matches].sort((a, b) => Date.parse(b.start_time) - Date.parse(a.start_time)).map(match => (
                    <div key={match.id} className="flex flex-wrap items-center justify-between gap-3 rounded-lg border p-3">
                      <div className="min-w-0">
                        <p className="break-words font-medium">
                          {match.home_game ? `Di Gröne – ${match.opponent}` : `${match.opponent} – Di Gröne`}
                        </p>
                        <p className="text-sm text-muted-foreground">
                          {new Date(match.start_time).toLocaleString('sv-SE', { dateStyle: 'short', timeStyle: 'short' })}
                          {' · '}{match.competition}{' · '}{statusLabels[match.status]}
                        </p>
                        {match.goals_for !== null && match.goals_against !== null && (
                          <p className="text-sm">Resultat (Di Gröne – motståndare): {match.goals_for} – {match.goals_against}</p>
                        )}
                      </div>
                      {match.statistics_in_historical_totals ? (
                        <span className="text-sm text-muted-foreground">Historisk match</span>
                      ) : (
                        <Button variant="outline" onClick={() => setEditing(match.id)} aria-label={`Redigera match mot ${match.opponent}`}>
                          Redigera
                        </Button>
                      )}
                    </div>
                  ))}
                </CardContent>
              </Card>
            </>
          )}
          <Card>
            <CardHeader><CardTitle>Spelare</CardTitle></CardHeader>
            <CardContent>
              <p className="mb-4 text-sm text-muted-foreground">Lägg till nya spelare här för att kunna välja dem som målskytt, assist eller utvisad spelare.</p>
              <form onSubmit={submitPlayer} className="flex flex-wrap items-end gap-3">
                <div className="min-w-0 flex-1">
                  <Label htmlFor="new-player">Namn</Label>
                  <Input id="new-player" value={playerName} onChange={event => setPlayerName(event.target.value)} required />
                </div>
                <Button type="submit" disabled={addPlayer.isPending || !playerName.trim()}>Lägg till spelare</Button>
              </form>
              {addPlayer.isError && (
                <p role="alert" className="mt-3 text-red-600 dark:text-red-400">
                  {addPlayer.error.message}{' '}
                  {addPlayer.error instanceof ApiError && addPlayer.error.status === 401 && <a href="/auth/login" className="underline">Logga in</a>}
                </p>
              )}
            </CardContent>
          </Card>
        </div>
      )}
    </>
  );
};

const Admin = () => {
  const session = useQuery({
    queryKey: ['session'],
    queryFn: fetchSession,
    retry: false,
    refetchOnWindowFocus: false,
  });

  return (
    <div className="min-h-screen bg-background">
      <Navigation />
      <main className="container mx-auto max-w-5xl px-4 py-6 md:py-12">
        <h1 className="mb-6 text-3xl font-bold text-primary md:text-4xl">Administration</h1>
        {session.isPending ? <p role="status">Kontrollerar inloggning...</p> : session.isError ? (
          <div role="alert" className="space-y-3">
            <p>Kunde inte kontrollera din inloggning.</p>
            <Button variant="outline" onClick={() => void session.refetch()}>Försök igen</Button>
          </div>
        ) : session.data ? <AdminWorkspace session={session.data} /> : (
          <Card>
            <CardHeader><CardTitle>Logga in</CardTitle></CardHeader>
            <CardContent className="space-y-4">
              <p>Logga in för att skapa matcher och registrera resultat, mål, assist och utvisningar.</p>
              <Button asChild><a href="/auth/login">Logga in</a></Button>
            </CardContent>
          </Card>
        )}
      </main>
    </div>
  );
};

export default Admin;
