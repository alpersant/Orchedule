package com.orchedule.standings.domain;

import java.util.Objects;
import java.util.UUID;

/** A team that appears in the table, even before it has played. */
public record Participant(UUID id, String name) {

    public Participant {
        Objects.requireNonNull(id, "id");
        name = name == null ? "" : name;
    }
}
