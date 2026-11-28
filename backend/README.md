# Backend

Go API using chi, pgx connection pooling, and PostgreSQL. Its structure is: configuration → router → handlers → store → database.

## Run locally

Requires Go 1.25.5 or newer and Docker Compose. From `backend/`:

```sh
docker compose up -d --wait
cp .env.example .env
# Edit .env with your Keycloak realm URL and client secret before continuing.
set -a
. ./.env
set +a
go run ./cmd/api
```

The local `.env` configures the API on port **8083**, leaving port **8080** for
the frontend and **8081** for your existing local Keycloak container.
The application reads process environment variables; it does not load `.env`
automatically. The example file contains local development credentials only.
The PostgreSQL container is available on `localhost:5435`, so it can coexist
with a PostgreSQL server installed on your computer.

| Variable | Required | Default | Purpose |
| --- | --- | --- | --- |
| `DATABASE_URL` | Yes | — | PostgreSQL connection URL, including database and TLS options |
| `PORT` | No | `8081` | API listening port; local `.env` sets `8083` |
| `VERSION` | No | `0.0.1` | Version exposed by `/version` |
| `APP_URL` | No | `http://localhost:8080` | External React origin, without a trailing slash; HTTPS enables Secure cookies |
| `OIDC_ISSUER` | Yes | — | Keycloak realm URL: `https://your-keycloak-host/realms/digrone` |
| `OIDC_CLIENT_ID` | No | `digrone` | Confidential Keycloak client |
| `OIDC_CLIENT_SECRET` | Yes | — | Client secret from Keycloak; keep in `.env` |
| `OIDC_REDIRECT_URL` | No | `APP_URL` + `/auth/callback` | Login callback registered in Keycloak |

Database data persists in the Compose volume. Stop the database while keeping data:

```sh
docker compose down
```

To dispose of this development database **and permanently delete its data**:

```sh
docker compose down --volumes
```

You can instead use an existing PostgreSQL server by creating a dedicated database
and configuring `DATABASE_URL` with its credentials, port, and TLS settings.
Do not use the local credentials or `sslmode=disable` for a remote production
connection; configure the database's required TLS settings.

## Endpoints

```sh
curl http://localhost:8083/health
# {"status":"ok"}
curl http://localhost:8083/db-health
# {"status":"db ok"}
curl http://localhost:8083/version
# {"version":"0.0.1"}
```

`/health` is a process liveness check. `/db-health` checks PostgreSQL with a
2-second timeout and returns HTTP 503 when unavailable. Startup fails if
`DATABASE_URL` is missing, PostgreSQL cannot be reached, or migrations fail.
Port and connection options are passed directly to the HTTP server and database
driver; there is no separate configuration validation layer.
Keycloak discovery must also succeed at startup. SIGINT/SIGTERM trigger graceful
HTTP shutdown before the pool closes.

## Migrations

SQL files in `internal/db/migrations/` are embedded in the API binary and applied
on startup with `golang-migrate`. Its `schema_migrations` table tracks
the version and dirty state; starting the API again skips applied migrations.
Application tables will use PostgreSQL's existing `public` schema.
The initial migration records a baseline without creating application tables.
`000002_sessions` adds application sessions. `000003_players_matches_events`
adds players, matches, and statistics/fine events. `000004_event_match_links`
enforces match references for goals/penalties and forbids them for fines/payments.
`000005_historical_player_statistics` adds historical sporting totals and match
source markers. Historical records are loaded manually with the reviewed
[historical import](imports/README.md), not by the startup migrations.

Add sequential pairs such as `000006_description.up.sql` and
`000006_description.down.sql`. Never edit an already applied migration. Use
transactions for changes that PostgreSQL allows inside a transaction. The API
only migrates forward; down files are available for deliberate manual rollback
with the migration CLI. Back up data before production schema changes.

A failed migration prevents startup. Inspect and fix the database/migration state
before retrying; the API does not automatically force a version or roll back data.
The database user needs permission to create the migration tracking table and
subsequent application objects in `public`.

## Layout

- `cmd/api`: startup, HTTP server, shutdown
- `internal/config`: environment configuration
- `internal/http`: routing and HTTP middleware
- `internal/http/handlers`: HTTP request handlers
- `internal/store`: shared database access; domain queries will be added here
- `internal/db`: migration runner and embedded SQL migrations

## Players, matches, and events

- `players`: a UUID and name for each person. Player statistics are calculated
  from events rather than stored on this table.
