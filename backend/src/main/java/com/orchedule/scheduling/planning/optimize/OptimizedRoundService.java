package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.partial.GameAssignmentService;
import com.orchedule.scheduling.planning.partial.PartialPlanningRepository;
import com.orchedule.scheduling.planning.partial.PartialRoundService;
import com.orchedule.scheduling.planning.partial.PartialSlotResolver;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Primary;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

/**
 * Entry point used by the round endpoints. Planning and regenerating a round go through the optimizer, which
 * leaves every other round untouched. Confirming, cancelling and any case the optimizer does not handle are
 * delegated to the round planner.
 */
@Primary
@Service
public class OptimizedRoundService extends PartialRoundService {

    private final SeasonCalendarGenerator generator;

    public OptimizedRoundService(PartialPlanningRepository repo,
                                 PartialSlotResolver resolver,
                                 SeasonContextPort seasons,
                                 GameAssignmentService assignments,
                                 SeasonCalendarGenerator generator,
                                 @Value("${orchedule.planning.partial.max-nodes:100000}") int maxNodes,
                                 @Value("${orchedule.planning.partial.search-ms:1000}") long searchMs) {
        super(repo, resolver, seasons, assignments, maxNodes, searchMs);
        this.generator = generator;
    }

    @Override
    @Transactional(timeout = 150)
    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    public void execute(UUID season, int number, String action, long version) {
        boolean generates = "schedule".equals(action) || "regenerate".equals(action);
        if (generates && generator.generateRound(season, number, action, version)) {
            return;
        }
        super.execute(season, number, action, version);
    }
}
