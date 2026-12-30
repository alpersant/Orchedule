package com.orchedule.standings.domain;

import java.util.UUID;

/**
 * How a competition scores a result. A preset is a ready-made starting point that cannot be edited;
 * to adjust one, the organizer creates a custom profile from it.
 *
 * @param scoreLabel what the score counts, for the screens: "Goles", "Puntos", "Sets"
 * @param format     how a result is entered: one score per team, or set by set
 */
public record SportProfile(UUID id, String name, boolean preset, String scoreLabel, ScoringRules rules,
                           ResultFormat format) {

    public SportProfile {
        format = format == null ? ResultFormat.SINGLE_SCORE : format;
    }

    public SportProfile(UUID id, String name, boolean preset, String scoreLabel, ScoringRules rules) {
        this(id, name, preset, scoreLabel, rules, ResultFormat.SINGLE_SCORE);
    }
}
