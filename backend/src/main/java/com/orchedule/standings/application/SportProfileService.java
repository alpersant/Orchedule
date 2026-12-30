package com.orchedule.standings.application;

import com.orchedule.standings.domain.ResultFormat;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class SportProfileService {

    static final int MAX_NAME = 80;
    static final int MAX_LABEL = 30;
    static final String DEFAULT_LABEL = "Puntos";

    private final SportProfileRepository repository;

    public SportProfileService(SportProfileRepository repository) {
        this.repository = repository;
    }

    @PreAuthorize("isAuthenticated()")
    @Transactional(readOnly = true)
    public List<SportProfile> list() {
        return repository.findAll();
    }

    @PreAuthorize("isAuthenticated()")
    @Transactional(readOnly = true)
    public SportProfile get(UUID id) {
        return find(id);
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public SportProfile create(String name, String scoreLabel, ScoringRules rules) {
        return create(name, scoreLabel, rules, ResultFormat.SINGLE_SCORE);
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public SportProfile create(String name, String scoreLabel, ScoringRules rules, ResultFormat format) {
        String cleanName = cleanName(name);
        if (repository.existsByName(cleanName, null)) {
            throw conflict("Ya existe un perfil con ese nombre.");
        }
        SportProfile profile = new SportProfile(UUID.randomUUID(), cleanName, false, cleanLabel(scoreLabel), rules,
                format);
        repository.insert(profile);
        return profile;
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public SportProfile update(UUID id, String name, String scoreLabel, ScoringRules rules) {
        return update(id, name, scoreLabel, rules, ResultFormat.SINGLE_SCORE);
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public SportProfile update(UUID id, String name, String scoreLabel, ScoringRules rules, ResultFormat format) {
        SportProfile current = find(id);
        if (current.preset()) {
            throw conflict("Los perfiles predefinidos no se pueden modificar. Crea una copia y edítala.");
        }
        String cleanName = cleanName(name);
        if (repository.existsByName(cleanName, id)) {
            throw conflict("Ya existe un perfil con ese nombre.");
        }
        SportProfile updated = new SportProfile(id, cleanName, false, cleanLabel(scoreLabel), rules, format);
        repository.update(updated);
        return updated;
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public void delete(UUID id) {
        SportProfile current = find(id);
        if (current.preset()) {
            throw conflict("Los perfiles predefinidos no se pueden eliminar.");
        }
        if (repository.inUse(id)) {
            throw conflict("El perfil lo usa alguna competición. Cámbiala de perfil antes de eliminarlo.");
        }
        repository.delete(id);
    }

    @PreAuthorize("isAuthenticated()")
    @Transactional(readOnly = true)
    public Optional<SportProfile> forCompetition(UUID competitionId) {
        return repository.findForCompetition(competitionId);
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public SportProfile assign(UUID competitionId, UUID profileId) {
        if (!repository.competitionExists(competitionId)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "La competición no existe.");
        }
        SportProfile profile = find(profileId);
        repository.assign(competitionId, profileId);
        return profile;
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public void unassign(UUID competitionId) {
        repository.unassign(competitionId);
    }

    private SportProfile find(UUID id) {
        return repository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "El perfil no existe."));
    }

    private static String cleanName(String name) {
        String clean = name == null ? "" : name.trim();
        if (clean.isEmpty() || clean.length() > MAX_NAME) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "El nombre es obligatorio y admite hasta " + MAX_NAME + " caracteres.");
        }
        return clean;
    }

    private static String cleanLabel(String label) {
        String clean = label == null ? "" : label.trim();
        if (clean.isEmpty()) {
            return DEFAULT_LABEL;
        }
        if (clean.length() > MAX_LABEL) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST,
                    "La unidad del marcador admite hasta " + MAX_LABEL + " caracteres.");
        }
        return clean;
    }

    private static ResponseStatusException conflict(String message) {
        return new ResponseStatusException(HttpStatus.CONFLICT, message);
    }
}
