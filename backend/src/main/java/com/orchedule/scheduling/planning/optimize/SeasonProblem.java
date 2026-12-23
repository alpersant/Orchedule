package com.orchedule.scheduling.planning.optimize;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/** Input of the season optimizer: games grouped in rounds, each with the slots where it can be played. */
public final class SeasonProblem {

    /** Cost of playing on the same weekday, or at the same time, in two consecutive rounds. */
    public static final int REPEAT_COST = 40;

    private SeasonProblem() {
    }

    /**
     * A place and time where a game can be played, with the cost it has for each of the two teams.
     *
     * @param day     ISO weekday, 1 (Monday) to 7 (Sunday)
     * @param minutes minute of the day at which the game starts
     */
    public record Candidate(UUID field, Instant at, int day, int minutes, int costHome, int costAway) {

        /** A cost of at least {@link PreferenceCost#OUTSIDE} means the slot is outside a team's options. */
        public boolean outsidePreferences() {
            return costHome >= PreferenceCost.OUTSIDE || costAway >= PreferenceCost.OUTSIDE;
        }

        public boolean sameSlot(Candidate other) {
            return other != null && field.equals(other.field) && at.equals(other.at);
        }
    }

    /**
     * A game of the season. A game with {@code fixed} set keeps its slot (confirmed or manually assigned);
     * any other game chooses among {@code candidates} or stays pending when there is none.
     */
    public record GameSpec(UUID id, int round, UUID home, UUID away, String homeName, String awayName,
                           List<Candidate> candidates, Candidate fixed) {

        public boolean isFixed() {
            return fixed != null;
        }
    }

    /** Weekday and time of the last game a team played before the first round of the problem. */
    public record Previous(UUID team, int day, int minutes) {
    }

    public record Problem(List<GameSpec> games, List<Previous> previous, int durationMinutes) {
    }
}
