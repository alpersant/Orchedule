package com.orchedule.standings.domain;

import java.util.HashSet;
import java.util.List;

/**
 * How a result becomes points, and how ties are broken. These values belong to the sport profile of a competition,
 * so no rule of a particular sport is fixed in the code.
 *
 * @param drawPoints  points of a draw; ignored when [allowDraws] is false
 * @param allowDraws  false for sports where a game always has a winner
 * @param tieBreakers criteria applied in order to teams with equal points
 */
public record ScoringRules(int winPoints, int drawPoints, int lossPoints, boolean allowDraws,
                           List<TieBreaker> tieBreakers) {

    public ScoringRules {
        if (winPoints <= lossPoints) {
            throw new IllegalArgumentException("Ganar debe dar más puntos que perder.");
        }
        tieBreakers = List.copyOf(tieBreakers);
        if (new HashSet<>(tieBreakers).size() != tieBreakers.size()) {
            throw new IllegalArgumentException("Un criterio de desempate no puede repetirse.");
        }
    }
}
