package com.orchedule;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.orchedule.field.domain.FieldRepository;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import com.orchedule.venue.domain.VenueRepository;
import com.orchedule.venue.domain.VenueStatus;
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

class FieldCsvImportIntegrationTest extends AbstractSpringIntegrationTest {
    @Autowired private MockMvc mvc;
    @Autowired private VenueRepository venues;
    @Autowired private FieldRepository fields;
    private final ObjectMapper json = new ObjectMapper();

    private UUID venue(boolean active) {
        return venues.create("Sede " + UUID.randomUUID(), "Madrid", null, null,
                active ? VenueStatus.ACTIVE : VenueStatus.INACTIVE, active);
    }

    private String root(UUID venueId) {
        return "/api/v1/venues/" + venueId + "/fields/imports/csv";
    }

    private String previewHash(UUID venueId, String csv) throws Exception {
        String body = mvc.perform(post(root(venueId) + "/preview").with(user("o").roles("ORGANIZER"))
                        .contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return json.readTree(body).get("sha256").asText();
    }

    private void confirm(UUID venueId, String hash, String csv, int expectedStatus) throws Exception {
        mvc.perform(post(root(venueId) + "/confirm").with(user("o").roles("ORGANIZER"))
                .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().is(expectedStatus));
    }

    @Test
    void requiresAuthenticationAndManagerRole() throws Exception {
        UUID venueId = venue(true);
        mvc.perform(post(root(venueId) + "/preview").contentType("text/csv").content("name\nA\n"))
                .andExpect(status().isUnauthorized());
        mvc.perform(post(root(venueId) + "/preview").with(user("u").roles("USER"))
                .contentType("text/csv").content("name\nA\n")).andExpect(status().isForbidden());
        mvc.perform(get(root(venueId) + "/template").with(user("u").roles("USER")))
                .andExpect(status().isForbidden());
    }

    @Test
    void previewDoesNotWriteAndConfirmationCreatesFields() throws Exception {
        UUID venueId = venue(true);
        String csv = "name\nCampo A\nCampo B\n";
        String hash = previewHash(venueId, csv);
        assertThat(fields.findByVenueId(venueId)).isEmpty();
        mvc.perform(post(root(venueId) + "/confirm").with(user("o").roles("ORGANIZER"))
                        .param("sha256", hash).contentType("text/csv").content(csv))
                .andExpect(status().isOk()).andExpect(jsonPath("$.created").value(2));
        assertThat(fields.findByVenueId(venueId)).hasSize(2);
    }

    @Test
    void unknownOrInactiveVenueIsRejected() throws Exception {
        for (UUID venueId : new UUID[] {UUID.randomUUID(), venue(false)}) {
            mvc.perform(post(root(venueId) + "/preview").with(user("o").roles("ORGANIZER"))
                    .contentType("text/csv").content("name\nA\n")).andExpect(status().isBadRequest());
        }
    }

    @Test
    void invalidRowPreventsTheWholeImport() throws Exception {
        UUID venueId = venue(true);
        String csv = "name\nCampo A\n" + "x".repeat(101) + "\n";
        String hash = previewHash(venueId, csv);
        confirm(venueId, hash, csv, 400);
        assertThat(fields.findByVenueId(venueId)).isEmpty();
    }

    @Test
    void detectsDuplicatesAndFormulaPrefixes() throws Exception {
        UUID venueId = venue(true);
        mvc.perform(post(root(venueId) + "/preview").with(user("o").roles("ORGANIZER"))
                        .contentType("text/csv").content("name\nCampo\ncampo\n=SUM(A1)\n"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.valid").value(false))
                .andExpect(jsonPath("$.rows[1].errors").isNotEmpty())
                .andExpect(jsonPath("$.rows[2].errors").isNotEmpty());
        assertThat(fields.findByVenueId(venueId)).isEmpty();
    }

    @Test
    void rejectsModifiedFileRepeatedConfirmationAndExistingNames() throws Exception {
        UUID venueId = venue(true);
        String csv = "name\nCampo A\n";
        String hash = previewHash(venueId, csv);
        confirm(venueId, hash, "name\nOtro\n", 400);
        confirm(venueId, hash, csv, 200);
        confirm(venueId, hash, csv, 400);
        assertThat(fields.findByVenueId(venueId)).hasSize(1);
    }

    @Test
    void sameNameIsAllowedInAnotherVenue() throws Exception {
        UUID first = venue(true);
        UUID second = venue(true);
        String csv = "name\nCampo A\n";
        confirm(first, previewHash(first, csv), csv, 200);
        confirm(second, previewHash(second, csv), csv, 200);
        assertThat(fields.findByVenueId(second)).hasSize(1);
    }
}
