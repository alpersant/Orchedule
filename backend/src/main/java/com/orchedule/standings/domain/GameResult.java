package com.orchedule.standings.domain;

import java.util.Objects;
import java.util.UUID;

/** The result of a game that has been played. Games that are postponed or pending have no result. */
public record GameResult(UUID home, UUID away, int homeScore, int awayScore, Forfeit forfeit) {

    public GameResult {
        Objects.requireNonNull(home, "home");
        Objects.requireNonNull(away, "away");
        if (home.equals(away)) {
            throw new IllegalArgumentException("Un equipo no puede jugar contra sí mismo.");
        }
        if (homeScore < 0 || awayScore < 0) {
            throw new IllegalArgumentException("El resultado no puede ser negativo.");
        }
        forfeit = forfeit == null ? Forfeit.NONE : forfeit;
    }

    public GameResult(UUID home, UUID away, int homeScore, int awayScore) {
        this(home, away, homeScore, awayScore, Forfeit.NONE);
    }
}
