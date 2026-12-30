package com.orchedule.standings.domain;

import java.time.Instant;
import java.util.UUID;

/** What the results need to know about a game of a calendar. */
public record GameContext(UUID gameId, UUID seasonId, UUID competitionId, UUID homeTeamId, UUID awayTeamId,
                          boolean confirmed, Instant scheduledAt) {
}