- `matches`: kickoff time with timezone, opponent name, home/away flag,
  competition label, status (`scheduled`, `completed`, `cancelled`), and final
  goals for/against. Scores are empty until a result is recorded. Competition
  labels such as `Season 26/27` and `Power Cup 2027` are stored directly on matches.
- `events`: player, optional match, event type, optional assisting player,
  penalty minutes, number of beer cans, comment, and occurrence timestamp.

Event types and their intended fields:

| Type | Fields | Meaning |
| --- | --- | --- |
| `goal` | `match_id`, `player_id`, optional `assisting_player_id` | One goal for the scorer and one assist if specified |
| `penalty` | `match_id`, `player_id`, `penalty_minutes` | Penalty minutes for a player |
| `fine` | `player_id`, positive `num_beers`, optional `comment`, no `match_id` | Beer cans owed and the reason |
| `fine_payment` | `player_id`, positive `num_beers`, optional `comment`, no `match_id` | Beer cans paid, including partial payments |

Outstanding beer balance is the sum of fines minus the sum of payments. Total
paid is the sum of payments. Payments are separate records so paying a fine does
not erase its history. Fines and payments are always independent of matches.
Beer balances use all fine/payment events, regardless of match status. Live sporting
totals use goal and penalty events from completed, non-archived matches. Imported
historical player totals are added separately. Final match
scores are stored independently so results can be recorded without known scorers.

Foreign keys preserve player and match references. Deleting a referenced player
or match requires handling its events explicitly; events are not silently deleted.
No match rosters, appearance counts, team IDs, shirt numbers, or captain fields
are stored. Historical JSON data is not loaded automatically; see the
[historical import](imports/README.md) for source reconciliation and manual loading.

## Player API

| Method | Path | Access | Result |
| --- | --- | --- | --- |
| GET | `/api/players` | Public | Player list ordered by name; an empty list is `[]` |
| GET | `/api/players/{id}` | Public | One player |
| POST | `/api/players` | Admin session | Create a player; HTTP 201 with the player and a Location header |
| PUT | `/api/players/{id}` | Admin session | Update a player's name; return the updated player |
| DELETE | `/api/players/{id}` | Admin session | Delete an unreferenced player; HTTP 204 |

Create and update requests contain only the name:

```json
{"name":"Kim Askling"}
```

Player responses contain `id` (a database-generated UUID) and `name`. Missing
players return HTTP 404. Deletion returns HTTP 409 if the player is referenced
as a scorer, assisting player, or recipient of a penalty/fine/payment; their
event history remains intact. Writes use the same admin sessions and cross-origin
protection as the authentication endpoints.

For local browser requests, use `/api/players` through the React development
server on port 8080. The Vite proxy forwards requests to the API on port 8083.

## Match API

| Method | Path | Access | Result |
| --- | --- | --- | --- |
| GET | `/api/matches` | Public | Match summaries ordered by start time |
| GET | `/api/matches/{id}` | Public | Match details including its events |
| POST | `/api/matches` | Admin session | Create a match and optional events; HTTP 201 |
| PUT | `/api/matches/{id}` | Admin session | Update a match and optional events; HTTP 200 |

Filter the list using `?competition=Season%2026%2F27`. Empty lists are `[]`.
There is no match deletion endpoint; deletion is reserved for manual database
maintenance. Existing event foreign keys still apply to manual deletions.

Match save requests contain the complete match fields and may include events:

```json
{
  "start_time": "2026-11-22T13:00:00+01:00",
  "opponent": "Opponent name",
  "home_game": true,
  "competition": "Season 26/27",
  "status": "completed",
  "goals_for": 2,
  "goals_against": 1,
  "events": [
    {
      "event_type": "goal",
      "player_id": "<scorer-player-uuid>",
      "assisting_player_id": "<assisting-player-uuid>"
    },
    {
      "event_type": "penalty",
      "player_id": "<player-uuid>",
      "penalty_minutes": 2
    }
  ]
}
```

Replace the placeholders with existing player UUIDs. Status defaults to
`scheduled`; use `completed` explicitly when saving a final result, and provide
both final scores. Scheduled scores may be `null`. Start times use RFC 3339,
including a timezone offset or `Z`.

The match result and supplied events are saved in **one transaction**. If any
player reference or event fails, the entire save rolls back, including the
previous result and events on updates.

- Supplying `events` replaces the match's complete event list, giving the new
  records fresh event IDs. Use the returned IDs for subsequent individual edits.
- Supplying `events: []` clears the match's events.
- Omitting `events` (or setting it to `null`) preserves existing events on updates.
- Nested events must be goals or penalties; their match ID is assigned by the
  backend. Fines and payments are recorded through the separate event endpoints.

