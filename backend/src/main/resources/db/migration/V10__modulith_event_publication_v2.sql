-- Spring Modulith 2.x amplia el registro de publicaciones de eventos con un estado explicito,
-- el numero de intentos y la fecha de la ultima reenvio. V1 creo la tabla con el esquema anterior,
-- asi que una base de datos creada solo con migraciones no pasaba la validacion de Hibernate
-- ("missing column [completion_attempts] in table [event_publication]").
--
-- Aditiva e idempotente (IF NOT EXISTS): no altera V1-V9 y es inocua en bases de datos que ya
-- tuvieran estas columnas. Esquema alineado con el apendice oficial de Spring Modulith para PostgreSQL.

ALTER TABLE event_publication
    ADD COLUMN IF NOT EXISTS status VARCHAR(20),
    ADD COLUMN IF NOT EXISTS completion_attempts INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS last_resubmission_date TIMESTAMP WITH TIME ZONE;

-- Las publicaciones anteriores se interpretan segun su fecha de finalizacion.
UPDATE event_publication
SET status = CASE WHEN completion_date IS NULL THEN 'PUBLISHED' ELSE 'COMPLETED' END
WHERE status IS NULL;
