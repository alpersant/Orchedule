package com.orchedule.standings.domain;

import java.util.UUID;

/**
 * One row of the table. Teams that no criterion can separate share the same [rank] and have [tied] set,
 * so the screen can say so instead of inventing an order.
 */
public record Standing(int rank, boolean tied, UUID teamId, String teamName, int played, int wins, int draws,
                       int losses, int scoreFor, int scoreAgainst, int points) {

    public int scoreDifference() {
        return scoreFor - scoreAgainst;
    }
}
