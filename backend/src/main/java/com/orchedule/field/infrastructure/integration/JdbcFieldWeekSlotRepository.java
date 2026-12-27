package com.orchedule.field.infrastructure.integration;

import com.orchedule.field.domain.FieldWeekSlot;
import com.orchedule.field.domain.FieldWeekSlotRepository;
import org.springframework.jdbc.core.namedparam.MapSqlParameterSource;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.jdbc.core.namedparam.SqlParameterSource;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.Collection;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** JDBC implementation: the table is a sparse list of cells, so plain statements are simpler than entities. */
@Repository
public class JdbcFieldWeekSlotRepository implements FieldWeekSlotRepository {

    private final NamedParameterJdbcTemplate jdbc;

    public JdbcFieldWeekSlotRepository(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    @Transactional(readOnly = true)
    public List<FieldWeekSlot> findBySeasonAndWeek(UUID seasonId, int weekNumber) {
        return jdbc.query("""
                select season_id, week_number, field_id, day_of_week, slot_hour, is_open
                from field_week_slot
                where season_id = :season and week_number = :week
                order by field_id, day_of_week, slot_hour
                """,
                Map.of("season", seasonId, "week", weekNumber),
                (rs, rowNumber) -> new FieldWeekSlot(
                        rs.getObject("season_id", UUID.class),
                        rs.getInt("week_number"),
                        rs.getObject("field_id", UUID.class),
                        DayOfWeek.valueOf(rs.getString("day_of_week")),
                        rs.getObject("slot_hour", LocalTime.class),
                        rs.getBoolean("is_open")));
    }

    @Override
    @Transactional
    public void replaceForField(UUID seasonId, int weekNumber, UUID fieldId, Collection<FieldWeekSlot> slots) {
        jdbc.update("""
                delete from field_week_slot
                where season_id = :season and week_number = :week and field_id = :field
                """,
                Map.of("season", seasonId, "week", weekNumber, "field", fieldId));

        if (slots.isEmpty()) {
            return;
        }

        SqlParameterSource[] batch = slots.stream()
                .map(slot -> new MapSqlParameterSource()
                        .addValue("season", seasonId)
                        .addValue("week", weekNumber)
                        .addValue("field", fieldId)
                        .addValue("day", slot.day().name())
                        .addValue("hour", slot.hour())
                        .addValue("open", slot.open()))
                .toArray(SqlParameterSource[]::new);

        jdbc.batchUpdate("""
                insert into field_week_slot (season_id, week_number, field_id, day_of_week, slot_hour, is_open)
                values (:season, :week, :field, :day, :hour, :open)
                on conflict (season_id, week_number, field_id, day_of_week, slot_hour)
                do update set is_open = excluded.is_open, updated_at = now()
                """,
                batch);
    }

    @Override
    @Transactional
    public void deleteForWeek(UUID seasonId, int weekNumber) {
        jdbc.update("delete from field_week_slot where season_id = :season and week_number = :week",
                Map.of("season", seasonId, "week", weekNumber));
    }
}
