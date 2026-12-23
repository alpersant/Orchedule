package com.orchedule.scheduling.planning.optimize;

import com.google.ortools.Loader;
import com.google.ortools.sat.BoolVar;
import com.google.ortools.sat.CpModel;
import com.google.ortools.sat.CpSolver;
import com.google.ortools.sat.CpSolverStatus;
import com.google.ortools.sat.IntVar;
import com.google.ortools.sat.LinearArgument;
import com.google.ortools.sat.LinearExpr;
import com.google.ortools.sat.Literal;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.TreeMap;
import java.util.TreeSet;
import java.util.UUID;

/**
 * Plans every round of a season at once with Google OR-Tools CP-SAT.
 *
 * <p>Objective, in strict priority order:</p>
 * <ol>
 *   <li>place as many games as possible;</li>
 *   <li>minimize the cost of the team that is worst off over the whole season;</li>
 *   <li>minimize the total cost of all teams.</li>
 * </ol>
 *
 * <p>A team's cost is the sum of its preference costs plus a penalty each time it repeats the weekday, or the
 * time, in two consecutive rounds. Hard constraints are the candidate slots themselves (open field, valid
 * date, no booking or block) and that two games never overlap on the same field in the same round.</p>
 *
 * <p>Priorities are expressed as weights large enough that a lower priority can never outweigh a higher one,
 * so one solve gives the lexicographic optimum.</p>
 */
public final class CpSatSeasonSolver {

    private static final Logger LOG = LoggerFactory.getLogger(CpSatSeasonSolver.class);

    private static Boolean loaded;

    private CpSatSeasonSolver() {
    }

    public record Solution(Map<UUID, Candidate> assigned, Set<UUID> pending, boolean optimal, double seconds) {
    }

    /** True when the OR-Tools native library could be loaded in this JVM. */
    public static synchronized boolean available() {
        if (loaded == null) {
            try {
                Loader.loadNativeLibraries();
                loaded = true;
            } catch (Throwable e) {
                LOG.warn("OR-Tools native library is not available: {}", e.toString());
                loaded = false;
            }
        }
        return loaded;
    }

    private record Choice(Candidate candidate, BoolVar var) {
    }

    /** What a team plays in one round: one fixed slot, or the variables of the game it has to be assigned. */
    private static final class RoundSlot {
        final Candidate fixed;
        final List<Choice> choices;

        RoundSlot(Candidate fixed, List<Choice> choices) {
            this.fixed = fixed;
            this.choices = choices;
        }

        int key(Candidate c, boolean byDay) {
            return byDay ? c.day() : c.minutes();
        }
    }

    private static final class TeamAccount {
        final Map<LinearArgument, Long> terms = new LinkedHashMap<>();
        final TreeMap<Integer, RoundSlot> rounds = new TreeMap<>();
        long constant;
        long upperBound;

        void add(LinearArgument variable, long coefficient) {
            terms.merge(variable, coefficient, Long::sum);
        }
    }

