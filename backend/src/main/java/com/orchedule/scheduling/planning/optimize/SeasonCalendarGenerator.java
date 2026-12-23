package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.optimize.CpSatSeasonSolver.Solution;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Candidate;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.GameSpec;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Previous;
import com.orchedule.scheduling.planning.optimize.SeasonProblem.Problem;
import com.orchedule.scheduling.planning.partial.PartialPlanningEngine;
import com.orchedule.scheduling.planning.partial.PartialPlanningRepository;
import com.orchedule.scheduling.planning.partial.PartialRoundService;
import com.orchedule.scheduling.planning.partial.PartialSlotResolver;
import com.orchedule.scheduling.planning.partial.PlanningData.Counts;
import com.orchedule.scheduling.planning.partial.PlanningData.Game;
import com.orchedule.scheduling.planning.partial.PlanningData.History;
import com.orchedule.scheduling.planning.partial.PlanningData.Issue;
import com.orchedule.scheduling.planning.partial.PlanningData.Options;
import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import com.orchedule.scheduling.planning.partial.PlanningData.Round;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

/**
 * Generates calendars with the season optimizer.
 * <p>
 * The work is split in three steps so a long generation does not hold locks while the solver runs:
 * {@code prepare} reads the data (short transaction), {@code solve} computes the schedule (no transaction)
 * and {@code apply} writes it (short transaction). {@code apply} refuses to write if any round of the season
 * changed since {@code prepare}, so a calendar computed on old data is never saved.
 * <p>
 * Rounds that already exist, games confirmed or assigned by hand, and deferred games are never moved: they are
 * history and fixed context. When OR-Tools is not available the round planner is used instead.
 */
@Service
public class SeasonCalendarGenerator {

    private static final Logger LOG = LoggerFactory.getLogger(SeasonCalendarGenerator.class);
    private static final String DRAFT = "DRAFT";
    private static final String CONFIRMED = "CONFIRMED";
    private static final String UNSCHEDULED = "UNSCHEDULED";

    public record Outcome(String scope, int rounds, int placed, int pending, int outsidePreferences,
                          boolean optimal, boolean legacyEngine, double solveSeconds) { }

    public record RoundData(Round round, List<Game> variable, Options options) { }

    public record FixedGame(int round, Game game) { }

    public record Prepared(UUID season, String scope, String auditAction, List<RoundData> data, Problem problem,
                           Map<UUID, Candidate> hint, Map<Integer, Long> versions) { }

    private final NamedParameterJdbcTemplate db;
    private final PartialPlanningRepository repo;
    private final PartialSlotResolver resolver;
    private final SeasonContextPort seasons;
    private final PartialRoundService legacy;
    private final long timeLimitMillis;
    private final int workers;

    public SeasonCalendarGenerator(NamedParameterJdbcTemplate db,
                                   PartialPlanningRepository repo,
                                   PartialSlotResolver resolver,
                                   SeasonContextPort seasons,
                                   @Qualifier("partialRoundService") PartialRoundService legacy,
                                   @Value("${orchedule.planning.optimizer.time-limit-ms:15000}") long timeLimitMillis,
                                   @Value("${orchedule.planning.optimizer.workers:1}") int workers) {
        if (timeLimitMillis < 1000 || timeLimitMillis > 120000 || workers < 1 || workers > 16) {
            throw new IllegalArgumentException("Límites del optimizador de temporada inválidos");
        }
        this.db = db;
        this.repo = repo;
        this.resolver = resolver;
        this.seasons = seasons;
        this.legacy = legacy;
        this.timeLimitMillis = timeLimitMillis;
        this.workers = workers;
    }

    private static ResponseStatusException conflict(String text) {
        return new ResponseStatusException(HttpStatus.CONFLICT, text);
    }

    /**
     * Generates one round and leaves every other round untouched. It runs inside the caller's transaction.
     *
     * @return {@code false} when this operation is not handled here and the round planner must do it
     */
    @Transactional(timeout = 150)
    public boolean generateRound(UUID season, int number, String action, long version) {
        if (!CpSatSeasonSolver.available()) {
            return false;
        }
        repo.lock(season);
        seasons.assertSeasonIsSchedulable(season);
        Round round = repo.round(season, number);
        if (round.version() != version) {
            throw conflict("La jornada ha cambiado. Actualiza antes de continuar.");
        }
        boolean schedule = "schedule".equals(action) && UNSCHEDULED.equals(round.status());
        boolean regenerate = "regenerate".equals(action) && DRAFT.equals(round.status());
        if ((!schedule && !regenerate) || repo.activeLegacy(round)) {
            return false;
        }
        Optional<Prepared> prepared = prepare(season, List.of(round), schedule ? "SCHEDULE" : "REGENERATE", "ROUND");
        if (prepared.isEmpty()) {
            return false;
        }
        Optional<Solution> solution = solve(prepared.get());
        if (solution.isEmpty()) {
            return false;
        }
        apply(prepared.get(), solution.get());
        return true;
    }

