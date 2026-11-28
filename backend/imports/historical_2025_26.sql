-- Historical import: league 2025/26, Regionscupen 2025, Power Cup 2026.
-- Apply migrations through 000005 before running this standalone script.
-- Review the competition labels, aliases, and Power Cup date assumptions below.
-- This is NOT an automatic startup migration. It inserts known records without
-- fabricating match-level goals/assists from cumulative player totals.
-- Run using psql -X -v ON_ERROR_STOP=1 "$DATABASE_URL" -f imports/historical_2025_26.sql
BEGIN;

CREATE TEMP TABLE import_competitions (
    competition_key TEXT PRIMARY KEY,
    name TEXT NOT NULL
) ON COMMIT DROP;
INSERT INTO import_competitions VALUES
    ('league', 'Season 25/26'),
    ('regions', 'Regionscupen 2025'),
    ('power', 'Power Cup 2026');

CREATE TEMP TABLE import_players (
    name TEXT PRIMARY KEY,
    import_id UUID NOT NULL,
    aliases TEXT[] NOT NULL,
    target_id UUID
) ON COMMIT DROP;
-- Aliases are lowercased for case-insensitive matching against existing names.
INSERT INTO import_players (name, import_id, aliases) VALUES
    ('Kim Askling', 'f565d48b-2568-55be-ad1b-092f50709f55', ARRAY['kim askling']),
    ('Hampus Jardeby', '467f9eea-0612-502b-ad8a-8cfd1b376a25', ARRAY['hampus jardeby']),
    ('André Fredriksson', '8adcccdf-9025-5638-94ae-8fd0b2c9b92f', ARRAY['andré fredriksson']),
    ('Daniel Bengtsson', 'e3cf7e9f-2336-5fbd-979f-88a8e8bd41b6', ARRAY['daniel bengtsson', 'daniel bengtsson (c)']),
    ('David Andersson', '114744b1-1249-5ff0-9b61-62f98c3a9cac', ARRAY['david andersson']),
    ('William Vikström', '6af7557b-8e2c-5045-8fa8-bd49cd8629f3', ARRAY['william vikström', 'william vikstöm']),
    ('Anton Vikström', '7aa94f40-feef-592a-aa6b-4d755226c716', ARRAY['anton vikström']),
    ('William Raleby', '0e886fef-88a2-5d17-a0de-d9bd99283272', ARRAY['william raleby']),
    ('Viktor Örtlund', '93d7aa74-55be-5641-a785-2b38ff8e6855', ARRAY['viktor örtlund']),
    ('Anton Mellgren', '865af4c8-533a-5eac-bf50-d9757f2eec10', ARRAY['anton mellgren']),
    ('Lukas Hagström', '994c8e79-66d9-58c5-8f48-cb37c15ba2d1', ARRAY['lukas hagström']),
    ('Martin Kasslert', 'd04d3b52-7e64-5fa2-a333-cbba0b2630a3', ARRAY['martin kasslert']),
    ('Johan Nordling', '725ed48b-d69e-57a6-bb3a-fe158e316470', ARRAY['johan nordling']),
    ('Josef Hallquist', 'b360e7a5-34b1-5009-baaa-944a95a96a1e', ARRAY['josef hallquist']),
    ('Daniel Kyrk', '9c27588e-a350-55de-94db-89d3f07d21f2', ARRAY['daniel kyrk']),
    ('Jonathan Vikström', '180f4218-5a24-54e1-bd2f-7858de0e4d11', ARRAY['johathan vikström', 'jonathan vikström']),
    ('Cristofer Hvittensten', '19b3320a-d307-571e-8880-f18044049923', ARRAY['cristofer hvittensten']),
    ('Martin Lundberg', 'ba000ea6-e9c0-55b3-95c6-5b2b531e859f', ARRAY['martin lundberg']),
    ('Oscar Lawner', 'dc89dadf-5e90-597e-bfc1-90edcf59ea53', ARRAY['oscar lawner']),
    ('William Flodin', '5dccdfe5-9d20-544c-979b-efee24f9f6d5', ARRAY['william flodin']),
    ('Rasmus Hasselund', 'fd70725d-1ab2-5161-86d0-44c9876711ec', ARRAY['rasmus hasselund']);

