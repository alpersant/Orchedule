package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;

class SeasonCostTest {

    private static final UUID FIELD = UUID.randomUUID();
    private final UUID x = UUID.randomUUID();
    private final UUID y = UUID.randomUUID();
    private final UUID z = UUID.randomUUID();

    private static Candidate slot(String at, int day, int minutes, int home, int away) {
        return new Candidate(FIELD, Instant.parse(at), day, minutes, home, away);
    }

    private GameSpec game(int round, UUID home, UUID away) {
        return new GameSpec(UUID.randomUUID(), round, home, away, "H", "A", List.of(), null);
    }

    @Test
    void addsThePreferenceCostOfEachTeam() {
        GameSpec game = game(1, x, y);
        Problem problem = new Problem(List.of(game), List.of(), 60);

        var result = SeasonCost.evaluate(problem, Map.of(game.id(), slot("2035-01-02T18:00:00Z", 2, 1140, 10, 30)));

        assertEquals(10, result.costByTeam().get(x));
        assertEquals(30, result.costByTeam().get(y));
        assertEquals(40, result.metrics().total());
        assertEquals(30, result.metrics().worst());
    }

    @Test
    void repeatingTheWeekdayAndTheTimeInConsecutiveRoundsAddsTwoPenalties() {
        GameSpec first = game(1, x, y);
        GameSpec second = game(2, x, z);
        Problem problem = new Problem(List.of(first, second), List.of(), 60);

        var result = SeasonCost.evaluate(problem, Map.of(
                first.id(), slot("2035-01-02T18:00:00Z", 2, 1140, 0, 0),
                second.id(), slot("2035-01-09T18:00:00Z", 2, 1140, 0, 0)));

        assertEquals(2 * SeasonProblem.REPEAT_COST, result.costByTeam().get(x));
        assertEquals(0, result.costByTeam().get(y));
    }

    @Test
    void roundsThatAreNotConsecutiveDoNotCountAsRepetition() {
        GameSpec first = game(1, x, y);
        GameSpec third = game(3, x, z);
        Problem problem = new Problem(List.of(first, third), List.of(), 60);

        var result = SeasonCost.evaluate(problem, Map.of(
                first.id(), slot("2035-01-02T18:00:00Z", 2, 1140, 0, 0),
                third.id(), slot("2035-01-16T18:00:00Z", 2, 1140, 0, 0)));

        assertEquals(0, result.metrics().total());
    }

    @Test
    void theLastGameBeforeTheFirstRoundIsComparedWithTheFirstRound() {
        GameSpec first = game(5, x, y);
        Problem problem = new Problem(List.of(first), List.of(new Previous(x, 2, 1140)), 60);

        var result = SeasonCost.evaluate(problem, Map.of(first.id(), slot("2035-01-02T18:00:00Z", 2, 1140, 0, 0)));

        assertEquals(2 * SeasonProblem.REPEAT_COST, result.costByTeam().get(x));
    }

    @Test
    void gamesWithoutSlotCountAsPendingAndOutsideGamesAreCounted() {
        GameSpec placed = game(1, x, y);
        GameSpec pending = game(1, z, UUID.randomUUID());
        Problem problem = new Problem(List.of(placed, pending), List.of(), 60);

        var result = SeasonCost.evaluate(problem, Map.of(
                placed.id(), slot("2035-01-02T18:00:00Z", 2, 1140, PreferenceCost.OUTSIDE + 10, 0)));

        assertEquals(1, result.metrics().pending());
        assertEquals(1, result.metrics().outsideGames());
        assertEquals(1, result.outsideByTeam().get(x));
        assertEquals(0, result.outsideByTeam().get(y));
    }
}
