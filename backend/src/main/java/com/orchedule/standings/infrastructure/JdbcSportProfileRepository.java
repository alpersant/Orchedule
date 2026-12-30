package com.orchedule.standings.infrastructure;

import com.orchedule.shared.jdbc.JdbcValues;
import com.orchedule.standings.domain.ResultFormat;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Repository;

import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Repository
public class JdbcSportProfileRepository implements SportProfileRepository {

    private static final String COLUMNS = """
            id, name, preset, score_label, win_points, draw_points, loss_points, forfeit_loss_points, allow_draws,
            tie_breakers, score_from_parts, parts_to_win
            """;

    private final NamedParameterJdbcTemplate db;

    public JdbcSportProfileRepository(NamedParameterJdbcTemplate db) {
        this.db = db;
    }

    @Override
    public List<SportProfile> findAll() {
        return db.queryForList("SELECT " + COLUMNS + " FROM sport_profile ORDER BY preset DESC, lower(name), id",
                Map.of()).stream().map(JdbcSportProfileRepository::map).toList();
    }

    @Override
    public Optional<SportProfile> findById(UUID id) {
        return db.queryForList("SELECT " + COLUMNS + " FROM sport_profile WHERE id=:id", Map.of("id", id))
                .stream().findFirst().map(JdbcSportProfileRepository::map);
    }

    @Override
    public boolean existsByName(String name, UUID exceptId) {
        MapSqlParameterSource parameters = new MapSqlParameterSource("name", name);
        String sql = "SELECT count(*) FROM sport_profile WHERE lower(name)=lower(:name)";
        if (exceptId != null) {
            sql += " AND id<>:except";
            parameters.addValue("except", exceptId);
        }
        Integer count = db.queryForObject(sql, parameters, Integer.class);
        return count != null && count > 0;
    }

    @Override
    public void insert(SportProfile profile) {
        MapSqlParameterSource parameters = values(profile).addValue("now", Timestamp.from(Instant.now()));
        db.update("""
                INSERT INTO sport_profile(id, name, preset, score_label, win_points, draw_points, loss_points,
                                          forfeit_loss_points, allow_draws, tie_breakers, score_from_parts, parts_to_win,
                                          created_at, updated_at)
                VALUES(:id, :name, :preset, :label, :win, :draw, :loss, :forfeit, :draws, :breakers, :fromParts,
                       :partsToWin, :now, :now)
                """, parameters);
    }

    @Override
    public void update(SportProfile profile) {
        MapSqlParameterSource parameters = values(profile).addValue("now", Timestamp.from(Instant.now()));
        db.update("""
                UPDATE sport_profile SET name=:name, score_label=:label, win_points=:win, draw_points=:draw,
                       loss_points=:loss, forfeit_loss_points=:forfeit, allow_draws=:draws, tie_breakers=:breakers, score_from_parts=:fromParts,
                       parts_to_win=:partsToWin, updated_at=:now
                WHERE id=:id AND NOT preset
                """, parameters);
    }

    @Override
    public void delete(UUID id) {
        db.update("DELETE FROM sport_profile WHERE id=:id AND NOT preset", Map.of("id", id));
    }

    @Override
    public boolean inUse(UUID id) {
        return Boolean.TRUE.equals(db.queryForObject(
                "SELECT EXISTS(SELECT 1 FROM competition_sport_profile WHERE profile_id=:id)",
                Map.of("id", id), Boolean.class));
    }

    @Override
    public boolean competitionExists(UUID competitionId) {
        return Boolean.TRUE.equals(db.queryForObject(
                "SELECT EXISTS(SELECT 1 FROM competition WHERE id=:id)", Map.of("id", competitionId), Boolean.class));
    }

    @Override
    public Optional<SportProfile> findForCompetition(UUID competitionId) {
        return db.queryForList("""
                SELECT p.id, p.name, p.preset, p.score_label, p.win_points, p.draw_points, p.loss_points,
                       p.forfeit_loss_points, p.allow_draws, p.tie_breakers, p.score_from_parts, p.parts_to_win
                FROM competition_sport_profile c JOIN sport_profile p ON p.id=c.profile_id
                WHERE c.competition_id=:id
                """, Map.of("id", competitionId)).stream().findFirst().map(JdbcSportProfileRepository::map);
    }

    @Override
    public void assign(UUID competitionId, UUID profileId) {
        db.update("""
                INSERT INTO competition_sport_profile(competition_id, profile_id) VALUES(:competition, :profile)
                ON CONFLICT (competition_id) DO UPDATE SET profile_id=EXCLUDED.profile_id
                """, Map.of("competition", competitionId, "profile", profileId));
    }

    @Override
    public void unassign(UUID competitionId) {
        db.update("DELETE FROM competition_sport_profile WHERE competition_id=:id", Map.of("id", competitionId));
    }

    private static MapSqlParameterSource values(SportProfile profile) {
        ScoringRules rules = profile.rules();
        return new MapSqlParameterSource()
                .addValue("id", profile.id())
                .addValue("name", profile.name())
                .addValue("preset", profile.preset())
                .addValue("label", profile.scoreLabel())
                .addValue("win", rules.winPoints())
                .addValue("draw", rules.drawPoints())
                .addValue("loss", rules.lossPoints())
                .addValue("forfeit", rules.forfeitLossPoints())
                .addValue("draws", rules.allowDraws())
                .addValue("breakers", TieBreakerCsv.format(rules.tieBreakers()))
                .addValue("fromParts", profile.format().scoreFromParts())
                .addValue("partsToWin", profile.format().partsToWin());
    }

    private static SportProfile map(Map<String, Object> row) {
        ScoringRules rules = new ScoringRules(
                JdbcValues.requiredInt(row, "win_points"),
                JdbcValues.requiredInt(row, "draw_points"),
                JdbcValues.requiredInt(row, "loss_points"),
                JdbcValues.requiredInt(row, "forfeit_loss_points"),
                Boolean.TRUE.equals(row.get("allow_draws")),
                TieBreakerCsv.parse((String) row.get("tie_breakers")));
        return new SportProfile((UUID) row.get("id"), (String) row.get("name"),
                Boolean.TRUE.equals(row.get("preset")), (String) row.get("score_label"), rules,
                new ResultFormat(Boolean.TRUE.equals(row.get("score_from_parts")),
                        JdbcValues.requiredInt(row, "parts_to_win")));
    }
}
