package com.orchedule.standings.domain;

import java.util.Optional;
import java.util.UUID;

public interface GameResultRepository {

    Optional<GameContext> findGame(UUID gameId);

    Optional<StoredResult> find(UUID gameId);

    void insert(UUID gameId, GameResult result, String actor);

    /** Returns false when the saved version is no longer [expectedVersion]. */
    boolean update(UUID gameId, GameResult result, long expectedVersion, String actor);

    /** Returns false when the saved version is no longer [expectedVersion]. */
    boolean delete(UUID gameId, long expectedVersion);
}
