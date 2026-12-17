package com.orchedule.scheduling.planning.update;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.orchedule.scheduling.planning.update.SchedulingUpdateModels.*;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Set;
import java.util.UUID;

import static com.orchedule.scheduling.planning.update.SchedulingUpdateModels.MAX_MATCHES_PER_WEEK;
import static com.orchedule.scheduling.planning.update.SchedulingUpdateModels.MAX_REST_HOURS;

@Service
public class SchedulingUpdateService {
    private static final Set<String> MANAGER_AUTHORITIES = Set.of("ROLE_ADMIN", "ROLE_ORGANIZER");

    private final SchedulingUpdateRepository repository;
    private final SchedulingRuleValidator validator;
    private final com.orchedule.scheduling.planning.partial.GameAssignmentService assignments;
    private final ObjectMapper objectMapper = new ObjectMapper();

    public SchedulingUpdateService(
        SchedulingUpdateRepository repository,
        SchedulingRuleValidator validator,
        com.orchedule.scheduling.planning.partial.GameAssignmentService assignments
    ) {
        this.assignments = assignments;
        this.repository = repository;
        this.validator = validator;
    }

    @Transactional(readOnly = true)
    @PreAuthorize("isAuthenticated()")
    public SeasonRules seasonRules(UUID seasonId) {
        return repository.seasonRules(seasonId);
    }

    /** Season defaults and the effective rule of each participant, with a flag telling who can edit. */
    @Transactional(readOnly = true)
    @PreAuthorize("isAuthenticated()")
    public RulesOverview rulesOverview(UUID seasonId) {
        var defaults = repository.seasonRules(seasonId);
        return new RulesOverview(
            seasonId,
            defaults.defaultMinRestHours(),
            defaults.defaultMaxMatchesPerWeek(),
            canManage(),
            repository.participantRules(seasonId, defaults)
        );
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public SeasonRules updateSeasonRules(UUID seasonId, UpdateSeasonRulesRequest request) {
        validate(request.defaultMinRestHours(), request.defaultMaxMatchesPerWeek());
        var previous = repository.seasonRules(seasonId);
        var updated = repository.updateSeasonRules(seasonId, request);
        history(seasonId, null, "UPDATE_SEASON_RULES", "Actualizar reglas de temporada",
            "SUCCESS", "Reglas de temporada actualizadas", previous, updated);
        return updated;
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public TeamRule saveTeamRule(UUID seasonId, UUID teamId, UpdateTeamRuleRequest request) {
        validate(request.minRestHours(), request.maxMatchesPerWeek());
        requireParticipant(seasonId, teamId);
        var previous = repository.teamRule(seasonId, teamId).orElse(null);
        var updated = repository.saveTeamRule(seasonId, teamId, request);
        history(seasonId, null, "SAVE_TEAM_RULE", "Guardar regla de equipo",
            "SUCCESS", "Regla específica guardada para el equipo", previous, updated);
        return updated;
    }

    /** Removes a team's exception; the team follows the season defaults again. */
    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public void deleteTeamRule(UUID seasonId, UUID teamId) {
        var previous = repository.teamRule(seasonId, teamId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND,
                "Este equipo no tiene una excepción de reglas."));
        repository.deleteTeamRule(seasonId, teamId);
        history(seasonId, null, "REMOVE_TEAM_RULE", "Quitar regla de equipo",
            "SUCCESS", "El equipo vuelve a usar las reglas de la temporada", previous, null);
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public GameConfirmation confirm(UUID gameId) {
        assignments.confirmLegacy(gameId);
        return repository.confirmation(gameId);
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public GameConfirmation unconfirm(UUID gameId) {
        assignments.unconfirmLegacy(gameId);
        return repository.confirmation(gameId);
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public Alternative createAlternative(UUID gameId, CreateAlternativeRequest request) {
        var seasonId = requireSeason(gameId);
        if (repository.isConfirmed(gameId)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                "A confirmed game cannot receive an alternative");
        }
        if (request.alternativeWeek() < 1) {
            throw new IllegalArgumentException("Alternative week must be positive");
        }
        if (request.proposedDay() == null || request.proposedDay().isBlank()) {
            throw new IllegalArgumentException("Proposed day is required");
        }
        if (request.proposedTime() == null) {
            throw new IllegalArgumentException("Proposed time is required");
        }
        var created = repository.createAlternative(gameId, request, actor());
        history(seasonId, gameId, "CREATE_ALTERNATIVE", "Proponer alternativa",
            "SUCCESS", "Alternativa creada en otra semana", null, created);
        return created;
    }

    @Transactional
    @PreAuthorize("hasAnyRole('ADMIN', 'ORGANIZER')")
    public Alternative decide(UUID alternativeId, boolean accepted) {
        var alternative = repository.alternative(alternativeId);
        var seasonId = requireSeason(alternative.gameId());
        var updated = repository.decide(alternativeId, accepted, actor());
        history(seasonId, alternative.gameId(),
            accepted ? "ACCEPT_ALTERNATIVE" : "REJECT_ALTERNATIVE",
            accepted ? "Aceptar alternativa" : "Rechazar alternativa",
            "SUCCESS",
            accepted ? "Alternativa aceptada" : "Alternativa rechazada",
            alternative, updated);
        return updated;
    }

    @Transactional(readOnly = true)
    @PreAuthorize("isAuthenticated()")
    public List<Alternative> alternatives(UUID gameId) {
        return repository.alternatives(gameId);
    }

    @Transactional(readOnly = true)
    @PreAuthorize("isAuthenticated()")
    public List<HistoryEntry> history(UUID seasonId) {
        return repository.history(seasonId, 200);
    }

    /** Both limits are optional, but at least one must come, and each one must be inside its range. */
    private void validate(Integer rest, Integer week) {
        if (rest == null && week == null) {
            throw badRequest("Indica al menos un valor para las reglas.");
        }
        if (rest != null && (rest < 0 || rest > MAX_REST_HOURS)) {
            throw badRequest("El descanso mínimo debe estar entre 0 y " + MAX_REST_HOURS + " horas.");
        }
        if (week != null && (week < 1 || week > MAX_MATCHES_PER_WEEK)) {
            throw badRequest("El máximo de partidos por semana debe estar entre 1 y " + MAX_MATCHES_PER_WEEK + ".");
        }
    }

    private void requireParticipant(UUID seasonId, UUID teamId) {
        if (!repository.isParticipant(seasonId, teamId)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND,
                "El equipo no participa en el calendario de esta temporada.");
        }
    }

    private static ResponseStatusException badRequest(String message) {
        return new ResponseStatusException(HttpStatus.BAD_REQUEST, message);
    }

    private boolean canManage() {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null) {
            return false;
        }
        for (GrantedAuthority authority : authentication.getAuthorities()) {
            if (MANAGER_AUTHORITIES.contains(authority.getAuthority())) {
                return true;
            }
        }
        return false;
    }

    private UUID requireSeason(UUID gameId) {
        return repository.gameId(gameId)
            .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Game not found"));
    }

    private String actor() {
        var authentication = SecurityContextHolder.getContext().getAuthentication();
        return authentication == null ? "system" : authentication.getName();
    }

    private void history(
        UUID seasonId,
        UUID gameId,
        String action,
        String operation,
        String result,
        String detail,
        Object previous,
        Object next
    ) {
        repository.history(
            seasonId,
            gameId,
            action,
            operation,
            result,
            actor(),
            detail,
            toJson(previous),
            toJson(next)
        );
    }

    private JsonNode toJson(Object value) {
        return value == null ? null : objectMapper.valueToTree(value);
    }
}