CREATE TEMP TABLE import_player_totals (
    source_key TEXT PRIMARY KEY,
    player_name TEXT NOT NULL REFERENCES import_players (name),
    competition_key TEXT NOT NULL REFERENCES import_competitions (competition_key),
    goals INTEGER NOT NULL,
    assists INTEGER NOT NULL,
    penalty_minutes INTEGER NOT NULL
) ON COMMIT DROP;
INSERT INTO import_player_totals VALUES
    ('frontend/public/data/players.json#1', 'Kim Askling', 'league', 0, 3, 2),
    ('frontend/public/data/players.json#2', 'Hampus Jardeby', 'league', 4, 2, 0),
    ('frontend/public/data/players.json#3', 'André Fredriksson', 'league', 3, 1, 2),
    ('frontend/public/data/players.json#4', 'Daniel Bengtsson', 'league', 6, 1, 2),
    ('frontend/public/data/players.json#5', 'David Andersson', 'league', 18, 10, 0),
    ('frontend/public/data/players.json#6', 'William Vikström', 'league', 2, 4, 0),
    ('frontend/public/data/players.json#7', 'Anton Vikström', 'league', 2, 2, 0),
    ('frontend/public/data/players.json#8', 'William Raleby', 'league', 3, 0, 2),
    ('frontend/public/data/players.json#9', 'Viktor Örtlund', 'league', 0, 0, 0),
    ('frontend/public/data/players.json#10', 'Anton Mellgren', 'league', 1, 5, 0),
    ('frontend/public/data/players.json#11', 'Lukas Hagström', 'league', 0, 0, 0),
    ('frontend/public/data/players.json#12', 'Martin Kasslert', 'league', 0, 0, 0),
    ('frontend/public/data/players.json#13', 'Johan Nordling', 'league', 1, 2, 0),
    ('frontend/public/data/players.json#14', 'Josef Hallquist', 'league', 1, 6, 6),
    ('frontend/public/data/players.json#15', 'Daniel Kyrk', 'league', 2, 4, 0),
    ('frontend/public/data/players.json#16', 'Jonathan Vikström', 'league', 0, 1, 0),
    ('frontend/public/data/players.json#17', 'Cristofer Hvittensten', 'league', 0, 0, 0),
    ('frontend/public/data/players.json#18', 'Martin Lundberg', 'league', 2, 0, 0),
    ('frontend/public/data/players.json#19', 'Oscar Lawner', 'league', 1, 1, 0),
    ('frontend/public/data/players.json#20', 'William Flodin', 'league', 1, 0, 0),
    ('frontend/public/data/tournament-players.json#1', 'Kim Askling', 'regions', 0, 0, 0),
    ('frontend/public/data/tournament-players.json#2', 'Hampus Jardeby', 'regions', 1, 0, 0),
    ('frontend/public/data/tournament-players.json#4', 'Daniel Bengtsson', 'regions', 1, 1, 0),
    ('frontend/public/data/tournament-players.json#5', 'David Andersson', 'regions', 3, 1, 0),
    ('frontend/public/data/tournament-players.json#6', 'William Vikström', 'regions', 0, 1, 4),
    ('frontend/public/data/tournament-players.json#7', 'Anton Vikström', 'regions', 0, 0, 0),
    ('frontend/public/data/tournament-players.json#8', 'William Raleby', 'regions', 0, 1, 0),
    ('frontend/public/data/tournament-players.json#10', 'Anton Mellgren', 'regions', 0, 1, 2),
    ('frontend/public/data/tournament-players.json#11', 'Lukas Hagström', 'regions', 0, 0, 0),
    ('frontend/public/data/tournament-players.json#13', 'Johan Nordling', 'regions', 1, 1, 2),
    ('frontend/public/data/tournament-players.json#15', 'Daniel Kyrk', 'regions', 1, 0, 0),
    ('frontend/public/data/tournament-players.json#16', 'Jonathan Vikström', 'regions', 0, 1, 0),
    ('frontend/public/data/power-cup-players.json#1', 'Kim Askling', 'power', 0, 1, 0),
    ('frontend/public/data/power-cup-players.json#2', 'Hampus Jardeby', 'power', 3, 0, 0),
    ('frontend/public/data/power-cup-players.json#4', 'Daniel Bengtsson', 'power', 0, 0, 0),
    ('frontend/public/data/power-cup-players.json#5', 'David Andersson', 'power', 3, 1, 0),
    ('frontend/public/data/power-cup-players.json#6', 'William Vikström', 'power', 3, 1, 0),
    ('frontend/public/data/power-cup-players.json#7', 'Anton Vikström', 'power', 0, 0, 0),
    ('frontend/public/data/power-cup-players.json#8', 'William Raleby', 'power', 0, 0, 0),
    ('frontend/public/data/power-cup-players.json#10', 'Anton Mellgren', 'power', 2, 4, 0),
    ('frontend/public/data/power-cup-players.json#15', 'Daniel Kyrk', 'power', 1, 3, 0),
    ('frontend/public/data/power-cup-players.json#16', 'Jonathan Vikström', 'power', 0, 0, 0),
    ('frontend/public/data/power-cup-players.json#17', 'André Fredriksson', 'power', 1, 0, 2),
    ('frontend/public/data/power-cup-players.json#18', 'Josef Hallquist', 'power', 0, 1, 2),
    ('frontend/public/data/power-cup-players.json#19', 'Rasmus Hasselund', 'power', 1, 2, 0),
    ('frontend/public/data/power-cup-players.json#20', 'Oscar Lawner', 'power', 1, 0, 0);

