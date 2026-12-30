package com.orchedule.standings.domain;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Read-only access to what the table of a season is built from. */
public interface StandingsDataRepository {

    /** Games of a calendar, and how many of them already have a result. */
    record GameCounts(int total, int withResult) {
    }

    Optional<UUID> competitionOf(UUID seasonId);

    List<Participant> participants(UUID seasonId);

    /** Results of the games of the season, with the detail by set when the sport records it. */
    List<GameResult> results(UUID seasonId);

    GameCounts counts(UUID seasonId);
}
