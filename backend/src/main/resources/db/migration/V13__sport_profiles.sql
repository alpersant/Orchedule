-- Sport profiles: how a competition turns results into points and breaks ties.
-- Additive migration. Presets are read-only starting points; organizers copy them to adjust.

CREATE TABLE sport_profile (
    id UUID PRIMARY KEY,
    name VARCHAR(80) NOT NULL,
    preset BOOLEAN NOT NULL DEFAULT false,
    score_label VARCHAR(30) NOT NULL,
    win_points INT NOT NULL,
    draw_points INT NOT NULL,
    loss_points INT NOT NULL,
    allow_draws BOOLEAN NOT NULL,
    tie_breakers VARCHAR(200) NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT ck_sport_profile_points CHECK (win_points > loss_points)
);
CREATE UNIQUE INDEX uk_sport_profile_name ON sport_profile (lower(name));

CREATE TABLE competition_sport_profile (
    competition_id UUID PRIMARY KEY,
    profile_id UUID NOT NULL,
    CONSTRAINT fk_competition_sport_profile_competition
        FOREIGN KEY (competition_id) REFERENCES competition (id) ON DELETE CASCADE,
    CONSTRAINT fk_competition_sport_profile_profile
        FOREIGN KEY (profile_id) REFERENCES sport_profile (id) ON DELETE RESTRICT
);
CREATE INDEX idx_competition_sport_profile_profile ON competition_sport_profile (profile_id);

INSERT INTO sport_profile (id, name, preset, score_label, win_points, draw_points, loss_points, allow_draws, tie_breakers) VALUES
('00000000-0000-4000-8000-000000000001', 'Fútbol', true, 'Goles', 3, 1, 0, true,
 'HEAD_TO_HEAD_POINTS,SCORE_DIFFERENCE,SCORE_FOR'),
('00000000-0000-4000-8000-000000000002', 'Baloncesto', true, 'Puntos', 2, 0, 1, false,
 'HEAD_TO_HEAD_POINTS,SCORE_DIFFERENCE,SCORE_FOR'),
('00000000-0000-4000-8000-000000000003', 'Deportes de raqueta', true, 'Sets', 2, 0, 0, false,
 'HEAD_TO_HEAD_POINTS,SCORE_DIFFERENCE,WINS'),
('00000000-0000-4000-8000-000000000004', 'Personalizado', true, 'Puntos', 3, 1, 0, true,
 'SCORE_DIFFERENCE,SCORE_FOR');
