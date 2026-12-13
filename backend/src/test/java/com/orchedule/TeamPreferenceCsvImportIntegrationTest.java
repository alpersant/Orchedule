package com.orchedule;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.orchedule.competition.domain.Competition;
import com.orchedule.competition.domain.CompetitionRepository;
import com.orchedule.team.domain.TeamPreferenceRepository;
import com.orchedule.team.domain.TeamRepository;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.MockMvc;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

class TeamPreferenceCsvImportIntegrationTest extends AbstractSpringIntegrationTest {
    private static final String HEADER =
            "team,restriction_type,excluded_day,excluded_hour,days_first,days_second,hours_first,hours_second\n";

    @Autowired private MockMvc mvc;
    @Autowired private TeamRepository teams;
    @Autowired private TeamPreferenceRepository preferences;
    @Autowired private CompetitionRepository competitions;
    private final ObjectMapper json = new ObjectMapper();

    private UUID competition() {
        return competitions.save(Competition.createWithDefaults("Liga " + UUID.randomUUID(), null)).getId();
    }

    private String team(String suffix) {
        String name = "Equipo " + suffix + " " + UUID.randomUUID();
        teams.create(name);
        return name;
    }

    private UUID teamId(String name) {
        return teams.findAll().stream().filter(t -> t.name().equals(name)).findFirst().orElseThrow().id();
    }

    private String hourRow(String team) {
        return team + ",EXCLUDED_HOUR,,22:00,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00,20:00;21:00\n";
    }

    private String dayRow(String team) {
        return team + ",EXCLUDED_DAY,FRIDAY,,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00;20:00;21:00,22:00\n";
    }

    private String root(UUID competitionId) {
        return "/api/v1/competitions/" + competitionId + "/team-preferences/imports/csv";
    }

    private String previewHash(UUID competitionId, String csv, boolean replace) throws Exception {
        String body = mvc.perform(post(root(competitionId) + "/preview").param("replaceExisting", "" + replace)
                        .with(user("o").roles("ORGANIZER")).contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return json.readTree(body).get("sha256").asText();
    }

    private void confirm(UUID competitionId, String hash, String csv, boolean replace, int expected)
            throws Exception {
        mvc.perform(post(root(competitionId) + "/confirm").param("sha256", hash)
                        .param("replaceExisting", "" + replace)
                        .with(user("o").roles("ORGANIZER")).contentType("text/csv").content(csv))
                .andExpect(status().is(expected));
    }

    @Test
    void requiresAuthenticationAndManagerRole() throws Exception {
        UUID competitionId = competition();
        mvc.perform(post(root(competitionId) + "/preview").contentType("text/csv").content(HEADER))
                .andExpect(status().isUnauthorized());
        mvc.perform(post(root(competitionId) + "/preview").with(user("u").roles("USER"))
                .contentType("text/csv").content(HEADER)).andExpect(status().isForbidden());
        mvc.perform(get(root(competitionId) + "/template").with(user("u").roles("USER")))
                .andExpect(status().isForbidden());
    }

    @Test
    void previewDoesNotWriteAndConfirmationSavesPreferences() throws Exception {
        UUID competitionId = competition();
        String north = team("Norte");
        String south = team("Sur");
        String csv = HEADER + hourRow(north) + dayRow(south);
        String hash = previewHash(competitionId, csv, false);
        assertThat(preferences.findByCompetitionId(competitionId)).isEmpty();
        mvc.perform(post(root(competitionId) + "/confirm").param("sha256", hash)
                        .with(user("o").roles("ORGANIZER")).contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andExpect(jsonPath("$.created").value(2))
                .andExpect(jsonPath("$.replaced").value(0));
        assertThat(preferences.existsByTeamIdAndCompetitionId(teamId(north), competitionId)).isTrue();
        assertThat(preferences.existsByTeamIdAndCompetitionId(teamId(south), competitionId)).isTrue();
    }

    @Test
    void reportsUnknownTeamsInvalidRulesAndDuplicates() throws Exception {
        UUID competitionId = competition();
        String known = team("Norte");
        String twoDays = known + ",EXCLUDED_HOUR,,22:00,MONDAY;TUESDAY,,18:00,\n";
        mvc.perform(post(root(competitionId) + "/preview").with(user("o").roles("ORGANIZER"))
                        .contentType("text/csv")
                        .content(HEADER + hourRow("Equipo inexistente") + twoDays + hourRow(known)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.valid").value(false))
                .andExpect(jsonPath("$.rows[0].errors").isNotEmpty())
                .andExpect(jsonPath("$.rows[1].errors").isNotEmpty())
                .andExpect(jsonPath("$.rows[2].errors").isNotEmpty());
        assertThat(preferences.findByCompetitionId(competitionId)).isEmpty();
    }

    @Test
    void invalidRowPreventsTheWholeImport() throws Exception {
        UUID competitionId = competition();
        String good = team("Norte");
        String bad = team("Sur");
        String csv = HEADER + hourRow(good) + bad + ",EXCLUDED_HOUR,,22:00,MONDAY,,18:00,\n";
        String hash = previewHash(competitionId, csv, false);
        confirm(competitionId, hash, csv, false, 400);
        assertThat(preferences.findByCompetitionId(competitionId)).isEmpty();
    }

    @Test
    void existingPreferencesAreOnlyReplacedWhenExplicitlyRequested() throws Exception {
        UUID competitionId = competition();
        String name = team("Norte");
        String csv = HEADER + hourRow(name);
        confirm(competitionId, previewHash(competitionId, csv, false), csv, false, 200);

        mvc.perform(post(root(competitionId) + "/preview").with(user("o").roles("ORGANIZER"))
                        .contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andExpect(jsonPath("$.valid").value(false))
                .andExpect(jsonPath("$.rows[0].replacing").value(true));
        confirm(competitionId, previewHash(competitionId, csv, false), csv, false, 400);

        String hash = previewHash(competitionId, csv, true);
        mvc.perform(post(root(competitionId) + "/confirm").param("sha256", hash)
                        .param("replaceExisting", "true").with(user("o").roles("ORGANIZER"))
                        .contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andExpect(jsonPath("$.created").value(0))
                .andExpect(jsonPath("$.replaced").value(1));
    }

    @Test
    void unknownOrClosedCompetitionIsRejected() throws Exception {
        Competition closed = Competition.createWithDefaults("Liga " + UUID.randomUUID(), null);
        closed.close();
        UUID closedId = competitions.save(closed).getId();
        for (UUID competitionId : new UUID[] {UUID.randomUUID(), closedId}) {
            mvc.perform(post(root(competitionId) + "/preview").with(user("o").roles("ORGANIZER"))
                    .contentType("text/csv").content(HEADER + hourRow(team("Norte"))))
                    .andExpect(status().isBadRequest());
        }
    }

    @Test
    void rejectsModifiedFileAndMalformedCsv() throws Exception {
        UUID competitionId = competition();
        String name = team("Norte");
        String csv = HEADER + hourRow(name);
        String hash = previewHash(competitionId, csv, false);
        confirm(competitionId, hash, HEADER + dayRow(name), false, 400);
        mvc.perform(post(root(competitionId) + "/preview").with(user("o").roles("ORGANIZER"))
                .contentType("text/csv").content("team\n" + name + "\n")).andExpect(status().isBadRequest());
        assertThat(preferences.findByCompetitionId(competitionId)).isEmpty();
    }
}
