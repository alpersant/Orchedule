package com.orchedule.standings.domain;

/** The score of one part of a game: a set, a period or a quarter. */
public record PartScore(int home, int away) {

    public PartScore {
        if (home < 0 || away < 0) {
            throw new IllegalArgumentException("El resultado de un set o periodo no puede ser negativo.");
        }
    }
}
