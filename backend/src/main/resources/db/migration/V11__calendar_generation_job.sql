-- Background generation of a season calendar. One active job per season; finished jobs are the
-- notifications shown to the user who requested them until they are marked as seen.
CREATE TABLE calendar_generation_job (
    id                   UUID PRIMARY KEY,
    season_id            UUID         NOT NULL REFERENCES season (id) ON DELETE CASCADE,
    scope                VARCHAR(20)  NOT NULL,
    replace_drafts       BOOLEAN      NOT NULL DEFAULT false,
    status               VARCHAR(20)  NOT NULL CHECK (status IN ('QUEUED', 'RUNNING', 'SUCCEEDED', 'FAILED')),
    requested_by         VARCHAR(180) NOT NULL,
    created_at           TIMESTAMPTZ  NOT NULL DEFAULT now(),
    started_at           TIMESTAMPTZ,
    finished_at          TIMESTAMPTZ,
    rounds               INT,
    placed               INT,
    pending              INT,
    outside_preferences  INT,
    optimal              BOOLEAN,
    legacy_engine        BOOLEAN,
    solve_seconds        DOUBLE PRECISION,
    message              VARCHAR(500),
    seen                 BOOLEAN      NOT NULL DEFAULT false
);

CREATE UNIQUE INDEX uq_calendar_generation_job_active
    ON calendar_generation_job (season_id) WHERE status IN ('QUEUED', 'RUNNING');
CREATE INDEX idx_calendar_generation_job_season ON calendar_generation_job (season_id, created_at DESC);
CREATE INDEX idx_calendar_generation_job_user ON calendar_generation_job (requested_by, seen, finished_at DESC);
