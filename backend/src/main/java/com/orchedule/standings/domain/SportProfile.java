package com.orchedule.standings.domain;

import java.util.UUID;

/**
 * How a competition scores a result. A preset is a ready-made starting point that cannot be edited;
 * to adjust one, the organizer creates a custom profile from it.
 *
 * @param scoreLabel what the score counts, for the screens: "Goles", "Puntos", "Sets"
 */
public record SportProfile(UUID id, String name, boolean preset, String scoreLabel, ScoringRules rules) {
}
