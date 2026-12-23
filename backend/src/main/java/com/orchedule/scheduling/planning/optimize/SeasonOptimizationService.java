package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.optimize.CpSatSeasonSolver.Solution;
import com.orchedule.scheduling.planning.optimize.SeasonCost.Evaluation;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import com.orchedule.scheduling.planning.partial.PartialPlanningEngine;
import com.orchedule.scheduling.planning.partial.PartialPlanningRepository;
import com.orchedule.scheduling.planning.partial.PartialSlotResolver;
import com.orchedule.scheduling.planning.partial.PlanningData.Game;
import com.orchedule.scheduling.planning.partial.PlanningData.History;
import com.orchedule.scheduling.planning.partial.PlanningData.Issue;
import com.orchedule.scheduling.planning.partial.PlanningData.Options;
import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import com.orchedule.scheduling.planning.partial.PlanningData.Round;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Plans all the pending rounds of a season together, so the cost of the unavoidable bad slots is shared
 * between teams along the whole season and not decided round by round.
 *
 * <p>The default mode is a preview: it computes the new schedule and compares it with the current one without
 * changing anything. Applying it replaces the drafts of the rounds that are not confirmed. Confirmed games,
 * games assigned by hand, and deferred games are never moved.</p>
 */
@Service
public class SeasonOptimizationService {

    public record Metrics(int games, int pending, int outsideGames, long totalCost, long worstTeamCost,
                          double meanTeamCost, double deviation) {
    }

    public record TeamLine(UUID teamId, String teamName, long costBefore, long costAfter,
                           int outsideBefore, int outsideAfter) {
    }

    public record Report(boolean applied, boolean improved, boolean optimal, double solveSeconds, int rounds,
                         Metrics before, Metrics after, List<TeamLine> teams) {
    }

    private final NamedParameterJdbcTemplate db;
    private final PartialPlanningRepository repo;
    private final PartialSlotResolver resolver;
    private final SeasonContextPort seasons;
    private final long timeLimitMillis;
    private final int workers;

    public SeasonOptimizationService(NamedParameterJdbcTemplate db, PartialPlanningRepository repo,
                                     PartialSlotResolver resolver, SeasonContextPort seasons,
                                     @Value("${orchedule.planning.optimizer.time-limit-ms:15000}") long timeLimitMillis,
                                     @Value("${orchedule.planning.optimizer.workers:1}") int workers) {
        if (timeLimitMillis < 1000 || timeLimitMillis > 120_000 || workers < 0 || workers > 16) {
            throw new IllegalArgumentException("Límites del optimizador de temporada inválidos");
        }
        this.db = db;
        this.repo = repo;
        this.resolver = resolver;
        this.seasons = seasons;
        this.timeLimitMillis = timeLimitMillis;
        this.workers = workers;
    }

    private static ResponseStatusException conflict(String text) {
        return new ResponseStatusException(HttpStatus.CONFLICT, text);
    }

    private record RoundData(Round round, List<Game> games, Options options) {
    }