    /**
     * @param hint an earlier schedule (game id to slot) used as the starting point of the search; may be empty
     * @return empty when the solver is not available or finds no solution, so the caller can fall back
     */
    public static Optional<Solution> solve(Problem problem, Map<UUID, Candidate> hint,
                                           long timeLimitMillis, int workers) {
        if (!available()) {
            return Optional.empty();
        }
        validate(problem);

        List<GameSpec> games = new ArrayList<>(problem.games());
        games.sort(Comparator.comparingInt(GameSpec::round).thenComparing(GameSpec::id));
        int duration = problem.durationMinutes();

        CpModel model = new CpModel();
        Map<UUID, List<Choice>> choicesByGame = new LinkedHashMap<>();
        Map<String, List<Choice>> byRoundAndField = new LinkedHashMap<>();
        Map<String, List<Candidate>> fixedByRoundAndField = new HashMap<>();

        for (GameSpec game : games) {
            if (game.isFixed()) {
                fixedByRoundAndField.computeIfAbsent(game.round() + "/" + game.fixed().field(), k -> new ArrayList<>())
                        .add(game.fixed());
            }
        }

        for (GameSpec game : games) {
            if (game.isFixed()) {
                continue;
            }

            List<Choice> choices = new ArrayList<>();
            for (Candidate candidate : distinctSorted(game.candidates())) {
                List<Candidate> taken = fixedByRoundAndField.getOrDefault(
                        game.round() + "/" + candidate.field(), List.of());
                if (taken.stream().anyMatch(f -> overlaps(f.at(), candidate.at(), duration))) {
                    continue;
                }
                BoolVar var = model.newBoolVar("g" + choicesByGame.size() + "_" + choices.size());
                Choice choice = new Choice(candidate, var);
                choices.add(choice);
                byRoundAndField.computeIfAbsent(game.round() + "/" + candidate.field(), k -> new ArrayList<>())
                        .add(choice);
            }

            choicesByGame.put(game.id(), choices);
            if (choices.size() > 1) {
                model.addAtMostOne(choices.stream().map(Choice::var).toArray(Literal[]::new));
            }
        }

        // Two games of the same round never overlap on a field: at most one per instant covered by a start.
        for (List<Choice> group : byRoundAndField.values()) {
            for (Instant start : new TreeSet<>(group.stream().map(c -> c.candidate().at()).toList())) {
                List<Choice> covering = group.stream()
                        .filter(c -> !c.candidate().at().isAfter(start)
                                && start.isBefore(c.candidate().at().plusSeconds(duration * 60L)))
                        .toList();
                if (covering.size() > 1) {
                    model.addAtMostOne(covering.stream().map(Choice::var).toArray(Literal[]::new));
                }
            }
        }

        Map<UUID, TeamAccount> teams = new LinkedHashMap<>();
        Map<LinearArgument, Long> objective = new LinkedHashMap<>();

        for (GameSpec game : games) {
            TeamAccount home = teams.computeIfAbsent(game.home(), k -> new TeamAccount());
            TeamAccount away = teams.computeIfAbsent(game.away(), k -> new TeamAccount());

            if (game.isFixed()) {
                Candidate f = game.fixed();
                home.constant += f.costHome();
                away.constant += f.costAway();
                home.upperBound += f.costHome() + 2L * SeasonProblem.REPEAT_COST;
                away.upperBound += f.costAway() + 2L * SeasonProblem.REPEAT_COST;
                home.rounds.put(game.round(), new RoundSlot(f, List.of()));
                away.rounds.put(game.round(), new RoundSlot(f, List.of()));
                continue;
            }

            List<Choice> choices = choicesByGame.get(game.id());
            int maxHome = 0;
            int maxAway = 0;
            for (Choice choice : choices) {
                Candidate c = choice.candidate();
                home.add(choice.var(), c.costHome());
                away.add(choice.var(), c.costAway());
                objective.merge(choice.var(), (long) c.costHome() + c.costAway(), Long::sum);
                maxHome = Math.max(maxHome, c.costHome());
                maxAway = Math.max(maxAway, c.costAway());
            }
            home.upperBound += maxHome + 2L * SeasonProblem.REPEAT_COST;
            away.upperBound += maxAway + 2L * SeasonProblem.REPEAT_COST;
            home.rounds.put(game.round(), new RoundSlot(null, choices));
            away.rounds.put(game.round(), new RoundSlot(null, choices));
        }

        int firstRound = games.stream().mapToInt(GameSpec::round).min().orElse(0);
        Map<UUID, Previous> previous = new HashMap<>();
        problem.previous().forEach(p -> previous.put(p.team(), p));

        for (Map.Entry<UUID, TeamAccount> entry : teams.entrySet()) {
            TeamAccount account = entry.getValue();
            Previous before = previous.get(entry.getKey());

            if (before != null && account.rounds.containsKey(firstRound)) {
                Candidate pseudo = new Candidate(null, Instant.EPOCH, before.day(), before.minutes(), 0, 0);
                addRepetitions(model, account, new RoundSlot(pseudo, List.of()), account.rounds.get(firstRound), objective);
                account.upperBound += 2L * SeasonProblem.REPEAT_COST;
            }

            Integer last = null;
            for (Map.Entry<Integer, RoundSlot> round : account.rounds.entrySet()) {
                if (last != null && round.getKey() - last == 1) {
                    addRepetitions(model, account, account.rounds.get(last), round.getValue(), objective);
                }
                last = round.getKey();
            }
        }

        long worstBound = 1;
        long totalBound = 1;
        for (TeamAccount account : teams.values()) {
            worstBound = Math.max(worstBound, account.upperBound + account.constant);
            totalBound += account.upperBound + account.constant;
        }
        long totalWeight = totalBound + 1;
        long placedBonus = totalWeight * worstBound + totalBound + 1;

        IntVar worst = model.newIntVar(0, worstBound, "worst");
        for (TeamAccount account : teams.values()) {
            List<LinearArgument> args = new ArrayList<>();
            List<Long> coefficients = new ArrayList<>();
            account.terms.forEach((variable, coefficient) -> {
                args.add(variable);
                coefficients.add(coefficient);
            });
            args.add(worst);
            coefficients.add(-1L);
            model.addLessOrEqual(LinearExpr.weightedSum(args.toArray(LinearArgument[]::new),
                    coefficients.stream().mapToLong(Long::longValue).toArray()), -account.constant);
        }

        for (List<Choice> choices : choicesByGame.values()) {
            for (Choice choice : choices) {
                objective.merge(choice.var(), -placedBonus, Long::sum);
            }
        }
        objective.merge(worst, totalWeight, Long::sum);

        // Teams' total cost is already inside the per-choice and per-repetition terms of the objective.
        model.minimize(LinearExpr.weightedSum(objective.keySet().toArray(LinearArgument[]::new),
                objective.values().stream().mapToLong(Long::longValue).toArray()));

        for (GameSpec game : games) {
            Candidate hinted = hint.get(game.id());
            if (game.isFixed()) {
                continue;
            }
            for (Choice choice : choicesByGame.get(game.id())) {
                model.addHint(choice.var(), hinted != null && hinted.sameSlot(choice.candidate()));
            }
        }

        CpSolver solver = new CpSolver();
        solver.getParameters()
                .setMaxTimeInSeconds(timeLimitMillis / 1000.0)
                .setNumWorkers(workers)
                .setRandomSeed(1);

        CpSolverStatus status = solver.solve(model);
        if (status != CpSolverStatus.OPTIMAL && status != CpSolverStatus.FEASIBLE) {
            LOG.warn("Season optimizer finished without a solution: {}", status);
            return Optional.empty();
        }

        Map<UUID, Candidate> assigned = new LinkedHashMap<>();
        Set<UUID> pending = new LinkedHashSet<>();
        for (GameSpec game : games) {
            if (game.isFixed()) {
                assigned.put(game.id(), game.fixed());
                continue;
            }
            Candidate chosen = null;
            for (Choice choice : choicesByGame.get(game.id())) {
                if (Boolean.TRUE.equals(solver.booleanValue(choice.var()))) {
                    chosen = choice.candidate();
                    break;
                }
            }
            if (chosen == null) {
                pending.add(game.id());
            } else {
                assigned.put(game.id(), chosen);
            }
        }

        return Optional.of(new Solution(assigned, pending, status == CpSolverStatus.OPTIMAL, solver.wallTime()));
    }

