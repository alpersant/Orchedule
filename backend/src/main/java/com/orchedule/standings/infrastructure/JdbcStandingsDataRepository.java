package com.orchedule.standings.infrastructure;

import com.orchedule.shared.jdbc.JdbcValues;
import com.orchedule.standings.domain.Forfeit;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.Participant;
import com.orchedule.standings.domain.StandingsDataRepository;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Repository
public class JdbcStandingsDataRepository implements StandingsDataRepository {

    private final NamedParameterJdbcTemplate db;

    public JdbcStandingsDataRepository(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    @Override
    public Optional<UUID> competitionOf(UUID seasonId) {
        return db.queryForList("SELECT competition_id FROM season WHERE id = :season", Map.of("season", seasonId))
                .stream().findFirst().map(row -> (UUID) row.get("competition_id"));
    }

    @Override
    public List<Participant> participants(UUID seasonId) {
        return db.queryForList("""
                SELECT t.id, t.name
                FROM fixture_participant p JOIN team t ON t.id = p.team_id
                WHERE p.season_id = :season
                ORDER BY t.name, t.id
                """, Map.of("season", seasonId)).stream()
                .map(row -> new Participant((UUID) row.get("id"), (String) row.get("name")))
                .toList();
    }

    @Override
    public List<GameResult> results(UUID seasonId) {
        Map<UUID, List<PartScore>> parts = new HashMap<>();
        db.queryForList("""
                SELECT p.game_id, p.home_score, p.away_score
                FROM game_result_part p
                JOIN fixture_game g ON g.id = p.game_id
                JOIN fixture_round r ON r.id = g.round_id
                WHERE r.season_id = :season AND r.status <> 'CANCELLED'
                ORDER BY p.game_id, p.part_number
                """, Map.of("season", seasonId)).forEach(row -> parts
                .computeIfAbsent((UUID) row.get("game_id"), id -> new ArrayList<>())
                .add(new PartScore(JdbcValues.requiredInt(row, "home_score"),
                        JdbcValues.requiredInt(row, "away_score"))));

        return db.queryForList("""
                SELECT g.id AS game_id, g.home_team_id, g.away_team_id, res.home_score, res.away_score, res.forfeit
                FROM game_result res
                JOIN fixture_game g ON g.id = res.game_id
                JOIN fixture_round r ON r.id = g.round_id
                WHERE r.season_id = :season AND r.status <> 'CANCELLED'
                ORDER BY r.round_number, g.id
                """, Map.of("season", seasonId)).stream()
                .map(row -> new GameResult((UUID) row.get("home_team_id"), (UUID) row.get("away_team_id"),
                        JdbcValues.requiredInt(row, "home_score"), JdbcValues.requiredInt(row, "away_score"),
                        Forfeit.valueOf((String) row.get("forfeit")),
                        parts.getOrDefault((UUID) row.get("game_id"), List.of())))
                .toList();
    }

    @Override
    public GameCounts counts(UUID seasonId) {
        Map<String, Object> row = db.queryForMap("""
                SELECT count(*) AS total, count(res.game_id) AS with_result
                FROM fixture_game g
                JOIN fixture_round r ON r.id = g.round_id
                LEFT JOIN game_result res ON res.game_id = g.id
                WHERE r.season_id = :season AND r.status <> 'CANCELLED'
                """, Map.of("season", seasonId));
        return new GameCounts(((Number) row.get("total")).intValue(), ((Number) row.get("with_result")).intValue());
    }
}
