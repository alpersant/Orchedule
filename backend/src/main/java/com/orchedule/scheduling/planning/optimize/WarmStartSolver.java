package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.optimize.CpSatSeasonSolver.Solution;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * Solves a long season in two phases so the global search never starts from an empty schedule.
 * <ol>
 *   <li>Rolling windows: groups of {@value #WINDOW} rounds are solved one after another; the last round of each
 *       window is fixed context for the next one. Each window is small, so it is solved well and fast.</li>
 *   <li>Global solve: the whole season is solved with the windows' schedule as the starting point, and it can
 *       only improve on it.</li>
 * </ol>
 * Short problems skip the first phase.
 */
final class WarmStartSolver {

    static final int WINDOW = 6;
    private static final double WINDOW_SHARE = 0.35;

    private WarmStartSolver() { }

    static Optional<Solution> solve(Problem problem, Map<UUID, Candidate> hint, long budgetMillis, int workers) {
        List<Integer> rounds = problem.games().stream()
                .filter(game -> !game.isFixed())
                .map(GameSpec::round)
                .distinct()
                .sorted()
                .toList();
        if (rounds.size() <= WINDOW) {
            return CpSatSeasonSolver.solve(problem, hint, budgetMillis, workers);
        }

        int windows = (rounds.size() + WINDOW - 1) / WINDOW;
        long perWindow = Math.max(1000L, (long) (budgetMillis * WINDOW_SHARE) / windows);
        long globalBudget = Math.max(1000L, budgetMillis - perWindow * windows);

        Map<UUID, Candidate> placed = new LinkedHashMap<>();
        List<GameSpec> carried = List.of();
        for (int index = 0; index < windows; index++) {
            List<Integer> window = rounds.subList(index * WINDOW, Math.min(rounds.size(), (index + 1) * WINDOW));
            int from = window.getFirst();
            int to = window.getLast();

            List<GameSpec> specs = new ArrayList<>(carried);
            List<GameSpec> variable = new ArrayList<>();
            for (GameSpec game : problem.games()) {
                if (!game.isFixed() && game.round() >= from && game.round() <= to) {
                    variable.add(game);
                } else if (game.isFixed() && game.round() >= from - 1 && game.round() <= to + 1) {
                    specs.add(game);
                }
            }
            specs.addAll(variable);

            Map<UUID, Candidate> windowHint = new LinkedHashMap<>();
            for (GameSpec game : variable) {
                Candidate known = hint.get(game.id());
                if (known != null) {
                    windowHint.put(game.id(), known);
                }
            }
            List<Previous> previous = index == 0 ? problem.previous() : List.of();
            Optional<Solution> result = CpSatSeasonSolver.solve(
                    new Problem(specs, previous, problem.durationMinutes()), windowHint, perWindow, workers);

            List<GameSpec> next = new ArrayList<>();
            if (result.isPresent()) {
                for (GameSpec game : variable) {
                    Candidate chosen = result.get().assigned().get(game.id());
                    if (chosen == null) {
                        continue;
                    }
                    placed.put(game.id(), chosen);
                    if (game.round() == to) {
                        next.add(new GameSpec(game.id(), game.round(), game.home(), game.away(),
                                game.homeName(), game.awayName(), List.of(), chosen));
                    }
                }
            }
            carried = next;
        }

        Optional<Solution> global = CpSatSeasonSolver.solve(problem, placed.isEmpty() ? hint : placed, globalBudget, workers);
        if (global.isPresent() || placed.isEmpty()) {
            return global;
        }
        Map<UUID, Candidate> assigned = new LinkedHashMap<>(placed);
        Set<UUID> pending = new LinkedHashSet<>();
        for (GameSpec game : problem.games()) {
            if (game.isFixed()) {
                assigned.put(game.id(), game.fixed());
            } else if (!placed.containsKey(game.id())) {
                pending.add(game.id());
            }
        }
        return Optional.of(new Solution(assigned, pending, false, 0.0));
    }
}
