package com.orchedule.scheduling.planning.partial;

import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.web.server.ResponseStatusException;

import java.sql.Timestamp;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class BlockImpactApiTest {

    private static final UUID REF = UUID.randomUUID();
    private static final OffsetDateTime FROM = OffsetDateTime.of(2027, 3, 10, 0, 0, 0, 0, ZoneOffset.UTC);
    private static final OffsetDateTime TO = FROM.plusDays(1);

    private final NamedParameterJdbcTemplate db = mock(NamedParameterJdbcTemplate.class);
    private final BlockImpactApi api = new BlockImpactApi(db);

    private static Map<String, Object> row(UUID id, String home, String away, Instant at, Integer round, String status) {
        Map<String, Object> row = new HashMap<>();
        row.put("id", id);
        row.put("home_name", home);
        row.put("away_name", away);
        row.put("scheduled_at", Timestamp.from(at));
        row.put("round_number", round);
        row.put("status", status);
        row.put("season_id", UUID.randomUUID());
        row.put("season_name", "Liga 2027");
        row.put("field_name", null);
        row.put("venue_name", "Polideportivo");
        return row;
    }

    @Test
    @SuppressWarnings("unchecked")
    void joinsGeneratedAndLegacyGamesInTimeOrder() {
        UUID generated = UUID.randomUUID();
        UUID legacy = UUID.randomUUID();
        Instant early = Instant.parse("2027-03-10T17:00:00Z");
        Instant late = Instant.parse("2027-03-10T19:00:00Z");

        when(db.queryForList(anyString(), anyMap()))
                .thenReturn(List.of(row(generated, "Norte", "Sur", late, 4, "DRAFT")))
                .thenReturn(List.of(row(legacy, "Este", "Oeste", early, null, "LEGACY")));

        var games = api.affected("TEAM", REF, FROM, TO);

        assertThat(games).extracting(BlockImpactApi.AffectedGame::gameId).containsExactly(legacy, generated);
        assertThat(games.get(0).roundNumber()).isNull();
        assertThat(games.get(0).status()).isEqualTo("LEGACY");
        assertThat(games.get(1).home()).isEqualTo("Norte");
        assertThat(games.get(1).roundNumber()).isEqualTo(4);
        assertThat(games.get(1).at()).isEqualTo(late);
    }

    @Test
    @SuppressWarnings("unchecked")
    void passesTheElementAndThePeriodAsParameters() {
        when(db.queryForList(anyString(), anyMap())).thenReturn(List.of());

        api.affected("venue", REF, FROM, TO);

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        ArgumentCaptor<Map<String, Object>> parameters = ArgumentCaptor.forClass((Class) Map.class);
        verify(db, org.mockito.Mockito.times(2)).queryForList(sql.capture(), parameters.capture());

        assertThat(sql.getAllValues()).allSatisfy(text -> assertThat(text).contains("venue_id=:ref"));
        assertThat(parameters.getValue()).containsEntry("ref", REF);
        assertThat(parameters.getValue()).containsEntry("from", Timestamp.from(FROM.toInstant()));
        assertThat(parameters.getValue()).containsEntry("to", Timestamp.from(TO.toInstant()));
    }

    @Test
    @SuppressWarnings("unchecked")
    void aTeamLooksAtBothSidesOfTheGame() {
        when(db.queryForList(anyString(), anyMap())).thenReturn(List.of());

        api.affected("TEAM", REF, FROM, TO);

        ArgumentCaptor<String> sql = ArgumentCaptor.forClass(String.class);
        verify(db, org.mockito.Mockito.times(2)).queryForList(sql.capture(), anyMap());

        assertThat(sql.getAllValues()).allSatisfy(text -> assertThat(text).contains("home_team_id=:ref OR"));
    }

    @Test
    void rejectsAnUnknownKindOfBlock() {
        assertThatThrownBy(() -> api.affected("FIELD", REF, FROM, TO))
                .isInstanceOfSatisfying(ResponseStatusException.class,
                        e -> assertThat(e.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST));
    }

    @Test
    void rejectsAnEndThatIsNotAfterTheStart() {
        assertThatThrownBy(() -> api.affected("TEAM", REF, TO, FROM))
                .isInstanceOfSatisfying(ResponseStatusException.class,
                        e -> assertThat(e.getReason()).isEqualTo("El fin debe ser posterior al inicio."));
    }
}