PUT replaces the match fields; it is not a partial update. Scores are independent
of event counts so a result can be saved before all scorers are known. Save
responses include the match and its current `events` array. Single-match reads
use one database snapshot for a consistent result/event response.

## Event API

| Method | Path | Access | Result |
| --- | --- | --- | --- |
| GET | `/api/events` | Public | Event list ordered by occurrence time |
| GET | `/api/events/{id}` | Public | One event |
| POST | `/api/events` | Admin session | Create an event; HTTP 201 |
| PUT | `/api/events/{id}` | Admin session | Update an event; HTTP 200 |
| DELETE | `/api/events/{id}` | Admin session | Delete an event; HTTP 204 |

List filters can be combined: `match_id`, `player_id` (the primary player, not
an assisting player), and `event_type`. Example:
`/api/events?player_id=<uuid>&event_type=fine`.

Goal and penalty requests require `match_id`. Fines and payments must omit it
or send `null`. Only goals accept `assisting_player_id`; penalties require positive
`penalty_minutes`; fines/payments require positive `num_beers`. Other type-specific
fields should be omitted or `null`. The database also enforces the match-link rule.

Example standalone fine:

```json
{
  "event_type": "fine",
  "player_id": "<player-uuid>",
  "num_beers": 6,
  "comment": "Late to training"
}
```

Use `fine_payment` to record a payment with the same fields. `comment` is optional.
Optional `occurred_at` accepts an RFC 3339 timestamp; creation defaults to the
current time and updates preserve the existing timestamp if omitted.
PUT otherwise replaces the event fields. Missing records return HTTP 404;
unknown referenced players or matches return HTTP 409. All writes require an
admin session and are protected against cross-origin browser requests.

## Statistics API

These public endpoints calculate current totals from live events and any imported
historical sporting summaries. They require no login and do not cache responses.
Historical summaries require schema migration `000005` and the separate data import.

| Method | Path | Filters | Result |
| --- | --- | --- | --- |
| GET | `/api/statistics/players` | Optional `competition`, `player_id` | Goals, assists, points, and penalty minutes per player |
| GET | `/api/statistics/beers` | Optional `player_id` | Total beer fines, payments, and outstanding balance per player |

Live sporting statistics count only goal/penalty events belonging to **completed**
matches that are not covered by historical summaries. Historical totals are added
per player, with the same competition filter. Each goal adds one goal for `player_id` and one assist for its optional
`assisting_player_id`. Points are goals plus assists. Penalty minutes are summed
from penalty events. Scorer and assister totals are aggregated separately to
avoid multiplying totals when a player has several events.

Example player statistics response:

```json
[
  {
    "player_id": "<player-uuid>",
    "name": "Kim Askling",
    "goals": 2,
    "assists": 3,
    "points": 5,
    "penalty_minutes": 2
  }
]
```

Use `/api/statistics/players?competition=Season%2026%2F27` to filter by an exact
competition label. Combine it with `&player_id=<uuid>` for one player's totals.
Results are ordered by points descending, goals descending, then name and ID.
All players are included even if they have no events in the selected competition;
their totals are zero. Appearance counts are not calculated because no match
rosters are recorded.

Beer balances use all standalone fine/payment events, independently of matches
and competitions. A competition filter does not apply to this endpoint:

```json
[
  {
    "player_id": "<player-uuid>",
    "name": "Kim Askling",
    "fined_beers": 14,
    "paid_beers": 5,
    "outstanding_beers": 9
  }
]
```

`outstanding_beers` is fines minus payments. A negative value represents credit
from paying more cans than have been fined. Results are ordered by outstanding
balance descending, then name and ID. Players without fines/payments have zero
balances.

Both endpoints always return arrays, including when filtering by one player.
An empty player table or a filter for a nonexistent player returns `[]`; a
nonexistent competition returns the players with zero sporting totals. Malformed
player UUIDs return HTTP 400. Live event edits/deletions, player name changes, and
match status changes are reflected on the next request. Historical summaries stay
fixed when archived match details/events change. Match responses identify them
with `statistics_in_historical_totals: true`; see the import notes before backfilling
old matches with detailed sporting events.

## Keycloak setup

Use your existing Keycloak server; the application does not run another instance.
Create the realm **`digrone`**, then:

1. Create an OpenID Connect client with client ID **`digrone`**. Enable **Client
   authentication** and **Standard flow**. Leave implicit flow, direct access
   grants, and service accounts disabled.
