package com.orchedule.field.application.port;

import java.util.UUID;

/** Cross-module venue check that does not expose the venue domain model. */
public interface ImportVenuePort {
    boolean isActive(UUID venueId);

    /** Locks the venue row until the end of the current transaction. */
    boolean lockIfActive(UUID venueId);
}