-- Reuse existing players, including previously imported players renamed later.
-- Refuse ambiguous matches rather than merge two people automatically.
DO $$
BEGIN
    IF EXISTS (
        SELECT i.name FROM import_players i
        JOIN public.players p ON (p.id = i.import_id OR lower(btrim(p.name)) = ANY(i.aliases)
            OR p.id IN (
                SELECT h.player_id FROM public.historical_player_statistics h
                JOIN import_player_totals t ON t.source_key = h.source_key
                WHERE t.player_name = i.name
            ))
        GROUP BY i.name HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Ambiguous historical player mapping: review existing names and aliases before importing';
    END IF;
END;
$$;
UPDATE import_players i SET target_id = COALESCE(
    (SELECT p.id FROM public.players p WHERE p.id = i.import_id OR lower(btrim(p.name)) = ANY(i.aliases)
            OR p.id IN (
                SELECT h.player_id FROM public.historical_player_statistics h
                JOIN import_player_totals t ON t.source_key = h.source_key
                WHERE t.player_name = i.name
            )),
    i.import_id
);
INSERT INTO public.players (id, name)
SELECT target_id, name FROM import_players
ON CONFLICT (id) DO NOTHING;

CREATE TEMP TABLE import_matches (
    source_key TEXT PRIMARY KEY,
    import_id UUID NOT NULL,
    competition_key TEXT NOT NULL REFERENCES import_competitions (competition_key),
    start_time TIMESTAMPTZ NOT NULL,
    opponent TEXT NOT NULL,
    home_game BOOLEAN NOT NULL,
    goals_for INTEGER NOT NULL,
    goals_against INTEGER NOT NULL,
    target_id UUID
) ON COMMIT DROP;
-- Naive source dates are Swedish local time, converted with Europe/Stockholm.
-- Power Cup day assignment is inferred from the page's 11-12 April header:
-- group stage = 11 April 2026; playoffs = 12 April 2026. Review before use.
INSERT INTO import_matches
    (source_key, import_id, competition_key, start_time, opponent, home_game, goals_for, goals_against)
VALUES
    ('frontend/public/data/matches.json#1', 'd329297b-7172-5052-a212-7761eaa89c2f', 'league', TIMESTAMP '2025-11-09T11:00:00' AT TIME ZONE 'Europe/Stockholm', 'Monster Energi', false, 4, 2),
    ('frontend/public/data/matches.json#2', '52d1e80e-96b7-5497-a521-f1f6211f68f2', 'league', TIMESTAMP '2025-11-16T12:30:00' AT TIME ZONE 'Europe/Stockholm', 'Rusty Rockets', false, 7, 6),
    ('frontend/public/data/matches.json#3', 'd3d90b88-d1a9-52fe-9cc5-dd9104ce55ab', 'league', TIMESTAMP '2025-12-21T13:00:00' AT TIME ZONE 'Europe/Stockholm', 'AP-99', false, 2, 2),
    ('frontend/public/data/matches.json#4', '96a23571-70ba-5fb0-8b73-7757ad8cd5b7', 'league', TIMESTAMP '2026-01-04T11:30:00' AT TIME ZONE 'Europe/Stockholm', 'Signtools', false, 3, 5),
    ('frontend/public/data/matches.json#5', '28b2835e-4d6e-54e5-b8f1-9bc1c5d28906', 'league', TIMESTAMP '2026-01-04T13:30:00' AT TIME ZONE 'Europe/Stockholm', 'Glänne IK', false, 4, 3),
    ('frontend/public/data/matches.json#6', '7e5af1d0-a0f0-5cd2-9de8-d73d70426d9f', 'league', TIMESTAMP '2026-01-18T10:30:00' AT TIME ZONE 'Europe/Stockholm', 'Players', true, 4, 3),
    ('frontend/public/data/matches.json#7', '4344585c-800c-5b20-91e1-7fb03562ebc3', 'league', TIMESTAMP '2026-01-25T12:00:00' AT TIME ZONE 'Europe/Stockholm', 'Nilsby', false, 6, 2),
    ('frontend/public/data/matches.json#8', '680211c0-9c6d-5fac-b91d-fda2b24daca9', 'league', TIMESTAMP '2026-02-08T13:00:00' AT TIME ZONE 'Europe/Stockholm', 'Glänne IK', true, 4, 5),
    ('frontend/public/data/matches.json#9', '75e324bc-2ac8-52e7-bb43-4d948143f636', 'league', TIMESTAMP '2026-03-08T09:30:00' AT TIME ZONE 'Europe/Stockholm', 'AP-99', false, 4, 3),
    ('frontend/public/data/matches.json#10', 'c7e494be-766c-5cf8-a629-33fb2272ade1', 'league', TIMESTAMP '2026-03-15T12:30:00' AT TIME ZONE 'Europe/Stockholm', 'Signtools', false, 5, 1),
    ('frontend/public/data/matches.json#11', '263d756c-0c8d-5709-97c3-c6c0824830fe', 'league', TIMESTAMP '2026-03-21T13:00:00' AT TIME ZONE 'Europe/Stockholm', 'Players', false, 3, 6),
    ('frontend/src/pages/Tournament.tsx#group-1', '8a145e2a-1339-5673-b9f0-aded467b9140', 'regions', TIMESTAMP '2025-12-27T10:00:00' AT TIME ZONE 'Europe/Stockholm', 'Tröccas', true, 0, 4),
    ('frontend/src/pages/Tournament.tsx#group-4', 'e5f8dbc9-7676-5ad4-950a-c6c8bdb05e64', 'regions', TIMESTAMP '2025-12-27T12:30:00' AT TIME ZONE 'Europe/Stockholm', 'Lysviks IBF', true, 3, 0),
    ('frontend/src/pages/Tournament.tsx#group-5', '906e31c4-8f62-58f1-b89e-f93245419df9', 'regions', TIMESTAMP '2025-12-27T13:20:00' AT TIME ZONE 'Europe/Stockholm', 'Monster E', true, 2, 1),
    ('frontend/src/pages/Tournament.tsx#kvart', 'c2e1dbf4-b26d-5b31-b412-b59ffdd51db4', 'regions', TIMESTAMP '2025-12-27T15:40:00' AT TIME ZONE 'Europe/Stockholm', 'FC Hingst', true, 3, 2),
    ('frontend/src/pages/Tournament.tsx#semi', '919f628b-8982-55df-b298-e6f474ddb84f', 'regions', TIMESTAMP '2025-12-27T16:30:00' AT TIME ZONE 'Europe/Stockholm', 'Tröccas', true, 0, 3),
    ('frontend/src/pages/PowerCup.tsx#power-group-1', 'c27b80fc-7351-5b37-b984-8058bd4f31e2', 'power', TIMESTAMP '2026-04-11T13:00:00' AT TIME ZONE 'Europe/Stockholm', 'Lag 33', true, 2, 1),
    ('frontend/src/pages/PowerCup.tsx#power-group-3', 'c19b5fe3-2fb4-5920-9495-4f87eafc48fb', 'power', TIMESTAMP '2026-04-11T13:40:00' AT TIME ZONE 'Europe/Stockholm', 'Glänne IK', false, 2, 0),
    ('frontend/src/pages/PowerCup.tsx#power-group-6', '8362461e-c718-54f2-8aa5-35b645555de7', 'power', TIMESTAMP '2026-04-11T14:40:00' AT TIME ZONE 'Europe/Stockholm', 'Fryksta Bruins', true, 3, 2),
    ('frontend/src/pages/PowerCup.tsx#power-group-8', '6109c56f-5085-5ac5-9554-17a75f4dd972', 'power', TIMESTAMP '2026-04-11T15:20:00' AT TIME ZONE 'Europe/Stockholm', 'The 4 skins', false, 2, 1),
    ('frontend/src/pages/PowerCup.tsx#power-playoff-1-8', 'a169b3d8-efff-5dcc-ac92-048eda727407', 'power', TIMESTAMP '2026-04-12T11:00:00' AT TIME ZONE 'Europe/Stockholm', 'KTB', true, 3, 0),
    ('frontend/src/pages/PowerCup.tsx#power-playoff-1-4', 'd6a39880-ca1d-5181-bf5e-558b2970c276', 'power', TIMESTAMP '2026-04-12T13:30:00' AT TIME ZONE 'Europe/Stockholm', 'Dahlens United', true, 1, 0),
    ('frontend/src/pages/PowerCup.tsx#power-playoff-1-2', '0ccae678-b31a-54e8-aae0-0897a499b6ea', 'power', TIMESTAMP '2026-04-12T15:00:00' AT TIME ZONE 'Europe/Stockholm', 'Tröccas', true, 2, 3);

DO $$
BEGIN
    IF EXISTS (
        SELECT i.source_key FROM import_matches i
        JOIN import_competitions c ON c.competition_key = i.competition_key
        JOIN public.matches m ON (m.id = i.import_id OR m.historical_source_key = i.source_key
            OR (m.start_time = i.start_time AND m.opponent = i.opponent
                AND m.home_game = i.home_game AND m.competition = c.name))
        GROUP BY i.source_key HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'Ambiguous historical match mapping: review existing matches before importing';
    END IF;
END;
$$;
UPDATE import_matches i SET target_id = COALESCE(
    (SELECT m.id FROM public.matches m
     JOIN import_competitions c ON c.competition_key = i.competition_key
     WHERE m.id = i.import_id OR m.historical_source_key = i.source_key
            OR (m.start_time = i.start_time AND m.opponent = i.opponent
                AND m.home_game = i.home_game AND m.competition = c.name)),
    i.import_id
);
-- An existing detailed match must not silently switch to archived totals.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM import_matches i
        JOIN public.matches m ON m.id = i.target_id
        JOIN public.events e ON e.match_id = m.id
        WHERE m.historical_source_key IS NULL AND e.event_type IN ('goal', 'penalty')
    ) THEN
        RAISE EXCEPTION 'An existing historical match already has sporting events: reconcile its coverage before importing cumulative totals';
    END IF;
    IF EXISTS (
        SELECT 1 FROM import_matches i JOIN public.matches m ON m.id = i.target_id
        WHERE m.historical_source_key IS NOT NULL AND m.historical_source_key <> i.source_key
    ) THEN
        RAISE EXCEPTION 'An existing match is assigned to another historical source record';
    END IF;
END;
$$;
INSERT INTO public.matches
    (id, start_time, opponent, home_game, competition, status, goals_for, goals_against, historical_source_key)
SELECT i.target_id, i.start_time, i.opponent, i.home_game, c.name,
       'completed', i.goals_for, i.goals_against, i.source_key
FROM import_matches i JOIN import_competitions c ON c.competition_key = i.competition_key
ON CONFLICT (id) DO NOTHING;
UPDATE public.matches m SET historical_source_key = i.source_key
FROM import_matches i
WHERE m.id = i.target_id AND m.historical_source_key IS NULL;

INSERT INTO public.historical_player_statistics
    (player_id, competition, goals, assists, penalty_minutes, source_key)
SELECT p.target_id, c.name, t.goals, t.assists, t.penalty_minutes, t.source_key
FROM import_player_totals t
JOIN import_players p ON p.name = t.player_name
JOIN import_competitions c ON c.competition_key = t.competition_key
ON CONFLICT (player_id, competition) DO NOTHING;
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM import_player_totals t
        JOIN import_players p ON p.name = t.player_name
        JOIN import_competitions c ON c.competition_key = t.competition_key
        JOIN public.historical_player_statistics h ON h.source_key = t.source_key
            AND h.player_id = p.target_id AND h.competition = c.name
    ) <> (SELECT COUNT(*) FROM import_player_totals) THEN
        RAISE EXCEPTION 'Existing historical totals conflict with this source batch; review source keys and competition labels';
    END IF;
