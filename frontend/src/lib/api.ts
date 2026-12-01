export type Match = {
    id: string;
    start_time: string;
    opponent: string;
    home_game: boolean;
    competition: string;
    status: 'scheduled' | 'completed' | 'cancelled';
    goals_for: number | null;
    goals_against: number | null;
    statistics_in_historical_totals: boolean;
};

export type PlayerStats = {
    player_id: string;
    name: string;
    goals: number;
    assists: number;
    points: number;
    penalty_minutes: number;
};

export type Beer = {
    player_id: string;
    name: string;
    fined_beers: number;
    paid_beers: number;
    outstanding_beers: number;
};

export type Player = {
    id: string;
    name: string;
};

export type Session = {
    subject: string;
    username: string;
    email: string;
    expires_at: string;
};

export type MatchEventInput = {
    event_type: 'goal' | 'penalty';
    player_id: string;
    assisting_player_id?: string | null;
    penalty_minutes?: number | null;
    comment?: string | null;
    occurred_at?: string;
};

export type MatchEvent = MatchEventInput & {
    id: string;
    match_id: string;
    occurred_at: string;
};

export type MatchDetail = Match & { events: MatchEvent[] };
export type MatchInput = Omit<Match, 'id' | 'statistics_in_historical_totals'> & {
    events: MatchEventInput[];
};

export class ApiError extends Error {
    constructor(public status: number) {
        super(status === 401
            ? 'Din session har gått ut. Logga in igen.'
            : 'Kunde inte spara eller hämta data. Försök igen.');
    }
}

async function request<T>(path: string, options?: RequestInit): Promise<T> {
    const response = await fetch(path, options);
    if (!response.ok) throw new ApiError(response.status);
    return response.json();
}

export async function fetchSession(): Promise<Session | null> {
    const response = await fetch('/auth/me', { cache: 'no-store' });
    if (response.status === 401) return null;
    if (!response.ok) throw new ApiError(response.status);
    return response.json();
}

export async function logout(): Promise<void> {
    const response = await fetch('/auth/logout', { method: 'POST' });
    if (!response.ok) throw new ApiError(response.status);
}

export function fetchPlayers(): Promise<Player[]> {
    return request('/api/players');
}

export function createPlayer(name: string): Promise<Player> {
    return request('/api/players', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name }),
    });
}

export function fetchMatch(id: string): Promise<MatchDetail> {
    return request(`/api/matches/${id}`);
}

export function saveMatch(id: string | undefined, input: MatchInput): Promise<MatchDetail> {
    return request(id ? `/api/matches/${id}` : '/api/matches', {
        method: id ? 'PUT' : 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(input),
    });
}

export async function fetchMatches(): Promise<Match[]> {
    const response = await fetch('/api/matches');
    if (!response.ok) {
        throw new Error('Failed to fetch matches');
    }
    return response.json();
}

export async function fetchPlayerStats(competition = ''): Promise<PlayerStats[]> {
    const filter = competition ? `?competition=${encodeURIComponent(competition)}` : '';
    const response = await fetch(`/api/statistics/players${filter}`);
    if (!response.ok) {
        throw new Error('Failed to fetch player stats');
    }
    return response.json();
}

export async function fetchBeerBalances(): Promise<Beer[]> {
    const response = await fetch('/api/statistics/beers');
    if (!response.ok) {
        throw new Error('Failed to fetch beer balances');
    }
    return response.json();
}
