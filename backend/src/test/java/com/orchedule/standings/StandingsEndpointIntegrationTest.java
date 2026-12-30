package com.orchedule.standings;

import com.jayway.jsonpath.JsonPath;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.GameResultRepository;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.sql.Date;
import java.sql.Timestamp;
import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.UUID;

import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * The standings and results endpoints through the real filter chain, the real controllers and a real PostgreSQL
 * with every migration applied. It checks the response, not only that the code runs.
 */
@AutoConfigureMockMvc
class StandingsEndpointIntegrationTest extends AbstractSpringIntegrationTest {

    private static final UUID FOOTBALL = UUID.fromString("00000000-0000-4000-8000-000000000001");
    private static final UUID RACKET = UUID.fromString("00000000-0000-4000-8000-000000000003");

    @Autowired
    private MockMvc http;
    @Autowired
    private JdbcTemplate db;
    @Autowired
    private SportProfileRepository profiles;
    @Autowired
    private GameResultRepository results;

    private record Calendar(UUID competition, UUID season, UUID a, UUID b, UUID c, String nameA, String nameB,
                            String nameC, UUID gameAB, UUID gameBC, UUID gameAC) {
    }

    private Calendar calendar(UUID profile, boolean played) {
        UUID competition = UUID.randomUUID();
        UUID season = UUID.randomUUID();
        String suffix = competition.toString().substring(0, 8);
        db.update("""
                INSERT INTO competition(id, name, description, status, default_field_count, preference_policy,
                                        created_at, updated_at)
                VALUES (?, ?, 'test', 'ACTIVE', 1, 'FLEXIBLE', now(), now())
                """, competition, "Liga " + suffix);
        db.update("""
                INSERT INTO season(id, name, start_date, end_date, status, active, created_at, updated_at,
                                   competition_id)
                VALUES (?, ?, ?, ?, 'ACTIVE', true, now(), now(), ?)
                """, season, "Temporada " + suffix, Date.valueOf(LocalDate.now().minusMonths(1)),
                Date.valueOf(LocalDate.now().plusMonths(6)), competition);
        db.update("INSERT INTO fixture_plan(season_id, mode, zone_id, duration_minutes) VALUES (?, 'SINGLE', "
                + "'Europe/Madrid', 90)", season);

        UUID a = team("A " + suffix);
        UUID b = team("B " + suffix);
        UUID c = team("C " + suffix);
        for (UUID team : List.of(a, b, c)) {
            db.update("INSERT INTO fixture_participant(season_id, team_id) VALUES (?, ?)", season, team);
        }

        UUID venue = UUID.randomUUID();
        UUID field = UUID.randomUUID();
        db.update("""
                INSERT INTO venue(id, name, city, status, active, created_at, updated_at)
                VALUES (?, ?, 'Madrid', 'ACTIVE', true, now(), now())
                """, venue, "Instalación " + suffix);
        db.update("""
                INSERT INTO field(id, venue_id, name, status, open_days, open_hours, created_at, updated_at)
                VALUES (?, ?, 'Campo 1', 'ACTIVE', 'MONDAY', '18:00', now(), now())
                """, field, venue);

        UUID gameAB = game(season, 1, a, b, field, played);
        UUID gameBC = game(season, 2, b, c, field, played);
        UUID gameAC = game(season, 3, a, c, field, played);
        profiles.assign(competition, profile);
        return new Calendar(competition, season, a, b, c, "A " + suffix, "B " + suffix, "C " + suffix, gameAB,
                gameBC, gameAC);
    }

    private UUID team(String name) {
        UUID id = UUID.randomUUID();
        db.update("INSERT INTO team(id, name, active, created_at, updated_at) VALUES (?, ?, true, now(), now())",
                id, name);
        return id;
    }

