package com.orchedule.team.application.port;

import java.util.UUID;

/** Cross-module competition check that does not expose the competition domain model. */
public interface ImportCompetitionPort {
    /** True when the competition exists and accepts preference changes (not closed or archived). */
    boolean isOpen(UUID competitionId);

    /** Locks the competition row until the end of the current transaction. */
    boolean lockIfOpen(UUID competitionId);
}
