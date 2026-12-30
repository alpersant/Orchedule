package com.orchedule.standings.infrastructure;

import com.orchedule.shared.jdbc.JdbcValues;
import com.orchedule.standings.domain.Forfeit;
import com.orchedule.standings.domain.GameContext;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.GameResultRepository;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.StoredResult;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.core.namedparam.SqlParameterSource;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Repository
public class JdbcGameResultRepository implements GameResultRepository {

    private final NamedParameterJdbcTemplate db;

    public JdbcGameResultRepository(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    @Override
    public Optional<GameContext> findGame(UUID gameId) {
        return db.queryForList("""
                SELECT g.id, r.season_id, s.competition_id, g.home_team_id, g.away_team_id,
                       (g.confirmation_status = 'CONFIRMED') AS confirmed, g.scheduled_at
                FROM fixture_game g
                JOIN fixture_round r ON r.id = g.round_id
                JOIN season s ON s.id = r.season_id
                WHERE g.id = :id
                """, Map.of("id", gameId)).stream().findFirst().map(row -> new GameContext(
                (UUID) row.get("id"), (UUID) row.get("season_id"), (UUID) row.get("competition_id"),
                (UUID) row.get("home_team_id"), (UUID) row.get("away_team_id"),
                Boolean.TRUE.equals(row.get("confirmed")), toInstant(row.get("scheduled_at"))));
    }

    @Override
    public Optional<StoredResult> find(UUID gameId) {
        Optional<Map<String, Object>> header = db.queryForList("""
                SELECT r.home_score, r.away_score, r.forfeit, r.version, r.updated_by, r.updated_at,
                       g.home_team_id, g.away_team_id
                FROM game_result r JOIN fixture_game g ON g.id = r.game_id
                WHERE r.game_id = :id
                """, Map.of("id", gameId)).stream().findFirst();
        if (header.isEmpty()) {
            return Optional.empty();
        }
        Map<String, Object> row = header.get();

        List<PartScore> parts = db.queryForList("""
                SELECT home_score, away_score FROM game_result_part WHERE game_id = :id ORDER BY part_number
                """, Map.of("id", gameId)).stream()
                .map(part -> new PartScore(JdbcValues.requiredInt(part, "home_score"),
                        JdbcValues.requiredInt(part, "away_score")))
                .toList();

        GameResult result = new GameResult((UUID) row.get("home_team_id"), (UUID) row.get("away_team_id"),
                JdbcValues.requiredInt(row, "home_score"), JdbcValues.requiredInt(row, "away_score"),
                Forfeit.valueOf((String) row.get("forfeit")), parts);
        return Optional.of(new StoredResult(result, ((Number) row.get("version")).longValue(),
                (String) row.get("updated_by"), toInstant(row.get("updated_at"))));
    }

    @Override
    public void insert(UUID gameId, GameResult result, String actor) {
        db.update("""
                INSERT INTO game_result(game_id, home_score, away_score, forfeit, recorded_by, recorded_at,
                                        updated_by, updated_at, version)
                VALUES(:id, :home, :away, :forfeit, :actor, now(), :actor, now(), 0)
                """, header(gameId, result, actor));
        insertParts(gameId, result);
    }

    @Override
    public boolean update(UUID gameId, GameResult result, long expectedVersion, String actor) {
        int updated = db.update("""
                UPDATE game_result SET home_score = :home, away_score = :away, forfeit = :forfeit,
                       updated_by = :actor, updated_at = now(), version = version + 1
                WHERE game_id = :id AND version = :version
                """, header(gameId, result, actor).addValue("version", expectedVersion));
        if (updated != 1) {
            return false;
        }
        db.update("DELETE FROM game_result_part WHERE game_id = :id", Map.of("id", gameId));
        insertParts(gameId, result);
        return true;
    }

    @Override
    public boolean delete(UUID gameId, long expectedVersion) {
        return db.update("DELETE FROM game_result WHERE game_id = :id AND version = :version",
                Map.of("id", gameId, "version", expectedVersion)) == 1;
    }

    private void insertParts(UUID gameId, GameResult result) {
        List<SqlParameterSource> rows = new ArrayList<>();
        int number = 1;
        for (PartScore part : result.parts()) {
            rows.add(new MapSqlParameterSource()
                    .addValue("id", gameId)
                    .addValue("number", number++)
                    .addValue("home", part.home())
                    .addValue("away", part.away()));
        }
        if (!rows.isEmpty()) {
            db.batchUpdate("""
                    INSERT INTO game_result_part(game_id, part_number, home_score, away_score)
                    VALUES(:id, :number, :home, :away)
                    """, rows.toArray(SqlParameterSource[]::new));
        }
    }

    private static MapSqlParameterSource header(UUID gameId, GameResult result, String actor) {
        return new MapSqlParameterSource()
                .addValue("id", gameId)
                .addValue("home", result.homeScore())
                .addValue("away", result.awayScore())
                .addValue("forfeit", result.forfeit().name())
                .addValue("actor", actor);
    }

    private static Instant toInstant(Object value) {
        return switch (value) {
            case null -> null;
            case Timestamp timestamp -> timestamp.toInstant();
            case OffsetDateTime offset -> offset.toInstant();
            case Instant instant -> instant;
            default -> throw new IllegalStateException("Formato de fecha SQL no compatible");
        };
    }
}