    private UUID game(UUID season, int number, UUID home, UUID away, UUID field, boolean played) {
        UUID round = UUID.randomUUID();
        UUID game = UUID.randomUUID();
        db.update("INSERT INTO fixture_round(id, season_id, round_number, week_number, status) "
                + "VALUES (?, ?, ?, ?, 'CONFIRMED')", round, season, number, number);
        Instant start = played ? Instant.now().minus(2, ChronoUnit.DAYS) : Instant.now().plus(2, ChronoUnit.DAYS);
        db.update("""
                INSERT INTO fixture_game(id, round_id, home_team_id, away_team_id, field_id, scheduled_at,
                                         confirmation_status)
                VALUES (?, ?, ?, ?, ?, ?, 'CONFIRMED')
                """, game, round, home, away, field, Timestamp.from(start));
        return game;
    }

    private String token(String role) throws Exception {
        String email = "user-" + UUID.randomUUID() + "@example.test";
        String body = http.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + email + "\",\"password\":\"Str0ng-passw0rd\","
                                + "\"fullName\":\"Test User\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        if (!"USER".equals(role)) {
            db.update("UPDATE app_user SET role = ? WHERE email = ?", role, email);
        }
        for (String path : List.of("$.accessToken", "$.token", "$.tokens.accessToken")) {
            try {
                return JsonPath.read(body, path);
            } catch (RuntimeException ignored) {
                // try the next shape of the login response
            }
        }
        throw new AssertionError("La respuesta de registro no incluye el token: " + body);
    }

    private ResultActions standings(UUID season, String token) throws Exception {
        return http.perform(get("/api/v1/seasons/{id}/standings", season).header("Authorization", "Bearer " + token));
    }

    @Test
    void anAnonymousRequestToTheStandingsIsRejected() throws Exception {
        http.perform(get("/api/v1/seasons/{id}/standings", UUID.randomUUID())).andExpect(status().isUnauthorized());
    }

    @Test
    void anUnknownSeasonIsNotFoundWithAReadableMessage() throws Exception {
        standings(UUID.randomUUID(), token("USER")).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.message").value("La temporada no existe."));
    }

    @Test
    void aCompetitionWithoutSportProfileIsAConflict() throws Exception {
        Calendar calendar = calendar(FOOTBALL, true);
        profiles.unassign(calendar.competition());

        standings(calendar.season(), token("USER")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.message", containsString("perfil")));
    }

    @Test
    void theFootballTableFollowsThePointsAndTheTieBreakers() throws Exception {
        Calendar c = calendar(FOOTBALL, true);
        results.insert(c.gameAB(), new GameResult(c.a(), c.b(), 2, 0), "test");
        results.insert(c.gameBC(), new GameResult(c.b(), c.c(), 1, 1), "test");

        standings(c.season(), token("USER")).andExpect(status().isOk())
                .andExpect(jsonPath("$.gamesTotal").value(3))
                .andExpect(jsonPath("$.gamesWithResult").value(2))
                .andExpect(jsonPath("$.drawsAllowed").value(true))
                .andExpect(jsonPath("$.rows.length()").value(3))
                .andExpect(jsonPath("$.rows[0].teamName").value(c.nameA()))
                .andExpect(jsonPath("$.rows[0].points").value(3))
                .andExpect(jsonPath("$.rows[0].scoreDifference").value(2))
                .andExpect(jsonPath("$.rows[1].teamName").value(c.nameC()))
                .andExpect(jsonPath("$.rows[1].points").value(1))
                .andExpect(jsonPath("$.rows[1].scoreDifference").value(0))
                .andExpect(jsonPath("$.rows[2].teamName").value(c.nameB()))
                .andExpect(jsonPath("$.rows[2].points").value(1))
                .andExpect(jsonPath("$.rows[2].scoreDifference").value(-2))
                .andExpect(jsonPath("$.rows[0].rank").value(1))
                .andExpect(jsonPath("$.rows[2].rank").value(3));
    }

    @Test
    void theRacketTableUsesTheGamesOfEverySetToBreakATie() throws Exception {
        Calendar c = calendar(RACKET, true);
        results.insert(c.gameAC(), new GameResult(c.a(), c.c(), 2, 0, null,
                List.of(new PartScore(6, 0), new PartScore(6, 0))), "test");
        results.insert(c.gameBC(), new GameResult(c.b(), c.c(), 2, 0, null,
                List.of(new PartScore(6, 4), new PartScore(6, 4))), "test");

        standings(c.season(), token("USER")).andExpect(status().isOk())
                .andExpect(jsonPath("$.drawsAllowed").value(false))
                .andExpect(jsonPath("$.rows[0].teamName").value(c.nameA()))
                .andExpect(jsonPath("$.rows[1].teamName").value(c.nameB()))
                .andExpect(jsonPath("$.rows[2].teamName").value(c.nameC()))
                .andExpect(jsonPath("$.rows[0].points").value(3))
                .andExpect(jsonPath("$.rows[0].tied").value(false));
    }

    @Test
    void aUserWithoutTheOrganizerRoleCannotRegisterAResult() throws Exception {
        Calendar c = calendar(FOOTBALL, true);

        http.perform(post("/api/v1/games/{id}/result", c.gameAB()).contentType(MediaType.APPLICATION_JSON)
                        .header("Authorization", "Bearer " + token("USER"))
                        .content("{\"homeScore\":1,\"awayScore\":0}"))
                .andExpect(status().isForbidden());
    }

    @Test
    void anOrganizerRegistersCorrectsAndRemovesAResultAndTheTableFollows() throws Exception {
        Calendar c = calendar(FOOTBALL, true);
        String organizer = token("ORGANIZER");
        String bearer = "Bearer " + organizer;
        String json = MediaType.APPLICATION_JSON_VALUE;

        http.perform(post("/api/v1/games/{id}/result", c.gameAB()).contentType(json).header("Authorization", bearer)
                        .content("{\"homeScore\":2,\"awayScore\":0}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.homeScore").value(2))
                .andExpect(jsonPath("$.version").value(0));
        http.perform(post("/api/v1/games/{id}/result", c.gameAB()).contentType(json).header("Authorization", bearer)
                        .content("{\"homeScore\":3,\"awayScore\":0}"))
                .andExpect(status().isConflict());
        standings(c.season(), organizer).andExpect(jsonPath("$.rows[0].teamName").value(c.nameA()))
                .andExpect(jsonPath("$.gamesWithResult").value(1));

        http.perform(put("/api/v1/games/{id}/result", c.gameAB()).contentType(json).header("Authorization", bearer)
                        .content("{\"homeScore\":1,\"awayScore\":1,\"version\":7}"))
                .andExpect(status().isConflict());
        http.perform(put("/api/v1/games/{id}/result", c.gameAB()).contentType(json).header("Authorization", bearer)
                        .content("{\"homeScore\":1,\"awayScore\":1,\"version\":0}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(1));
        standings(c.season(), organizer).andExpect(jsonPath("$.rows[0].points").value(1));

        http.perform(delete("/api/v1/games/{id}/result", c.gameAB()).param("version", "0")
                        .header("Authorization", bearer))
                .andExpect(status().isConflict());
        http.perform(delete("/api/v1/games/{id}/result", c.gameAB()).param("version", "1")
                        .header("Authorization", bearer))
                .andExpect(status().isNoContent());
        http.perform(get("/api/v1/games/{id}/result", c.gameAB()).header("Authorization", bearer))
                .andExpect(status().isNoContent());
        standings(c.season(), organizer).andExpect(jsonPath("$.gamesWithResult").value(0));
    }

    @Test
    void aGameThatHasNotBeenPlayedYetDoesNotAcceptAResult() throws Exception {
        Calendar c = calendar(FOOTBALL, false);

        http.perform(post("/api/v1/games/{id}/result", c.gameAB()).contentType(MediaType.APPLICATION_JSON)
                        .header("Authorization", "Bearer " + token("ORGANIZER"))
                        .content("{\"homeScore\":1,\"awayScore\":0}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.message", containsString("todavía no se ha jugado")));
    }
}