    @Transactional(timeout = 150)
    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    public Report optimize(UUID season, boolean apply) {
        repo.lock(season);
        seasons.assertSeasonIsSchedulable(season);

        List<Integer> numbers = db.queryForList(
                "SELECT round_number FROM fixture_round WHERE season_id=:s ORDER BY round_number",
                Map.of("s", season), Integer.class);

        List<Round> targets = new ArrayList<>();
        for (int number : numbers) {
            Round round = repo.round(season, number);
            if (round.status().equals("UNSCHEDULED") || round.status().equals("DRAFT")) {
                targets.add(round);
            }
        }
        if (targets.isEmpty()) {
            throw conflict("No hay jornadas pendientes de planificar en esta temporada.");
        }
        for (Round round : targets) {
            if (repo.activeLegacy(round)) {
                throw conflict("Hay reservas individuales anteriores activas en la semana de la jornada "
                        + round.number() + ". Revísalas y cancélalas explícitamente antes de optimizar.");
            }
        }

        UUID competition = seasons.getCompetitionIdForSeason(season);
        ZoneId zone = targets.getFirst().zone();
        int duration = targets.getFirst().duration();

        List<RoundData> data = new ArrayList<>();
        Set<UUID> teamIds = new HashSet<>();
        for (Round round : targets) {
            List<Game> games = repo.games(round).stream()
                    .filter(g -> !repo.isDeferred(g.id()) && !(g.field() == null && repo.isManual(g.id())))
                    .toList();
            if (games.isEmpty()) {
                continue;
            }
            for (Game game : games) {
                teamIds.add(game.home());
                teamIds.add(game.away());
            }
            data.add(new RoundData(round, games, resolver.resolve(round, games)));
        }
        if (data.isEmpty()) {
            throw conflict("Las jornadas pendientes no tienen partidos que planificar.");
        }

        Map<UUID, Preferences> preferences = repo.preferences(competition, teamIds);

        List<GameSpec> specs = new ArrayList<>();
        Map<UUID, Candidate> current = new LinkedHashMap<>();
        Map<UUID, String> names = new HashMap<>();

        for (RoundData round : data) {
            for (Game game : round.games()) {
                names.put(game.home(), game.homeName());
                names.put(game.away(), game.awayName());
                Preferences home = preferences.get(game.home());
                Preferences away = preferences.get(game.away());

                if (game.at() != null && game.field() != null) {
                    current.put(game.id(), candidate(game.field(), game.at(), zone, home, away));
                }

                boolean fixed = repo.isIndividuallyConfirmed(game.id()) || repo.isManual(game.id());
                if (fixed) {
                    if (game.at() == null || game.field() == null) {
                        throw conflict("Hay un partido confirmado o manual sin fecha o campo; revísalo antes de optimizar.");
                    }
                    specs.add(new GameSpec(game.id(), round.round().number(), game.home(), game.away(),
                            game.homeName(), game.awayName(), List.of(),
                            candidate(game.field(), game.at(), zone, home, away)));
                    continue;
                }

                List<Candidate> candidates = round.options().relaxed().getOrDefault(game.id(), List.of()).stream()
                        .map(slot -> candidate(slot.field(), slot.at(), zone, home, away))
                        .toList();
                specs.add(new GameSpec(game.id(), round.round().number(), game.home(), game.away(),
                        game.homeName(), game.awayName(), candidates, null));
            }
        }

        Problem problem = new Problem(specs, previous(targets.getFirst(), zone), duration);
        Evaluation before = SeasonCost.evaluate(problem, current);

        Solution solution = CpSatSeasonSolver.solve(problem, current, timeLimitMillis, workers)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                        "El optimizador de temporada no está disponible en este servidor."));
        Evaluation after = SeasonCost.evaluate(problem, solution.assigned());

        boolean improved = better(after, before);
        boolean applied = false;

        if (apply && improved) {
            for (RoundData round : data) {
                save(round, solution);
            }
            applied = true;
        }

        return new Report(applied, improved, solution.optimal(), solution.seconds(), data.size(),
                metrics(before), metrics(after), lines(before, after, names));
    }

    /** Fewer pending games first, then a lower worst team, then a lower total. */
    private static boolean better(Evaluation after, Evaluation before) {
        var a = after.metrics();
        var b = before.metrics();
        if (a.pending() != b.pending()) {
            return a.pending() < b.pending();
        }
        if (a.worst() != b.worst()) {
            return a.worst() < b.worst();
        }
        return a.total() < b.total();
    }

    private void save(RoundData round, Solution solution) {
        Map<UUID, PartialPlanningEngine.Slot> assigned = new LinkedHashMap<>();
        Map<UUID, Issue> issues = new LinkedHashMap<>();

        for (Game game : round.games()) {
            Candidate slot = solution.assigned().get(game.id());
            if (slot != null) {
                assigned.put(game.id(), new PartialPlanningEngine.Slot(slot.field(), slot.at(), 0));
                continue;
            }

            Issue issue = round.options().issues().get(game.id());
            if (issue == null) {
                issue = new Issue("JOINT_CAPACITY_CONFLICT",
                        "No se asignó una franja en la planificación de temporada: compite por recursos con otros "
                                + "partidos. Puede ser necesario ampliar la disponibilidad de campos.",
                        round.options().counts().get(game.id()));
            }
            issues.put(game.id(), issue);
        }

        repo.saveDraft(round.round(), round.games(), assigned, issues,
                repo.earlierIncomplete(round.round()), !solution.optimal());
        repo.audit(round.round(), "REGENERATE");
    }

    private List<Previous> previous(Round first, ZoneId zone) {
        Map<UUID, Previous> latest = new LinkedHashMap<>();
        for (History history : repo.history(first)) {
            ZonedDateTime local = history.at().atZone(zone);
            latest.putIfAbsent(history.team(), new Previous(history.team(), local.getDayOfWeek().getValue(),
                    local.getHour() * 60 + local.getMinute()));
        }
        return new ArrayList<>(latest.values());
    }

    private static Candidate candidate(UUID field, java.time.Instant at, ZoneId zone, Preferences home, Preferences away) {
        ZonedDateTime local = at.atZone(zone);
        return new Candidate(field, at, local.getDayOfWeek().getValue(),
                local.getHour() * 60 + local.getMinute(),
                PreferenceCost.of(home, local.getDayOfWeek(), local.toLocalTime()),
                PreferenceCost.of(away, local.getDayOfWeek(), local.toLocalTime()));
    }

    private static Metrics metrics(Evaluation evaluation) {
        var m = evaluation.metrics();
        return new Metrics(m.games(), m.pending(), m.outsideGames(), m.total(), m.worst(), m.mean(), m.deviation());
    }

    private static List<TeamLine> lines(Evaluation before, Evaluation after, Map<UUID, String> names) {
        List<TeamLine> lines = new ArrayList<>();
        after.costByTeam().forEach((team, cost) -> lines.add(new TeamLine(team, names.getOrDefault(team, ""),
                before.costByTeam().getOrDefault(team, 0L), cost,
                before.outsideByTeam().getOrDefault(team, 0), after.outsideByTeam().getOrDefault(team, 0))));
        lines.sort(Comparator.comparingLong(TeamLine::costAfter).reversed().thenComparing(TeamLine::teamName));
        return lines;
    }
}
