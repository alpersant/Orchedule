-- Results of the games, with the detail by set or period, and the sport profiles of the racket sports.
-- A result belongs to a game of a calendar (fixture_game) and is removed with it.

ALTER TABLE sport_profile
    ADD COLUMN score_from_parts BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN parts_to_win INT NOT NULL DEFAULT 0;
ALTER TABLE sport_profile ADD CONSTRAINT ck_sport_profile_parts
    CHECK (parts_to_win >= 0 AND (NOT score_from_parts OR parts_to_win >= 1));

CREATE TABLE game_result (
    game_id UUID PRIMARY KEY,
    home_score INT NOT NULL CHECK (home_score >= 0),
    away_score INT NOT NULL CHECK (away_score >= 0),
    forfeit VARCHAR(12) NOT NULL DEFAULT 'NONE' CHECK (forfeit IN ('NONE', 'HOME_WINS', 'AWAY_WINS')),
    recorded_by VARCHAR(180) NOT NULL,
    recorded_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_by VARCHAR(180) NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    version BIGINT NOT NULL DEFAULT 0,
    CONSTRAINT fk_game_result_game FOREIGN KEY (game_id) REFERENCES fixture_game (id) ON DELETE CASCADE
);

CREATE TABLE game_result_part (
    game_id UUID NOT NULL,
    part_number INT NOT NULL CHECK (part_number > 0),
    home_score INT NOT NULL CHECK (home_score >= 0),
    away_score INT NOT NULL CHECK (away_score >= 0),
    PRIMARY KEY (game_id, part_number),
    CONSTRAINT fk_game_result_part_result FOREIGN KEY (game_id) REFERENCES game_result (game_id) ON DELETE CASCADE
);

-- A game that has a result cannot go back to provisional until the result is removed.
CREATE FUNCTION guard_game_with_result() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF OLD.confirmation_status = 'CONFIRMED' AND NEW.confirmation_status <> 'CONFIRMED'
       AND EXISTS (SELECT 1 FROM game_result WHERE game_id = OLD.id) THEN
        RAISE EXCEPTION 'Elimina el resultado antes de desconfirmar el partido' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER guard_game_with_result BEFORE UPDATE ON fixture_game
    FOR EACH ROW EXECUTE FUNCTION guard_game_with_result();

-- Racket sports stay one profile. The match is best of three sets or games by default: it is the format that
-- the federations of padel (FIP), tennis (ITF), badminton (BWF), table tennis (ITTF) and squash (WSF) all allow.
-- Leagues that play more (best of five in table tennis or squash) change "parts_to_win" to 3.
-- League points (3 per won match here) and tie-breakers are chosen by each league, so every value is editable.
UPDATE sport_profile SET
    score_label = 'Sets', score_from_parts = true, parts_to_win = 2,
    tie_breakers = 'HEAD_TO_HEAD_POINTS,HEAD_TO_HEAD_SCORE_DIFFERENCE,SCORE_DIFFERENCE,PART_DIFFERENCE,PART_FOR',
    updated_at = now()
WHERE id = '00000000-0000-4000-8000-000000000003';