    /** Penalizes playing the same weekday, or at the same time, in two consecutive rounds. */
    private static void addRepetitions(CpModel model, TeamAccount account, RoundSlot first, RoundSlot second,
                                       Map<LinearArgument, Long> objective) {
        for (boolean byDay : new boolean[]{true, false}) {
            Map<Integer, List<BoolVar>> a = group(first, byDay);
            Map<Integer, List<BoolVar>> b = group(second, byDay);

            if (first.fixed != null && second.fixed != null) {
                if (first.key(first.fixed, byDay) == second.key(second.fixed, byDay)) {
                    account.constant += SeasonProblem.REPEAT_COST;
                }
                continue;
            }

            if (first.fixed != null || second.fixed != null) {
                RoundSlot fixedSide = first.fixed != null ? first : second;
                Map<Integer, List<BoolVar>> variableSide = first.fixed != null ? b : a;
                for (BoolVar var : variableSide.getOrDefault(fixedSide.key(fixedSide.fixed, byDay), List.of())) {
                    account.add(var, SeasonProblem.REPEAT_COST);
                    objective.merge(var, (long) SeasonProblem.REPEAT_COST, Long::sum);
                }
                continue;
            }

            for (Map.Entry<Integer, List<BoolVar>> entry : a.entrySet()) {
                List<BoolVar> other = b.get(entry.getKey());
                if (other == null) {
                    continue;
                }

                BoolVar repeated = model.newBoolVar("repeat");
                List<LinearArgument> args = new ArrayList<>(entry.getValue());
                args.addAll(other);
                args.add(repeated);
                long[] coefficients = new long[args.size()];
                java.util.Arrays.fill(coefficients, 1L);
                coefficients[coefficients.length - 1] = -1L;

                model.addLessOrEqual(LinearExpr.weightedSum(args.toArray(LinearArgument[]::new), coefficients), 1);
                account.add(repeated, SeasonProblem.REPEAT_COST);
                objective.merge(repeated, (long) SeasonProblem.REPEAT_COST, Long::sum);
            }
        }
    }

    private static Map<Integer, List<BoolVar>> group(RoundSlot slot, boolean byDay) {
        Map<Integer, List<BoolVar>> grouped = new HashMap<>();
        for (Choice choice : slot.choices) {
            grouped.computeIfAbsent(slot.key(choice.candidate(), byDay), k -> new ArrayList<>()).add(choice.var());
        }
        return grouped;
    }

    private static List<Candidate> distinctSorted(List<Candidate> candidates) {
        Map<String, Candidate> distinct = new LinkedHashMap<>();
        candidates.stream()
                .sorted(Comparator.comparingInt((Candidate c) -> c.costHome() + c.costAway())
                        .thenComparing(Candidate::at)
                        .thenComparing(Candidate::field))
                .forEach(c -> distinct.putIfAbsent(c.field() + "@" + c.at(), c));
        return new ArrayList<>(distinct.values());
    }

    private static boolean overlaps(Instant a, Instant b, int durationMinutes) {
        long window = durationMinutes * 60L;
        return a.isBefore(b.plusSeconds(window)) && b.isBefore(a.plusSeconds(window));
    }

    private static void validate(Problem problem) {
        if (problem.durationMinutes() < 1) {
            throw new IllegalArgumentException("Duración de partido inválida");
        }

        Set<UUID> ids = new HashSet<>();
        Map<Integer, Set<UUID>> teamsByRound = new HashMap<>();
        for (GameSpec game : problem.games()) {
            Set<UUID> inRound = teamsByRound.computeIfAbsent(game.round(), k -> new HashSet<>());
            if (game.home().equals(game.away()) || !ids.add(game.id())
                    || !inRound.add(game.home()) || !inRound.add(game.away())) {
                throw new IllegalArgumentException(
                        "Los cruces contienen equipos o identificadores duplicados en la jornada");
            }
        }
    }
}
