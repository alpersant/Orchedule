package com.orchedule;

import com.jayway.jsonpath.JsonPath;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import com.orchedule.testsupport.PlanningFixtures;
import com.orchedule.testsupport.PostgresTestSupport;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import java.time.Instant;
import java.time.LocalDate;
import java.util.Map;
import java.util.UUID;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Seguridad y contrato HTTP con la cadena real: autenticación JWT, roles, errores de cliente
 * y el contrato JSON de la auditoría que consume Flutter.
 */
class ApiSecurityIntegrationTest extends AbstractSpringIntegrationTest {

    private static final String AUDIT = "/api/v1/planning/seasons/%s/audit";
    private static final String PASSWORD = "Str0ng-passw0rd";

    @Autowired
    private MockMvc mockMvc;

    @Test
    void anAnonymousRequestToAProtectedEndpointIsUnauthorized() throws Exception {
        mockMvc.perform(get(AUDIT.formatted(UUID.randomUUID())))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void aMalformedBearerTokenIsUnauthorized() throws Exception {
        mockMvc.perform(get(AUDIT.formatted(UUID.randomUUID()))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer not-a-jwt"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void theHealthEndpointIsPublic() throws Exception {
        mockMvc.perform(get("/actuator/health")).andExpect(status().isOk());
    }

    @Test
    void otherActuatorEndpointsRequireTheAdminRole() throws Exception {
        mockMvc.perform(get("/actuator/info")).andExpect(status().isUnauthorized());
        mockMvc.perform(get("/actuator/info").with(user("someone").roles("USER")))
                .andExpect(status().isForbidden());
        mockMvc.perform(get("/actuator/info").with(user("admin").roles("ADMIN")))
                .andExpect(status().isOk());
    }

    @Test
    void aRegisteredUserWithTheUserRoleCannotReadTheAudit() throws Exception {
        Registered registered = register();

        mockMvc.perform(get(AUDIT.formatted(UUID.randomUUID()))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + registered.accessToken()))
                .andExpect(status().isForbidden());
    }

    @Test
    void anOrganizerWithARealTokenPassesAuthenticationAndAuthorization() throws Exception {
        Registered registered = register();
        promoteToOrganizer(registered.email());

        mockMvc.perform(get(AUDIT.formatted(UUID.randomUUID()))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + registered.accessToken()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.message").value("La temporada no tiene un calendario generado"));
    }

    @Test
    void aRefreshTokenIsNotAcceptedAsAnAccessToken() throws Exception {
        Registered registered = register();
        promoteToOrganizer(registered.email());

        mockMvc.perform(get(AUDIT.formatted(UUID.randomUUID()))
                        .header(HttpHeaders.AUTHORIZATION, "Bearer " + registered.refreshToken()))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void theAuditReturnsTheDocumentedJsonContract() throws Exception {
        PlanningFixtures data = new PlanningFixtures(PostgresTestSupport.jdbc());
        UUID competition = data.competition();
        UUID season = data.season(competition, LocalDate.of(2035, 1, 1), LocalDate.of(2035, 6, 30));
        data.plan(season);
        UUID teamA = data.fullyAvailableTeam(competition, "A");
        UUID teamB = data.fullyAvailableTeam(competition, "B");
        data.participant(season, teamA);
        data.participant(season, teamB);
        UUID field = data.field(data.venue());
        UUID round = data.round(season, 1, 1, "CONFIRMED");
        data.scheduledGame(round, teamA, teamB, field, Instant.parse("2035-01-02T18:00:00Z"));

        mockMvc.perform(get(AUDIT.formatted(season)).with(user("organizer").roles("ORGANIZER")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.seasonId").value(season.toString()))
                .andExpect(jsonPath("$.includesDraft").value(false))
                .andExpect(jsonPath("$.evaluatedGames").value(1))
                .andExpect(jsonPath("$.pendingGames").value(0))
                .andExpect(jsonPath("$.compliant").value(true))
                .andExpect(jsonPath("$.generatedAt").isString())
                .andExpect(jsonPath("$.rules.length()").value(5))
                .andExpect(jsonPath("$.rules[0].code").value("REST_PERIOD"))
                .andExpect(jsonPath("$.rules[0].status").isString())
                .andExpect(jsonPath("$.league.rating").isString())
                .andExpect(jsonPath("$.teams.length()").value(2))
                .andExpect(jsonPath("$.teams[0].gamesByDay").isMap())
                .andExpect(jsonPath("$.teams[0].score").isNumber());
    }

    @Test
    void aMalformedPathVariableIsABadRequestNotAServerError() throws Exception {
        mockMvc.perform(get(AUDIT.formatted("not-a-uuid")).with(user("organizer").roles("ORGANIZER")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.parameter").value("seasonId"));
    }

    @Test
    void anUnknownRouteIsNotFoundNotAServerError() throws Exception {
        mockMvc.perform(get("/api/v1/does-not-exist").with(user("organizer").roles("ORGANIZER")))
                .andExpect(status().isNotFound());
    }

    @Test
    void anUnsupportedMethodIsMethodNotAllowed() throws Exception {
        mockMvc.perform(post(AUDIT.formatted(UUID.randomUUID())).with(user("organizer").roles("ORGANIZER")))
                .andExpect(status().isMethodNotAllowed())
                .andExpect(header().exists(HttpHeaders.ALLOW));
    }

    @Test
    void anUnreadableBodyIsABadRequest() throws Exception {
        mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{ esto no es json"))
                .andExpect(status().isBadRequest());
    }

    private Registered register() throws Exception {
        String email = "user-" + UUID.randomUUID() + "@example.test";
        String body = """
                {"email":"%s","password":"%s","fullName":"Test User"}
                """.formatted(email, PASSWORD);

        MvcResult result = mockMvc.perform(post("/api/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn();

        String json = result.getResponse().getContentAsString();
        String accessToken = JsonPath.read(json, "$.accessToken");
        String refreshToken = JsonPath.read(json, "$.refreshToken");
        return new Registered(email, accessToken, refreshToken);
    }

    private void promoteToOrganizer(String email) {
        PostgresTestSupport.jdbc().update(
                "UPDATE app_user SET role = 'ORGANIZER' WHERE email = :email", Map.of("email", email));
    }

    private record Registered(String email, String accessToken, String refreshToken) {
    }
}