END;
$$;

CREATE TEMP TABLE import_beer_balances (
    player_name TEXT PRIMARY KEY REFERENCES import_players (name),
    current_beers INTEGER NOT NULL,
    paid_beers INTEGER NOT NULL,
    fine_id UUID NOT NULL,
    payment_id UUID NOT NULL
) ON COMMIT DROP;
INSERT INTO import_beer_balances VALUES
    ('Kim Askling', 0, 26, 'cd4bbe57-5cdb-5b3d-aa50-9fbedd117d5d', '999069a3-d326-5a61-b8c7-ad6a4bc17dba'),
    ('Hampus Jardeby', 0, 8, 'd22e5853-f609-5710-837a-4372b1cfce04', '0f06a4b8-63bd-5ce4-ace5-ccc3afcaa2d2'),
    ('André Fredriksson', 6, 24, '5d7d30b9-ab2f-5031-94ae-7beb56a31918', '038a2007-fbf2-52ae-b9c9-2d1e783fb567'),
    ('Daniel Bengtsson', 0, 8, '51e7c6f5-97d8-517c-965a-89f183f3e3fd', '6aef6d13-e5b8-5df3-9b63-24c080cf92a5'),
    ('David Andersson', 36, 8, 'dab46b76-8e4c-5687-81bf-a5a9fcea7305', '0412c83c-f27e-5477-86b2-835a4995306c'),
    ('William Vikström', 0, 14, 'bd762b47-96e4-5169-a1b5-ec5d6fdcd653', 'bc62f02d-185a-5c1a-a8c3-1cb719e53293'),
    ('Anton Vikström', 0, 8, '28967278-7421-5143-a458-5c5022fefe4c', '0ccac61a-7c7b-5571-ac6b-831c5e33d867'),
    ('William Raleby', 60, 8, '07ee6332-8776-5077-9d56-40bff267c810', 'f2fa4cc3-0d71-5fc6-bc07-e774e1e72b8b'),
    ('Viktor Örtlund', 8, 24, 'e0c19ae1-1470-5694-83d5-9d7de5eb008d', '3ba260d0-3386-5e55-af7f-e0b0b4590229'),
    ('Anton Mellgren', 0, 8, 'bf8362d7-4253-5980-b588-c91d85df8bef', 'b7788e3a-f783-5767-bad9-9e3a6ae9ccdd'),
    ('Lukas Hagström', 44, 24, '406dfa20-6ce4-56be-8c1a-dcaa54b3b67a', 'ccce50be-9dc5-5435-8210-76de5caeb8e1'),
    ('Martin Kasslert', 8, 0, 'eebf9e2a-8139-5316-8bf6-24ee6e856a47', '153e9b78-0950-58b9-8f9b-cef7f4c9e0d9'),
    ('Johan Nordling', 13, 15, '20d0fad8-c6b0-5de3-9b3a-30535279aa52', '0b2febf5-8016-5eb1-86f8-dbebff7aecad'),
    ('Josef Hallquist', 30, 0, 'f45ec6c2-e75a-5881-a642-de93f8b792dc', '77fd322d-d29e-5628-bf10-9f213ec15ad2'),
    ('Daniel Kyrk', 0, 10, '8a94dd19-b55b-5f7f-8f55-8f3b8297b4d1', '264fef34-1f50-55a0-9fa7-818992266985'),
    ('Jonathan Vikström', 0, 8, '5fb30c34-2751-573d-bb42-3ece51c38ca8', 'dda69d48-c630-5024-89de-b63ee7d7f71d'),
    ('Cristofer Hvittensten', 0, 0, 'e4eb1813-b311-5557-bfaf-e0ebe73f4f41', '87e28087-a86e-55d7-98c8-6c778bf61666'),
    ('Martin Lundberg', 0, 0, 'b8625bc5-a8f1-5cf6-b7b8-b8d6979e7af8', '282d4496-d504-5b85-ac5e-33b0b8d27a74'),
    ('Oscar Lawner', 0, 0, 'bf8667c3-4677-520d-b876-1a61c1e87928', '707e9914-cd3d-5ef3-8a47-9dcb260f9c50'),
    ('William Flodin', 6, 0, '8056ed01-260a-50c3-9de9-fa6f4176e4e7', 'dbff6972-f01b-5f36-ba8c-7d3586367a96');

