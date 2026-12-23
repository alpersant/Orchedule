package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Measures a schedule with the same costs the optimizer minimizes, so a plan can be compared before and after.
 *
 * <p>The cost of a team is the sum of its preference costs plus {@link SeasonProblem#REPEAT_COST} each time it
 * plays on the same weekday, or at the same time, in two consecutive rounds.</p>
 */
public final class SeasonCost {

    private SeasonCost() {
    }

    public record Metrics(int games, int pending, int outsideGames, long total, long worst, double mean, double deviation) {
    }

    public record Evaluation(Metrics metrics, Map<UUID, Long> costByTeam, Map<UUID, Integer> outsideByTeam) {
    }

    /** {@code assignment} maps a game id to its slot; games missing from it count as pending. */
    public static Evaluation evaluate(Problem problem, Map<UUID, Candidate> assignment) {
        Map<UUID, List<Map.Entry<Integer, Candidate>>> byTeam = new LinkedHashMap<>();
        Map<UUID, Long> cost = new LinkedHashMap<>();
        Map<UUID, Integer> outside = new LinkedHashMap<>();
        int pending = 0;
        int outsideGames = 0;
        int assigned = 0;

        for (GameSpec game : problem.games()) {
            for (UUID team : List.of(game.home(), game.away())) {
                cost.putIfAbsent(team, 0L);
                outside.putIfAbsent(team, 0);
            }

            Candidate slot = assignment.get(game.id());
            if (slot == null) {
                pending++;
                continue;
            }

            assigned++;
            cost.merge(game.home(), (long) slot.costHome(), Long::sum);
            cost.merge(game.away(), (long) slot.costAway(), Long::sum);
            if (slot.costHome() >= PreferenceCost.OUTSIDE) {
                outside.merge(game.home(), 1, Integer::sum);
            }
            if (slot.costAway() >= PreferenceCost.OUTSIDE) {
                outside.merge(game.away(), 1, Integer::sum);
            }
            if (slot.outsidePreferences()) {
                outsideGames++;
            }

            byTeam.computeIfAbsent(game.home(), k -> new ArrayList<>()).add(Map.entry(game.round(), slot));
            byTeam.computeIfAbsent(game.away(), k -> new ArrayList<>()).add(Map.entry(game.round(), slot));
        }

        int firstRound = problem.games().stream().mapToInt(GameSpec::round).min().orElse(0);
        Map<UUID, Previous> previous = new HashMap<>();
        problem.previous().forEach(p -> previous.put(p.team(), p));

        byTeam.forEach((team, played) -> {
            played.sort(Comparator.comparingInt(Map.Entry::getKey));
            long extra = 0;

            Previous before = previous.get(team);
            if (before != null && played.getFirst().getKey() == firstRound) {
                extra += repeats(before.day(), before.minutes(), played.getFirst().getValue());
            }
            for (int i = 1; i < played.size(); i++) {
                var a = played.get(i - 1);
                var b = played.get(i);
                if (b.getKey() - a.getKey() == 1) {
                    extra += repeats(a.getValue().day(), a.getValue().minutes(), b.getValue());
                }
            }
            cost.merge(team, extra, Long::sum);
        });

        long total = cost.values().stream().mapToLong(Long::longValue).sum();
        long worst = cost.values().stream().mapToLong(Long::longValue).max().orElse(0);
        double mean = cost.isEmpty() ? 0 : (double) total / cost.size();
        double variance = cost.values().stream().mapToDouble(v -> (v - mean) * (v - mean)).average().orElse(0);

        Metrics metrics = new Metrics(assigned, pending, outsideGames, total, worst,
                Math.round(mean * 10.0) / 10.0, Math.round(Math.sqrt(variance) * 10.0) / 10.0);
        return new Evaluation(metrics, cost, outside);
    }

    private static int repeats(int day, int minutes, Candidate next) {
        return (day == next.day() ? SeasonProblem.REPEAT_COST : 0)
                + (minutes == next.minutes() ? SeasonProblem.REPEAT_COST : 0);
    }
}
