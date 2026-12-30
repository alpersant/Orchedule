-- Aligns the sport profile presets with the rules the sports use in practice:
--  * a team that loses by walkover can score less than one that loses a game (basketball: 1 point vs 0);
--  * football (RFEF) breaks ties with the points and then the goal difference of the games between the tied teams,
--    then the overall goal difference and the goals scored;
--  * basketball (FIBA) uses the points, the difference and the points scored in the games between the tied teams,
--    then the overall difference and the points scored;
--  * racket sports have no single standard: 3 points per won match, no draws, head to head first.

ALTER TABLE sport_profile ADD COLUMN forfeit_loss_points INT;
UPDATE sport_profile SET forfeit_loss_points = loss_points;
ALTER TABLE sport_profile ALTER COLUMN forfeit_loss_points SET NOT NULL;
ALTER TABLE sport_profile ADD CONSTRAINT ck_sport_profile_forfeit CHECK (forfeit_loss_points <= loss_points);

UPDATE sport_profile SET
    tie_breakers = 'HEAD_TO_HEAD_POINTS,HEAD_TO_HEAD_SCORE_DIFFERENCE,SCORE_DIFFERENCE,SCORE_FOR',
    updated_at = now()
WHERE id = '00000000-0000-4000-8000-000000000001';

UPDATE sport_profile SET
    forfeit_loss_points = 0,
    tie_breakers = 'HEAD_TO_HEAD_POINTS,HEAD_TO_HEAD_SCORE_DIFFERENCE,HEAD_TO_HEAD_SCORE_FOR,SCORE_DIFFERENCE,SCORE_FOR',
    updated_at = now()
WHERE id = '00000000-0000-4000-8000-000000000002';

UPDATE sport_profile SET
    win_points = 3, draw_points = 0, loss_points = 0, forfeit_loss_points = 0, allow_draws = false,
    tie_breakers = 'HEAD_TO_HEAD_POINTS,HEAD_TO_HEAD_SCORE_DIFFERENCE,SCORE_DIFFERENCE',
    updated_at = now()
WHERE id = '00000000-0000-4000-8000-000000000003';
