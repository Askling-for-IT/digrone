# Historical 2025/26 import

`historical_2025_26.sql` loads the historical snapshot from the repository. It is
an explicit data import, separate from automatic schema migrations. It has not
been run against the application database.

## Source analysis

| Competition | Player records | Di Gröne matches | Player goals | Assists | Penalty minutes | Match goals for |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Season 25/26 | 20 | 11 | 47 | 42 | 14 | 46 |
| Regionscupen 2025 | 12 | 5 | 7 | 7 | 8 | 8 |
| Power Cup 2026 | 14 | 7 | 15 | 13 | 4 | 15 |
| Total | 46 | 23 | 69 | 62 | 26 | 69 |

The 46 player/competition records represent **21 unique people**. Player totals
come from `frontend/public/data/players.json`, `tournament-players.json`, and
`power-cup-players.json`. League results come from `matches.json`. Cup results
were extracted from the hardcoded schedules in the former `Tournament.tsx` and
`PowerCup.tsx` pages and are retained in the import SQL. Those pages have since
been removed in favour of the combined API-backed statistics page.
`goals.json` is empty and all JSON match lineups are empty.

League and Regionscupen player goals disagree with their match results by one
goal in opposite directions. Their combined goal totals happen to agree, which
must not be taken as evidence that the per-competition data is consistent. Both
sets of values are preserved exactly; no scorers or assisting pairs are invented.

## Identity reconciliation

Legacy IDs are local to each file. In particular, Power Cup IDs 17-20 mean
André Fredriksson, Josef Hallquist, Rasmus Hasselund, and Oscar Lawner; the same
league IDs mean Cristofer Hvittensten, Martin Lundberg, Oscar Lawner, and William
Flodin. The import reconciles by person, rather than equating these numeric IDs.

New records use these canonical name corrections:

| Source name | Canonical name |
| --- | --- |
| William Vikstöm | William Vikström |
| Johathan Vikström | Jonathan Vikström |
| Daniel Bengtsson (C) | Daniel Bengtsson |

Review these identity assumptions before use. Existing players with a matching
name or listed alias are reused; their display names are kept. If multiple
existing players match one source person, the transaction fails for manual
resolution. Previous historical source links also identify a reused player after
a later name change.

`historical_2025_26_source_totals.csv` retains the original IDs, spellings,
per-player sporting totals, and recorded appearance counts for review. The 36
recorded league appearances are not imported into the application model; cup
appearance counts are unknown. The original JSON files remain available; the
removed TSX pages are available in Git history.

## Dates and scope to review

- League timestamps have no timezone. The script treats them as Swedish local
  time using `Europe/Stockholm`, including daylight-saving conversion.
- Regionscupen is dated 27 December 2025 in its page header; its listed match
  times are combined with that date.
- Power Cup's page says 11-12 April 2026 without a date on each fixture. The
  script **assumes groups on 11 April and playoffs on 12 April**. Correct these
  timestamp values if necessary before the first import.
- Competition labels are configured in the first three SQL rows. Use the same
  labels already used in your database, if any, before the first import.
- Only real, scored Di Gröne fixtures are imported. Other teams' group matches
  and the hidden Power Cup final placeholder do not fit the current match model
  and are excluded.
- Opponent names are copied as written: for example, `Monster E` and `Monster
  Energi` are not silently unified.

## Historical sporting totals

Migration `000005_historical_player_statistics` creates
`public.historical_player_statistics` and adds `matches.historical_source_key`.
The import stores one player/competition summary per source record and marks the
23 imported matches as covered by those summaries.

The statistics endpoint adds:

1. Historical goals, assists, and penalty minutes, filtered by competition.
2. Events from completed matches whose `historical_source_key` is empty.

This allows new matches to contribute normally, including new matches in an old
competition. Events on marked historical matches do not count again. Match
responses expose the read-only boolean `statistics_in_historical_totals` so the
future editor can distinguish these matches. Team results still use their real
scores and dates; no synthetic matches are created for statistics.

Historical totals are fixed summaries: editing an imported match's score/status
or entering events on it does **not** recalculate the archived player totals.
They can be corrected directly in the historical table. To replace a competition
with detailed match events, backfill the complete data, remove its historical
summary rows, and clear `historical_source_key` on its covered matches together
in one transaction. Do not remove only one player's summary and enable all match
events, because that would double-count the other players.

## Opening beer balances

Only outstanding and already-paid amounts exist; individual fine reasons and
payment dates are unavailable. The script creates opening snapshot events with
an explicit historical-import comment. Their occurrence timestamp is the import
time, not an invented historical date.

For each player:

- `fine.num_beers = currentTab + paidOffTab`
- `fine_payment.num_beers = paidOffTab`
- Resulting balance: `currentTab`

This produces **17 fines totalling 404 cans**, **14 payments totalling 193 cans**,
and **211 cans outstanding**. New payment/fine events already in the database
remain and add to these totals. If these opening balances were already entered
manually, reconcile that overlap before importing; deterministic import IDs
prevent duplication of this script's rows, not unrelated manually created rows.
The hardcoded `Jonas Snäll / 12 Monster` row formerly in the statistics page has
no backing JSON record and is not imported.

## Run manually

First review the aliases, competition labels, and inferred Power Cup dates above.
Apply schema migrations through **000005**, for example by starting the updated
backend normally. Do not execute the schema migration SQL separately without
updating the migration runner's version tracking.

From `backend/`, with the intended `DATABASE_URL` configured in `.env`:

```sh
set -a
. ./.env
set +a
psql -X -v ON_ERROR_STOP=1 "$DATABASE_URL" -f imports/historical_2025_26.sql
```

The SQL is one transaction. Existing players/results are reused when they match;
existing names, scores, and imported amounts are not overwritten. Unchanged
reruns do not append another copy of the historical rows or opening events.
Deterministic UUIDs and persisted source links identify previously imported data.
Keep source keys/IDs stable after the first import.

The script refuses ambiguous matches, conflicting historical sources, and a
first-time attempt to mark a match that already has detailed sporting events.
It prints source-record counts and sporting totals before committing. Reload the
statistics page after a successful import.

## Verification

The script was executed in an isolated temporary PostgreSQL database, including
schema upgrade/rollback/reapply, timezone conversion, existing identity/fixture
reuse, repeat imports after renames, combined live/historical API statistics,
opening beer balances, and prevention of double-counting. Temporary tests and the
test database were removed. The application database was not modified.
