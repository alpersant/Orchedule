package com.orchedule.standings.domain;

import java.util.List;
import java.util.Objects;
import java.util.UUID;

/**
 * The result of a game that has been played. Games that are postponed or pending have no result.
 *
 * @param homeScore what the table counts for the home team: goals, points, or sets won
 * @param parts     the detail by set or period when the sport records it; empty otherwise
 */
public record GameResult(UUID home, UUID away, int homeScore, int awayScore, Forfeit forfeit,
                         List<PartScore> parts) {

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
        parts = parts == null ? List.of() : List.copyOf(parts);
    }

    public GameResult(UUID home, UUID away, int homeScore, int awayScore, Forfeit forfeit) {
        this(home, away, homeScore, awayScore, forfeit, List.of());
    }

    public GameResult(UUID home, UUID away, int homeScore, int awayScore) {
        this(home, away, homeScore, awayScore, Forfeit.NONE, List.of());
    }
}