    /** Reads everything needed to generate the rounds of a season that are not generated yet. */
    public Optional<Prepared> prepareSeason(UUID season, boolean replaceDrafts) {
        seasons.assertSeasonIsSchedulable(season);
        List<Round> targets = new ArrayList<>();
        for (int number : roundNumbers(season)) {
            Round round = repo.round(season, number);
            boolean wanted = UNSCHEDULED.equals(round.status()) || (replaceDrafts && DRAFT.equals(round.status()));
            if (!wanted) {
                continue;
            }
            if (repo.activeLegacy(round)) {
                throw conflict("Hay reservas individuales anteriores activas en la semana de la jornada "
                        + number + ". Revísalas y cancélalas explícitamente antes de generar.");
            }
            targets.add(round);
        }
        if (targets.isEmpty()) {
            throw conflict("No hay jornadas sin generar en esta temporada.");
        }
        return prepare(season, targets, "GENERATE_SEASON", "SEASON");
    }

    /** Computes the schedule. It needs no transaction and holds no database lock. */
    public Optional<Solution> solve(Prepared prepared) {
        long started = System.nanoTime();
        try {
            return WarmStartSolver.solve(prepared.problem(), prepared.hint(), timeLimitMillis, workers)
                    .map(found -> new Solution(found.assigned(), found.pending(), found.optimal(),
                            (System.nanoTime() - started) / 1_000_000_000.0));
        } catch (IllegalArgumentException ex) {
            LOG.warn("The season optimizer rejected the problem, the round planner is used instead: {}", ex.getMessage());
            return Optional.empty();
        }
    }

    /** Writes the schedule. Call inside a transaction. */
    public Outcome apply(Prepared prepared, Solution solution) {
        repo.lock(prepared.season());
        seasons.assertSeasonIsSchedulable(prepared.season());
        if (!versions(prepared.season()).equals(prepared.versions())) {
            throw conflict("El calendario ha cambiado mientras se generaba. Vuelve a lanzar la generación.");
        }
        int placed = 0;
        int pending = 0;
        int outside = 0;
        for (RoundData item : prepared.data()) {
            Map<UUID, PartialPlanningEngine.Slot> assigned = new LinkedHashMap<>();
            Map<UUID, Issue> issues = new LinkedHashMap<>();
            for (Game game : item.variable()) {
                Candidate chosen = solution.assigned().get(game.id());
                if (chosen == null) {
                    pending++;
                    issues.put(game.id(), issueFor(item.options(), game.id()));
                    continue;
                }
                placed++;
                if (chosen.costHome() >= PreferenceCost.OUTSIDE || chosen.costAway() >= PreferenceCost.OUTSIDE) {
                    outside++;
                }
                assigned.put(game.id(), new PartialPlanningEngine.Slot(chosen.field(), chosen.at(), 0));
            }
            repo.saveDraft(item.round(), item.variable(), assigned, issues,
                    repo.earlierIncomplete(item.round()), !solution.optimal());
            repo.audit(item.round(), prepared.auditAction());
        }
        return new Outcome(prepared.scope(), prepared.data().size(), placed, pending, outside,
                solution.optimal(), false, solution.seconds());
    }

    /** Fallback used when OR-Tools is not available: rounds are planned one by one. No outer transaction. */
    public Outcome generateSeasonWithRoundPlanner(UUID season, boolean replaceDrafts) {
        var rows = db.queryForList(
                "SELECT round_number, status, version FROM fixture_round WHERE season_id = :s ORDER BY round_number",
                Map.of("s", season));
        int count = 0;
        for (var row : rows) {
            String status = String.valueOf(row.get("status"));
            boolean wanted = UNSCHEDULED.equals(status) || (replaceDrafts && DRAFT.equals(status));
            if (!wanted) {
                continue;
            }
            legacy.execute(season, ((Number) row.get("round_number")).intValue(),
                    UNSCHEDULED.equals(status) ? "schedule" : "regenerate",
                    ((Number) row.get("version")).longValue());
            count++;
        }
        return new Outcome("SEASON", count, 0, 0, 0, false, true, 0);
    }

    private List<Integer> roundNumbers(UUID season) {
        return db.queryForList(
                "SELECT round_number FROM fixture_round WHERE season_id = :s ORDER BY round_number",
                Map.of("s", season), Integer.class);
    }

    private Map<Integer, Long> versions(UUID season) {
        Map<Integer, Long> result = new HashMap<>();
        db.queryForList("SELECT round_number, version FROM fixture_round WHERE season_id = :s", Map.of("s", season))
                .forEach(row -> result.put(((Number) row.get("round_number")).intValue(),
                        ((Number) row.get("version")).longValue()));
        return result;
    }

