-- Per-week opening of a field, cell by cell (day and hour).
--
-- A field has a base opening (field.open_days x field.open_hours). A row here overrides ONE cell of that
-- rectangle for ONE season week: is_open = false closes a cell the field normally opens, is_open = true opens
-- a cell it normally does not. No row means the cell follows the base opening, so existing seasons keep
-- behaving exactly as before.
CREATE TABLE field_week_slot (
    season_id   uuid        NOT NULL REFERENCES season (id) ON DELETE CASCADE,
    week_number integer     NOT NULL,
    field_id    uuid        NOT NULL REFERENCES field (id) ON DELETE CASCADE,
    day_of_week varchar(9)  NOT NULL,
    slot_hour   time        NOT NULL,
    is_open     boolean     NOT NULL,
    updated_at  timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_field_week_slot PRIMARY KEY (season_id, week_number, field_id, day_of_week, slot_hour),
    CONSTRAINT ck_field_week_slot_week CHECK (week_number BETWEEN 1 AND 60),
    CONSTRAINT ck_field_week_slot_day CHECK (day_of_week IN
        ('MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY', 'SUNDAY'))
);

CREATE INDEX ix_field_week_slot_field ON field_week_slot (field_id);
