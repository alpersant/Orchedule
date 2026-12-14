package com.orchedule;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import com.orchedule.testsupport.PostgresTestSupport;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

class TeamCsvImportIntegrationTest extends AbstractSpringIntegrationTest {
    private static final String ROOT = "/api/v1/teams/imports/csv";
    @Autowired private MockMvc mvc;
    private final ObjectMapper json = new ObjectMapper();

    @Test void requiresAuthenticationAndManagerRole() throws Exception {
        mvc.perform(post(ROOT + "/preview").contentType("text/csv").content("name\nA\n"))
                .andExpect(status().isUnauthorized());
        mvc.perform(post(ROOT + "/preview").with(user("u").roles("USER"))
                .contentType("text/csv").content("name\nA\n"))
                .andExpect(status().isForbidden());
    }

    @Test void previewDoesNotWriteAndConfirmationCreatesTeams() throws Exception {
        String csv = "name\nNorte\nSur\n";
        String hash = previewHash(csv);
        assertThat(count()).isZero();
        mvc.perform(post(ROOT + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andExpect(jsonPath("$.created").value(2));
        assertThat(count()).isEqualTo(2);
    }

    @Test void invalidLastRowPreventsTheWholeImport() throws Exception {
        String csv = "name\nNorte\n" + "a".repeat(121) + "\n";
        String hash = previewHash(csv);
        mvc.perform(post(ROOT + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().isBadRequest());
        assertThat(count()).isZero();
    }

    @Test void rejectsModifiedFileAndRepeatedConfirmation() throws Exception {
        String csv = "name\nNorte\n";
        String hash = previewHash(csv);
        mvc.perform(post(ROOT + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content("name\nOtro\n"))
                .andExpect(status().isBadRequest());
        mvc.perform(post(ROOT + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().isOk());
        mvc.perform(post(ROOT + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().isBadRequest());
        assertThat(count()).isEqualTo(1);
    }

    @Test void detectsDuplicatesAndFormulaPrefixes() throws Exception {
        mvc.perform(post(ROOT + "/preview").with(user("o").roles("ORGANIZER"))
                .contentType("text/csv").content("name\nNorte\nnorte\n=SUM(A1)\n"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.valid").value(false))
                .andExpect(jsonPath("$.rows[1].errors").isNotEmpty())
                .andExpect(jsonPath("$.rows[2].errors").isNotEmpty());
        assertThat(count()).isZero();
    }

    private String previewHash(String csv) throws Exception {
        String body = mvc.perform(post(ROOT + "/preview").with(user("o").roles("ORGANIZER"))
                .contentType("text/csv").content(csv)).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return json.readTree(body).get("sha256").asText();
    }

    private int count() {
        return PostgresTestSupport.jdbc().queryForObject("SELECT count(*) FROM team", Map.of(), Integer.class);
    }
}