2. Register **`http://localhost:8080/auth/callback`** as the valid redirect URI
   for local development. For deployment, register the same path under your
   HTTPS application domain. The URI must match `OIDC_REDIRECT_URL` exactly.
   Set PKCE code challenge method to **S256** if configuring it explicitly.
3. Copy the client secret from the client's **Credentials** tab into
   `backend/.env`. Set `OIDC_ISSUER` to your server URL ending in
   **`/realms/digrone`**.
4. Keep public user registration disabled in this realm and create editor accounts
   yourself. Every user who logs in successfully can edit application data.

No client role or role mapper is required. Existing role mappings can remain;
they are no longer used for authorization.

## Authentication endpoints

| Method | Path | Behavior |
| --- | --- | --- |
| GET | `/auth/login` | Redirect to Keycloak using Authorization Code + PKCE |
| GET | `/auth/callback` | Verify login, create session, redirect to `/admin` |
| GET | `/auth/me` | Return the current user's subject, username, email, and session expiry; HTTP 401 without a valid session |
| POST | `/auth/logout` | Delete this application's session and clear cookies; HTTP 204 |

Sessions last **8 hours** without sliding renewal or background token refresh.
Only a hash of the random session token is stored in PostgreSQL, along with
identity and expiry information. Passwords and Keycloak tokens are not stored.
Cookies use HttpOnly and SameSite=Lax; `APP_URL=https://...` also enables Secure.
Expired sessions are rejected immediately and cleaned up on subsequent logins.

Logout ends the digröne session only; the browser may still be signed into
Keycloak and other applications. To revoke an existing application's session
immediately, delete the user's rows from `public.sessions`.

`RequireLogin` middleware protects `/auth/me` and all player/match/event write
routes. It returns HTTP 401 for missing/expired sessions. Every authenticated
account in the configured realm can edit; no role claim is required. The legacy
`is_admin` database column is retained for compatibility but is not used for
authorization. No schema migration is needed for this change.

Go's built-in cross-origin protection guards requests that change data. Browser
POST/PUT/PATCH/DELETE requests must come from the same origin. The Vite development
server proxies `/auth` and `/api` to Go, so use **http://localhost:8080/auth/login**
for local browser login. Once logged in, React can use relative requests:

```js
const me = await fetch('/auth/me').then(response => response.json());
await fetch('/auth/logout', { method: 'POST' });
```

Production should serve React and proxy `/auth` and `/api` to Go under the same
HTTPS domain, preserving the original Host header. Set `APP_URL` and the Keycloak
redirect URI to that domain. No cross-origin cookie or CORS configuration is
needed with this layout.

The React `/admin` page uses these endpoints for login status and logout. It
creates/edits matches and saves results, goals, assists, and penalties together
through the match API. Imported historical matches are read-only in the UI.
Player creation is available for adding new names to the event selectors.
Fines and payments currently remain API-only.

## Verify

```sh
go vet ./...
go build -o bin/api ./cmd/api
```

Authentication was verified using a temporary local OIDC provider issuing signed
ID tokens and a disposable PostgreSQL database. Checks covered admin login,
PKCE, state/nonce validation, token signature/issuer/audience/expiry, session
persistence and expiry, logout, and cross-origin POST rejection.
Player endpoints were verified against local PostgreSQL with temporary records:
public reads, authenticated create/update/delete, persisted names, missing players,
and protection against deleting players referenced by events. Temporary checks
ran with the race detector; their records and test files were removed afterward.
Match/event CRUD was verified in a separate temporary PostgreSQL database using
race-enabled temporary checks. These covered all write authorization, cross-origin
rejection, combined-save rollback, event replacement/preservation, standalone fines
and payments, filters, and migration rollback/reapply. The temporary database and
test file were removed; the application database was not modified.
Statistics were verified with race-enabled temporary checks in an isolated local
PostgreSQL database: multiple goals/assists and penalties without double-counting,
competition/player filters, completed-only results, zero-stat players, partial
payments and credits, and recalculation after event edits/deletions or match
status changes. That database and temporary test file were removed afterward.
No test files are kept in the repository. A real-server login still requires the
Keycloak realm and client configuration above.

The API-backed admin flow was checked in Chromium against the actual Go backend,
a mock OIDC provider issuing signed tokens without role claims, and a disposable
local PostgreSQL cluster. Checks covered player creation, scheduled/completed
matches, goals/assists/penalties, combined-save rollback, event preservation and
removal, public statistics refresh, invalid tokens, cross-origin writes, session
expiry with draft retention, logout, historical read-only UI, and mobile layout.
The temporary database cluster, services, and browser fixtures were removed; no
application or production data was changed.
