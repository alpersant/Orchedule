package com.orchedule.standings.domain;

/**
 * A criterion to order teams that have the same points. A competition lists them in the order they are applied.
 * Alphabetical order is always the last resort and is not listed.
 *
 * <p>The "head to head" criteria look only at the games played between the teams that are still tied at that
 * moment, as if the other teams did not exist.
 */
public enum TieBreaker {
    /** More games won. */
    WINS,
    /** Higher difference between scored and conceded, over the whole competition. */
    SCORE_DIFFERENCE,
    /** More scored, over the whole competition. */
    SCORE_FOR,
    /** More points in the games between the tied teams. */
    HEAD_TO_HEAD_POINTS,
    /** Higher difference between scored and conceded in the games between the tied teams. */
    HEAD_TO_HEAD_SCORE_DIFFERENCE,
    /** More scored in the games between the tied teams. */
    HEAD_TO_HEAD_SCORE_FOR,
    /** Higher difference between the scored and conceded in every set or period (games in racket sports). */
    PART_DIFFERENCE,
    /** More scored in every set or period (games in racket sports). */
    PART_FOR
}
