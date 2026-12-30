package com.orchedule.standings.domain;

/**
 * A criterion to order teams that have the same points. A competition lists them in the order they are applied.
 * Alphabetical order is always the last resort and is not listed.
 */
public enum TieBreaker {
    /** More games won. */
    WINS,
    /** Higher difference between scored and conceded. */
    SCORE_DIFFERENCE,
    /** More scored. */
    SCORE_FOR,
    /** More points in the games played only between the teams that are still tied. */
    HEAD_TO_HEAD_POINTS
}
