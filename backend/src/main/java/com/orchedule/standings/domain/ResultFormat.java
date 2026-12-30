package com.orchedule.standings.domain;

import java.util.List;
import java.util.Objects;
import java.util.UUID;

/**
 * How a sport records a result, and the checks that follow from it.
 *
 * <p>With [scoreFromParts] (racket sports, volleyball) the organizer enters each set and the score of the game
 * is the number of sets each side won, so it can never disagree with the sets. A game ends when a side wins
 * [partsToWin] sets. Otherwise (football, basketball) the organizer enters one score per team, and the
 * periods, if entered, must add up to it.
 *
 * @param partsToWin sets a side needs to win the game; 2 is a best of three. Only used with [scoreFromParts]
 */
public record ResultFormat(boolean scoreFromParts, int partsToWin) {

    public static final ResultFormat SINGLE_SCORE = new ResultFormat(false, 0);

    public ResultFormat {
        if (partsToWin < 0) {
            throw new IllegalArgumentException("Los sets para ganar no pueden ser negativos.");
        }
        if (scoreFromParts && partsToWin < 1) {
            throw new IllegalArgumentException("Indica cuántos sets hay que ganar para ganar el partido.");
        }
    }

    /**
     * Builds the result of a game from what the organizer entered, or explains what is wrong.
     * [homeScore] and [awayScore] may be null when they follow from the sets.
     */
    public GameResult build(UUID home, UUID away, Integer homeScore, Integer awayScore, Forfeit forfeit,
                            List<PartScore> parts, boolean allowDraws) {
        Forfeit walkover = forfeit == null ? Forfeit.NONE : forfeit;
        List<PartScore> played = parts == null ? List.of() : List.copyOf(parts);

        if (walkover != Forfeit.NONE) {
            return walkover(home, away, homeScore, awayScore, walkover, played);
        }
        return scoreFromParts
                ? fromParts(home, away, homeScore, awayScore, played)
                : singleScore(home, away, homeScore, awayScore, played, allowDraws);
    }

    private GameResult walkover(UUID home, UUID away, Integer homeScore, Integer awayScore, Forfeit forfeit,
                                List<PartScore> played) {
        if (homeScore == null && awayScore == null) {
            if (!scoreFromParts) {
                throw new IllegalArgumentException("Indica el marcador que se anota por la incomparecencia.");
            }
            boolean homeWins = forfeit == Forfeit.HOME_WINS;
            return new GameResult(home, away, homeWins ? partsToWin : 0, homeWins ? 0 : partsToWin, forfeit, played);
        }
        if (homeScore == null || awayScore == null) {
            throw new IllegalArgumentException("Indica el marcador de los dos equipos.");
        }
        return new GameResult(home, away, homeScore, awayScore, forfeit, played);
    }

    private GameResult fromParts(UUID home, UUID away, Integer homeScore, Integer awayScore,
                                 List<PartScore> played) {
        if (played.isEmpty()) {
            throw new IllegalArgumentException("Indica el resultado de cada set.");
        }
        int homeSets = 0;
        int awaySets = 0;
        for (PartScore part : played) {
            if (homeSets == partsToWin || awaySets == partsToWin) {
                throw new IllegalArgumentException("Hay sets después de que el partido estuviera decidido.");
            }
            if (part.home() == part.away()) {
                throw new IllegalArgumentException("Un set no puede acabar en empate.");
            }
            if (part.home() > part.away()) {
                homeSets++;
            } else {
                awaySets++;
            }
        }
        if (homeSets != partsToWin && awaySets != partsToWin) {
            throw new IllegalArgumentException(
                    "El partido no está terminado: un lado debe ganar " + partsToWin + " sets.");
        }
        if ((homeScore != null && !Objects.equals(homeScore, homeSets))
                || (awayScore != null && !Objects.equals(awayScore, awaySets))) {
            throw new IllegalArgumentException("El marcador no coincide con los sets.");
        }
        return new GameResult(home, away, homeSets, awaySets, Forfeit.NONE, played);
    }

    private GameResult singleScore(UUID home, UUID away, Integer homeScore, Integer awayScore,
                                   List<PartScore> played, boolean allowDraws) {
        if (homeScore == null || awayScore == null) {
            throw new IllegalArgumentException("Indica el marcador de los dos equipos.");
        }
        if (homeScore.equals(awayScore) && !allowDraws) {
            throw new IllegalArgumentException("Esta competición no admite empates.");
        }
        if (!played.isEmpty()) {
            int homeTotal = played.stream().mapToInt(PartScore::home).sum();
            int awayTotal = played.stream().mapToInt(PartScore::away).sum();
            if (homeTotal != homeScore || awayTotal != awayScore) {
                throw new IllegalArgumentException("La suma de los periodos no coincide con el marcador.");
            }
        }
        return new GameResult(home, away, homeScore, awayScore, Forfeit.NONE, played);
    }
}
