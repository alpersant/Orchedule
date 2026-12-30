package com.orchedule.standings.domain;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SportProfileRepository {

    List<SportProfile> findAll();

    Optional<SportProfile> findById(UUID id);

    /** True when another profile already uses the name, ignoring case. [exceptId] may be null. */
    boolean existsByName(String name, UUID exceptId);

    void insert(SportProfile profile);

    void update(SportProfile profile);

    void delete(UUID id);

    boolean inUse(UUID id);

    boolean competitionExists(UUID competitionId);

    Optional<SportProfile> findForCompetition(UUID competitionId);

    void assign(UUID competitionId, UUID profileId);

    void unassign(UUID competitionId);
}
