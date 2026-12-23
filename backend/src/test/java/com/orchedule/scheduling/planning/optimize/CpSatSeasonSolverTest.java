package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

/** Needs the OR-Tools native library; the tests are skipped on machines where it cannot be loaded. */
class CpSatSeasonSolverTest {

    private static final UUID FIELD = UUID.fromString("00000000-0000-0000-0000-0000000000f1");
    private static final int HOUR_19 = 19 * 60;
    private static final int HOUR_20 = 20 * 60;

    private final UUID a = UUID.randomUUID();
    private final UUID b = UUID.randomUUID();
    private final UUID c = UUID.randomUUID();
    private final UUID d = UUID.randomUUID();

    @BeforeAll
    static void requireNativeLibrary() {
        assumeTrue(CpSatSeasonSolver.available(), "OR-Tools native library is not available");
    }

    private static Candidate slot(String at, int day, int minutes, int home, int away) {
        return new Candidate(FIELD, Instant.parse(at), day, minutes, home, away);
    }

    private static GameSpec game(int round, UUID home, UUID away, List<Candidate> candidates) {
        return new GameSpec(UUID.randomUUID(), round, home, away, "H", "A", candidates, null);
    }

    private static CpSatSeasonSolver.Solution solve(Problem problem) {
        return CpSatSeasonSolver.solve(problem, Map.of(), 10_000, 1).orElseThrow();
    }

    @Test
    void theUnavoidableBadSlotIsSharedBetweenTeamsAlongTheSeason() {
        // Every round one of the two games must take the 19:00 slot (cost 10 per team). Alternating keeps
        // everybody at 10; always giving it to the same game would leave two teams at 20.
        List<Candidate> round1 = List.of(slot("2035-01-02T18:00:00Z", 2, HOUR_19, 10, 10),
                slot("2035-01-02T19:00:00Z", 2, HOUR_20, 0, 0));
        List<Candidate> round2 = List.of(slot("2035-01-03T18:00:00Z", 3, HOUR_19, 10, 10),
                slot("2035-01-03T19:00:00Z", 3, HOUR_20, 0, 0));
        Problem problem = new Problem(List.of(
                game(1, a, b, round1), game(1, c, d, round1),
                game(2, a, b, round2), game(2, c, d, round2)), List.of(), 60);

        var solution = solve(problem);
        var cost = SeasonCost.evaluate(problem, solution.assigned());

        assertTrue(solution.pending().isEmpty());
        assertTrue(solution.optimal());
        assertEquals(10, cost.metrics().worst());
        assertEquals(40, cost.metrics().total());
    }

    @Test
    void repeatingTheWeekdayAndTheHourInConsecutiveRoundsIsAvoidedWhenPossible() {
        GameSpec first = game(1, a, b, List.of(slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0)));
        GameSpec second = game(2, a, c, List.of(
                slot("2035-01-09T18:00:00Z", 2, HOUR_19, 0, 0),
                slot("2035-01-10T19:00:00Z", 3, HOUR_20, 10, 0)));

        var solution = solve(new Problem(List.of(first, second), List.of(), 60));

        assertEquals(3, solution.assigned().get(second.id()).day());
    }

    @Test
    void theLastGameBeforeTheFirstRoundCountsAsWell() {
        GameSpec first = game(5, a, b, List.of(
                slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0),
                slot("2035-01-03T19:00:00Z", 3, HOUR_20, 10, 0)));

        var solution = solve(new Problem(List.of(first), List.of(new Previous(a, 2, HOUR_19)), 60));

        assertEquals(3, solution.assigned().get(first.id()).day());
    }

    @Test
    void aGameWithoutAnyPossibleSlotStaysPendingAndTheRestIsPlaced() {
        GameSpec placed = game(1, a, b, List.of(slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0)));
        GameSpec impossible = game(1, c, d, List.of());

        var solution = solve(new Problem(List.of(placed, impossible), List.of(), 60));

        assertEquals(java.util.Set.of(impossible.id()), solution.pending());
        assertTrue(solution.assigned().containsKey(placed.id()));
    }

    @Test
    void twoGamesNeverShareAFieldAtTheSameTime() {
        Candidate only = slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0);
        GameSpec first = game(1, a, b, List.of(only));
        GameSpec second = game(1, c, d, List.of(only));

        var solution = solve(new Problem(List.of(first, second), List.of(), 60));

        assertEquals(1, solution.assigned().size());
        assertEquals(1, solution.pending().size());
    }

    @Test
    void longerGamesCannotOverlapOnTheSameField() {
        GameSpec first = game(1, a, b, List.of(slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0)));
        GameSpec second = game(1, c, d, List.of(
                slot("2035-01-02T19:00:00Z", 2, HOUR_20, 0, 0),
                slot("2035-01-02T20:00:00Z", 2, 21 * 60, 0, 0)));

        var solution = solve(new Problem(List.of(first, second), List.of(), 120));

        assertEquals(Instant.parse("2035-01-02T20:00:00Z"), solution.assigned().get(second.id()).at());
    }

    @Test
    void aFixedGameKeepsItsSlotAndBlocksOverlappingCandidates() {
        Candidate taken = slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0);
        GameSpec fixed = new GameSpec(UUID.randomUUID(), 1, a, b, "H", "A", List.of(), taken);
        GameSpec free = game(1, c, d, List.of(taken, slot("2035-01-02T19:00:00Z", 2, HOUR_20, 0, 0)));

        var solution = solve(new Problem(List.of(fixed, free), List.of(), 60));

        assertEquals(taken, solution.assigned().get(fixed.id()));
        assertEquals(Instant.parse("2035-01-02T19:00:00Z"), solution.assigned().get(free.id()).at());
    }

    @Test
    void aTeamCannotPlayTwiceInTheSameRound() {
        Candidate only = slot("2035-01-02T18:00:00Z", 2, HOUR_19, 0, 0);
        Problem problem = new Problem(List.of(game(1, a, b, List.of(only)), game(1, a, c, List.of(only))), List.of(), 60);

        assertThrows(IllegalArgumentException.class, () -> CpSatSeasonSolver.solve(problem, Map.of(), 5_000, 1));
    }
}