-- Opening snapshots, not reconstructed individual fines or payment dates.
-- Fine amount = outstanding + already paid; payment amount = already paid.
-- Original dates/reasons are unknown: occurred_at records the import time.
INSERT INTO public.events (id, player_id, event_type, num_beers, comment)
SELECT b.fine_id, p.target_id, 'fine', b.current_beers + b.paid_beers,
       'Historical opening total from players.json (2025/26); individual fine dates/reasons are unknown'
FROM import_beer_balances b JOIN import_players p ON p.name = b.player_name
WHERE b.current_beers + b.paid_beers > 0
ON CONFLICT (id) DO NOTHING;
INSERT INTO public.events (id, player_id, event_type, num_beers, comment)
SELECT b.payment_id, p.target_id, 'fine_payment', b.paid_beers,
       'Historical paid total from players.json (2025/26); individual payment dates are unknown'
FROM import_beer_balances b JOIN import_players p ON p.name = b.player_name
WHERE b.paid_beers > 0
ON CONFLICT (id) DO NOTHING;

-- Summary of imported/reused records (not only newly inserted rows).
SELECT 'players' AS entity, COUNT(*) AS source_records FROM import_players
UNION ALL SELECT 'matches', COUNT(*) FROM import_matches
UNION ALL SELECT 'historical_player_statistics', COUNT(*) FROM import_player_totals
UNION ALL SELECT 'opening_fines', COUNT(*) FROM import_beer_balances WHERE current_beers + paid_beers > 0
UNION ALL SELECT 'opening_payments', COUNT(*) FROM import_beer_balances WHERE paid_beers > 0;
SELECT c.name AS competition, COUNT(*) AS player_records,
       SUM(h.goals) AS goals, SUM(h.assists) AS assists, SUM(h.penalty_minutes) AS penalty_minutes
FROM public.historical_player_statistics h
JOIN import_player_totals t ON t.source_key = h.source_key
JOIN import_competitions c ON c.competition_key = t.competition_key
GROUP BY c.name ORDER BY c.name;

COMMIT;
