package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assumptions.assumeTrue;

/** Needs the OR-Tools native library: the tests are skipped on machines where it cannot be loaded. */
class WarmStartSolverTest {

    private static final UUID FIELD = UUID.fromString("00000000-0000-0000-0000-0000000000f2");
    private static final Instant FIRST_WEEK = Instant.parse("2035-01-02T18:00:00Z");

    private final UUID a = UUID.randomUUID();
    private final UUID b = UUID.randomUUID();
    private final UUID c = UUID.randomUUID();
    private final UUID d = UUID.randomUUID();

    @BeforeAll
    static void requireNativeLibrary() {
        assumeTrue(CpSatSeasonSolver.available(), "OR-Tools native library is not available");
    }

    private List<GameSpec> season(int rounds) {
        List<GameSpec> games = new ArrayList<>();
        for (int round = 1; round <= rounds; round++) {
            Instant base = FIRST_WEEK.plusSeconds(7L * 86400 * (round - 1));
            List<Candidate> slots = List.of(
                    new Candidate(FIELD, base, 2, 1080, 0, 0),
                    new Candidate(FIELD, base.plusSeconds(3600), 2, 1140, 0, 0));
            games.add(new GameSpec(UUID.randomUUID(), round, a, b, "A", "B", slots, null));
            games.add(new GameSpec(UUID.randomUUID(), round, c, d, "C", "D", slots, null));
        }
        return games;
    }

    @Test
    void aLongSeasonIsSolvedInWindowsAndEveryGameIsPlaced() {
        List<GameSpec> games = season(WarmStartSolver.WINDOW + 3);

        var solution = WarmStartSolver.solve(new Problem(games, List.of(), 60), Map.of(), 20000, 1).orElseThrow();

        assertTrue(solution.pending().isEmpty());
        assertEquals(games.size(), solution.assigned().size());
    }

    @Test
    void aShortSeasonIsSolvedDirectly() {
        List<GameSpec> games = season(2);

        var solution = WarmStartSolver.solve(new Problem(games, List.of(), 60), Map.of(), 10000, 1).orElseThrow();

        assertTrue(solution.pending().isEmpty());
        assertEquals(4, solution.assigned().size());
    }
}
