package com.orchedule.scheduling.planning.update;

import com.fasterxml.jackson.databind.JsonNode;
import com.orchedule.scheduling.planning.partial.GameAssignmentService;
import com.orchedule.scheduling.planning.update.SchedulingUpdateModels.SeasonRules;
import com.orchedule.scheduling.planning.update.SchedulingUpdateModels.TeamRule;
import com.orchedule.scheduling.planning.update.SchedulingUpdateModels.UpdateSeasonRulesRequest;
import com.orchedule.scheduling.planning.update.SchedulingUpdateModels.UpdateTeamRuleRequest;
import jakarta.validation.Validation;
import jakarta.validation.Validator;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.TestingAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class SchedulingRulesServiceTest {

    private final SchedulingUpdateRepository repository = mock(SchedulingUpdateRepository.class);
    private final SchedulingRuleValidator validator = mock(SchedulingRuleValidator.class);
    private final GameAssignmentService assignments = mock(GameAssignmentService.class);
    private final SchedulingUpdateService service =
            new SchedulingUpdateService(repository, validator, assignments);

    private final UUID season = UUID.randomUUID();
    private final UUID team = UUID.randomUUID();

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }

    @Test
    void rejectsRestHoursOutsideTheAllowedRange() {
        for (int invalid : new int[]{-1, SchedulingUpdateModels.MAX_REST_HOURS + 1}) {
            var error = assertThrows(ResponseStatusException.class,
                    () -> service.updateSeasonRules(season, new UpdateSeasonRulesRequest(invalid, null)));
            assertEquals(HttpStatus.BAD_REQUEST, error.getStatusCode());
        }

        verify(repository, never()).updateSeasonRules(any(), any());
    }

    @Test
    void rejectsWeeklyLimitsOutsideTheAllowedRange() {
        for (int invalid : new int[]{0, SchedulingUpdateModels.MAX_MATCHES_PER_WEEK + 1}) {
            var error = assertThrows(ResponseStatusException.class,
                    () -> service.updateSeasonRules(season, new UpdateSeasonRulesRequest(null, invalid)));
            assertEquals(HttpStatus.BAD_REQUEST, error.getStatusCode());
        }
    }

    @Test
    void rejectsAnUpdateWithoutValues() {
        var error = assertThrows(ResponseStatusException.class,
                () -> service.updateSeasonRules(season, new UpdateSeasonRulesRequest(null, null)));

        assertEquals(HttpStatus.BAD_REQUEST, error.getStatusCode());
    }

    @Test
    void updatesSeasonRulesAndRecordsThePreviousValues() {
        var previous = new SeasonRules(season, 48, 2);
        var updated = new SeasonRules(season, 72, 3);
        when(repository.seasonRules(season)).thenReturn(previous);
        when(repository.updateSeasonRules(eq(season), any())).thenReturn(updated);

        var result = service.updateSeasonRules(season, new UpdateSeasonRulesRequest(72, 3));

        assertEquals(updated, result);
        var before = ArgumentCaptor.forClass(JsonNode.class);
        var after = ArgumentCaptor.forClass(JsonNode.class);
        verify(repository).history(eq(season), isNull(), eq("UPDATE_SEASON_RULES"), anyString(),
                eq("SUCCESS"), anyString(), anyString(), before.capture(), after.capture());
        assertEquals(48, before.getValue().get("defaultMinRestHours").asInt());
        assertEquals(72, after.getValue().get("defaultMinRestHours").asInt());
    }

    @Test
    void aTeamExceptionRequiresTheTeamToParticipate() {
        when(repository.isParticipant(season, team)).thenReturn(false);

        var error = assertThrows(ResponseStatusException.class,
                () -> service.saveTeamRule(season, team, new UpdateTeamRuleRequest(24, 1)));

        assertEquals(HttpStatus.NOT_FOUND, error.getStatusCode());
        verify(repository, never()).saveTeamRule(any(), any(), any());
    }

    @Test
    void savingATeamExceptionKeepsThePreviousOneInTheHistory() {
        var previous = new TeamRule(season, team, 48, 2);
        var updated = new TeamRule(season, team, 24, 1);
        when(repository.isParticipant(season, team)).thenReturn(true);
        when(repository.teamRule(season, team)).thenReturn(Optional.of(previous));
        when(repository.saveTeamRule(eq(season), eq(team), any())).thenReturn(updated);

        assertEquals(updated, service.saveTeamRule(season, team, new UpdateTeamRuleRequest(24, 1)));

        var before = ArgumentCaptor.forClass(JsonNode.class);
        verify(repository).history(eq(season), isNull(), eq("SAVE_TEAM_RULE"), anyString(),
                eq("SUCCESS"), anyString(), anyString(), before.capture(), any());
        assertNotNull(before.getValue());
        assertEquals(48, before.getValue().get("minRestHours").asInt());
    }

    @Test
    void removingAMissingExceptionIsNotFound() {
        when(repository.teamRule(season, team)).thenReturn(Optional.empty());

        var error = assertThrows(ResponseStatusException.class, () -> service.deleteTeamRule(season, team));

        assertEquals(HttpStatus.NOT_FOUND, error.getStatusCode());
        verify(repository, never()).deleteTeamRule(any(), any());
    }

    @Test
    void removingAnExceptionIsRecorded() {
        when(repository.teamRule(season, team)).thenReturn(Optional.of(new TeamRule(season, team, 24, 1)));

        service.deleteTeamRule(season, team);

        verify(repository).deleteTeamRule(season, team);
        var after = ArgumentCaptor.forClass(JsonNode.class);
        verify(repository).history(eq(season), isNull(), eq("REMOVE_TEAM_RULE"), anyString(),
                eq("SUCCESS"), anyString(), anyString(), any(), after.capture());
        assertNull(after.getValue());
    }

    @Test
    void theOverviewTellsOrganizersTheyCanEdit() {
        var defaults = new SeasonRules(season, 48, 2);
        when(repository.seasonRules(season)).thenReturn(defaults);
        when(repository.participantRules(season, defaults)).thenReturn(List.of());

        SecurityContextHolder.getContext()
                .setAuthentication(new TestingAuthenticationToken("ana", "x", "ROLE_ORGANIZER"));
        assertTrue(service.rulesOverview(season).canManage());

        SecurityContextHolder.getContext()
                .setAuthentication(new TestingAuthenticationToken("leo", "x", "ROLE_USER"));
        assertFalse(service.rulesOverview(season).canManage());
    }

    @Test
    void requestsAreValidatedByBeanValidation() {
        try (var factory = Validation.buildDefaultValidatorFactory()) {
            Validator beanValidator = factory.getValidator();

            assertEquals(2, beanValidator.validate(new UpdateSeasonRulesRequest(-1, 8)).size());
            assertEquals(0, beanValidator.validate(new UpdateSeasonRulesRequest(48, 2)).size());
            assertEquals(0, beanValidator.validate(new UpdateSeasonRulesRequest(null, null)).size());
            assertEquals(1, beanValidator.validate(new UpdateTeamRuleRequest(337, null)).size());
        }
    }
}
