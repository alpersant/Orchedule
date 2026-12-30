package com.orchedule.standings.domain;

import java.util.HashSet;
import java.util.List;

/**
 * How a result becomes points, and how ties are broken. These values belong to the sport profile of a competition,
 * so no rule of a particular sport is fixed in the code.
 *
 * @param drawPoints       points of a draw; ignored when [allowDraws] is false
 * @param forfeitLossPoints points of the team that loses by walkover; it can be lower than [lossPoints]
 *                         (in basketball a normal loss gives a point and a forfeit gives none)
 * @param allowDraws       false for sports where a game always has a winner
 * @param tieBreakers      criteria applied in order to teams with equal points
 */
public record ScoringRules(int winPoints, int drawPoints, int lossPoints, int forfeitLossPoints, boolean allowDraws,
                           List<TieBreaker> tieBreakers) {

    public ScoringRules {
        if (winPoints <= lossPoints) {
            throw new IllegalArgumentException("Ganar debe dar más puntos que perder.");
        }
        if (forfeitLossPoints > lossPoints) {
            throw new IllegalArgumentException("Perder por incomparecencia no puede dar más puntos que perder jugando.");
        }
        tieBreakers = List.copyOf(tieBreakers);
        if (new HashSet<>(tieBreakers).size() != tieBreakers.size()) {
            throw new IllegalArgumentException("Un criterio de desempate no puede repetirse.");
        }
    }

    /** Rules where losing by walkover gives the same points as losing a game. */
    public ScoringRules(int winPoints, int drawPoints, int lossPoints, boolean allowDraws,
                        List<TieBreaker> tieBreakers) {
        this(winPoints, drawPoints, lossPoints, lossPoints, allowDraws, tieBreakers);
    }
}