    private Optional<Prepared> prepare(UUID season, List<Round> targets, String auditAction, String scope) {
        if (!CpSatSeasonSolver.available()) {
            return Optional.empty();
        }
        UUID competition = seasons.getCompetitionIdForSeason(season);
        Round first = targets.getFirst();
        int lastNumber = targets.getLast().number();
        ZoneId zone = first.zone();
        Set<Integer> targetNumbers = new HashSet<>();
        targets.forEach(round -> targetNumbers.add(round.number()));

        List<RoundData> data = new ArrayList<>();
        List<FixedGame> fixed = new ArrayList<>();
        for (Round round : targets) {
            List<Game> variable = new ArrayList<>();
            for (Game game : repo.games(round)) {
                if (repo.isDeferred(game.id())) {
                    continue;
                }
                if (repo.isManual(game.id()) || repo.isIndividuallyConfirmed(game.id())) {
                    if (game.at() == null || game.field() == null) {
                        throw conflict("Hay un partido confirmado o manual sin fecha o campo: revísalo antes de generar.");
                    }
                    fixed.add(new FixedGame(round.number(), game));
                } else {
                    variable.add(game);
                }
            }
            if (!variable.isEmpty()) {
                data.add(new RoundData(round, variable, resolver.resolve(round, variable)));
            }
        }
        if (data.isEmpty()) {
            return Optional.empty();
        }

        Set<Integer> existing = new HashSet<>(roundNumbers(season));
        for (int number = first.number(); number <= lastNumber + 1; number++) {
            if (targetNumbers.contains(number) || !existing.contains(number)) {
                continue;
            }
            Round other = repo.round(season, number);
            if (!DRAFT.equals(other.status()) && !CONFIRMED.equals(other.status())) {
                continue;
            }
            for (Game game : repo.games(other)) {
                if (game.at() != null && game.field() != null) {
                    fixed.add(new FixedGame(number, game));
                }
            }
        }

        Set<UUID> teamIds = new HashSet<>();
        data.forEach(item -> item.variable().forEach(game -> {
            teamIds.add(game.home());
            teamIds.add(game.away());
        }));
        fixed.forEach(item -> {
            teamIds.add(item.game().home());
            teamIds.add(item.game().away());
        });
        Map<UUID, Preferences> preferences = repo.preferences(competition, teamIds);

        List<GameSpec> specs = new ArrayList<>();
        Map<UUID, Candidate> hint = new LinkedHashMap<>();
        for (RoundData item : data) {
            for (Game game : item.variable()) {
                Preferences home = preferences.get(game.home());
                Preferences away = preferences.get(game.away());
                List<Candidate> candidates = item.options().relaxed().getOrDefault(game.id(), List.of()).stream()
                        .map(slot -> candidate(slot.field(), slot.at(), zone, home, away))
                        .toList();
                specs.add(new GameSpec(game.id(), item.round().number(), game.home(), game.away(),
                        game.homeName(), game.awayName(), candidates, null));
                if (game.field() != null && game.at() != null) {
                    hint.put(game.id(), candidate(game.field(), game.at(), zone, home, away));
                }
            }
        }
        for (FixedGame item : fixed) {
            Game game = item.game();
            Preferences home = preferences.get(game.home());
            Preferences away = preferences.get(game.away());
            specs.add(new GameSpec(game.id(), item.round(), game.home(), game.away(), game.homeName(), game.awayName(),
                    List.of(), candidate(game.field(), game.at(), zone, home, away)));
        }

        Map<UUID, Previous> latest = new LinkedHashMap<>();
        for (History history : repo.history(first)) {
            ZonedDateTime local = history.at().atZone(zone);
            latest.putIfAbsent(history.team(), new Previous(history.team(), local.getDayOfWeek().getValue(),
                    local.getHour() * 60 + local.getMinute()));
        }

        Problem problem = new Problem(specs, new ArrayList<>(latest.values()), first.duration());
        return Optional.of(new Prepared(season, scope, auditAction, data, problem, hint, versions(season)));
    }

    private static Issue issueFor(Options options, UUID game) {
        Issue issue = options.issues().get(game);
        if (issue != null) {
            return issue;
        }
        Counts counts = options.counts().get(game);
        return new Issue("JOINT_CAPACITY_CONFLICT",
                "No se asignó una franja en la planificación conjunta: compite por recursos con otros partidos. "
                        + "Puede ser necesario ampliar la disponibilidad de campos.",
                counts != null ? counts : new Counts(0, 0, 0, 0, 0));
    }

    private static Candidate candidate(UUID field, java.time.Instant at, ZoneId zone, Preferences home, Preferences away) {
        ZonedDateTime local = at.atZone(zone);
        DayOfWeek day = local.getDayOfWeek();
        LocalTime time = local.toLocalTime();
        return new Candidate(field, at, day.getValue(), local.getHour() * 60 + local.getMinute(),
                PreferenceCost.of(home, day, time), PreferenceCost.of(away, day, time));
    }
}
