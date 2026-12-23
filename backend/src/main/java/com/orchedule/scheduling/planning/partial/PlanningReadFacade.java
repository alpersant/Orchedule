package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.PlanningService;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;

import java.time.LocalDateTime;
import java.util.*;

@Service
public class PlanningReadFacade {
    private final PlanningService core;
    private final PartialPlanningRepository repo;
    private final SeasonContextPort seasons;

    @Autowired
    public PlanningReadFacade(PlanningService core, PartialPlanningRepository repo, SeasonContextPort seasons) {
        this.core = core;
        this.repo = repo;
        this.seasons = seasons;
    }

    /** Without season context the read model simply carries no preference data. */
    public PlanningReadFacade(PlanningService core, PartialPlanningRepository repo) {
        this(core, repo, null);
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ, timeout = 5)
    @PreAuthorize("isAuthenticated()")
    public Map<String, Object> read(UUID season) {
        Map<String, Object> result = new LinkedHashMap<>(core.read(season));
        Map<String, Map<String, Object>> issues = new HashMap<>();
        for (var row : repo.issues(season)) {
            issues.put(row.get("game_id").toString(), row);
        }
        List<Map<String, Object>> games = copyRows(result.get("games"));
        Map<String, Integer> assigned = new HashMap<>(), pending = new HashMap<>();
        var configurations = copyRows(result.get("configuration"));
        java.time.ZoneId zone = configurations.isEmpty() ? java.time.ZoneOffset.UTC :
                java.time.ZoneId.of(configurations.getFirst().get("zone_id").toString());
        for (var game : games) {
            if (game.get("scheduled_at") == null && game.get("proposed_at") != null) {
                game.put("local_start", PartialPlanningRepository.instant(game.get("proposed_at"))
                        .atZone(zone).toLocalDateTime().toString());
            }
            String round = game.get("round_id").toString();
            boolean scheduled = game.get("field_id") != null && game.get("scheduled_at") != null;
            (scheduled ? assigned : pending).merge(round, 1, Integer::sum);
            game.put("planning_issue", scheduled ? null : issues.get(game.get("id").toString()));
        }

        Map<String, Integer> outsideByRound = addPreferenceFit(season, games, result);

        List<Map<String, Object>> rounds = copyRows(result.get("rounds"));
        rounds.sort(Comparator.comparingInt(r -> com.orchedule.shared.jdbc.JdbcValues.requiredInt(r, "round_number")));
        boolean earlierIncomplete = false;
        for (var round : rounds) {
            String id = round.get("id").toString();
            int a = assigned.getOrDefault(id, 0), p = pending.getOrDefault(id, 0);
            round.put("assigned_count", a);
            round.put("pending_count", p);
            round.put("outside_count", outsideByRound.getOrDefault(id, 0));
            round.put("history_provisional", earlierIncomplete || Boolean.TRUE.equals(round.get("history_provisional")));
            round.put("earlier_incomplete", earlierIncomplete);
            round.put("planning_status", p == 0 ? "COMPLETE" : a == 0 ? "EMPTY" : "PARTIAL");
            if (!"CONFIRMED".equals(round.get("status"))) {
                earlierIncomplete = true;
            }
        }
        result.put("games", games);
        result.put("rounds", rounds);
        return result;
    }

    /**
     * Flags every scheduled game with how its slot fits each team's preferences. Preferences are soft, so
     * this is information for the organizer and never blocks a schedule. Returns the count by round.
     */
    private Map<String, Integer> addPreferenceFit(UUID season, List<Map<String, Object>> games,
                                                  Map<String, Object> result) {
        Map<String, Integer> outsideByRound = new HashMap<>();
        if (seasons == null) {
            return outsideByRound;
        }

        Set<UUID> teams = new HashSet<>();
        for (var game : games) {
            UUID home = uuid(game.get("home_team_id"));
            UUID away = uuid(game.get("away_team_id"));
            if (home != null) {
                teams.add(home);
            }
            if (away != null) {
                teams.add(away);
            }
        }
        if (teams.isEmpty()) {
            return outsideByRound;
        }

        var profiles = repo.readPreferences(seasons.getCompetitionIdForSeason(season), teams);
        Map<UUID, int[]> perTeam = new LinkedHashMap<>();
        Map<UUID, String> names = new HashMap<>();

        for (var game : games) {
            game.put("outside_preferences", false);
            boolean scheduled = game.get("field_id") != null && game.get("scheduled_at") != null
                    && game.get("local_start") != null;
            if (!scheduled) {
                continue;
            }

            LocalDateTime start = LocalDateTime.parse(game.get("local_start").toString());
            UUID home = uuid(game.get("home_team_id"));
            UUID away = uuid(game.get("away_team_id"));
            PreferenceFit homeFit = PreferenceFit.of(profiles.get(home), start.getDayOfWeek(), start.toLocalTime());
            PreferenceFit awayFit = PreferenceFit.of(profiles.get(away), start.getDayOfWeek(), start.toLocalTime());

            game.put("home_fit", homeFit.name());
            game.put("away_fit", awayFit.name());
            boolean outside = homeFit == PreferenceFit.OUTSIDE || awayFit == PreferenceFit.OUTSIDE;
            game.put("outside_preferences", outside);

            names.put(home, Objects.toString(game.get("home_name"), ""));
            names.put(away, Objects.toString(game.get("away_name"), ""));
            perTeam.computeIfAbsent(home, k -> new int[2])[0]++;
            perTeam.computeIfAbsent(away, k -> new int[2])[0]++;
            if (homeFit == PreferenceFit.OUTSIDE) {
                perTeam.get(home)[1]++;
            }
            if (awayFit == PreferenceFit.OUTSIDE) {
                perTeam.get(away)[1]++;
            }
            if (outside) {
                outsideByRound.merge(game.get("round_id").toString(), 1, Integer::sum);
            }
        }

        List<Map<String, Object>> summary = new ArrayList<>();
        perTeam.forEach((team, counts) -> {
            Map<String, Object> row = new LinkedHashMap<>();
            row.put("teamId", team);
            row.put("teamName", names.get(team));
            row.put("scheduledGames", counts[0]);
            row.put("outsideGames", counts[1]);
            summary.add(row);
        });
        summary.sort(Comparator.comparing((Map<String, Object> row) -> (Integer) row.get("outsideGames")).reversed()
                .thenComparing(row -> Objects.toString(row.get("teamName"), "")));
        result.put("preferenceSummary", summary);

        return outsideByRound;
    }

    private static UUID uuid(Object value) {
        return value == null ? null : value instanceof UUID id ? id : UUID.fromString(value.toString());
    }

    @SuppressWarnings("unchecked")
    private static List<Map<String, Object>> copyRows(Object value) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Object row : (List<?>) value) {
            rows.add(new LinkedHashMap<>((Map<String, Object>) row));
        }
        return rows;
    }
}
