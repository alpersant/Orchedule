package com.orchedule.standings.domain;

import java.time.Instant;

/** A result as saved: [version] changes with every correction, so two people cannot overwrite each other. */
public record StoredResult(GameResult result, long version, String updatedBy, Instant updatedAt) {
}
