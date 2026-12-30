package com.orchedule.standings.domain;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class ResultFormatTest {

    private static final UUID HOME = UUID.nameUUIDFromBytes("home".getBytes());
    private static final UUID AWAY = UUID.nameUUIDFromBytes("away".getBytes());
    private static final ResultFormat SETS = new ResultFormat(true, 2);

    private static List<PartScore> sets(int... games) {
        var parts = new java.util.ArrayList<PartScore>();
        for (int i = 0; i < games.length; i += 2) {
            parts.add(new PartScore(games[i], games[i + 1]));
        }
        return parts;
    }

    private static void rejects(Runnable action, String message) {
        assertThatThrownBy(action::run).isInstanceOf(IllegalArgumentException.class).hasMessageContaining(message);
    }

    @Test
    void theScoreOfAGameIsTheNumberOfSetsEachSideWon() {
        GameResult result = SETS.build(HOME, AWAY, null, null, null, sets(6, 4, 3, 6, 7, 5), false);

        assertThat(result.homeScore()).isEqualTo(2);
        assertThat(result.awayScore()).isEqualTo(1);
        assertThat(result.parts()).hasSize(3);
        assertThat(result.forfeit()).isEqualTo(Forfeit.NONE);
    }

    @Test
    void aSetCannotEndInADraw() {
        rejects(() -> SETS.build(HOME, AWAY, null, null, null, sets(6, 6, 6, 4), false), "empate");
    }

    @Test
    void aSetAfterTheGameWasDecidedIsRejected() {
        rejects(() -> SETS.build(HOME, AWAY, null, null, null, sets(6, 1, 6, 2, 6, 3), false), "decidido");
    }

    @Test
    void anUnfinishedGameIsRejected() {
        rejects(() -> SETS.build(HOME, AWAY, null, null, null, sets(6, 1, 3, 6), false), "no está terminado");
        rejects(() -> SETS.build(HOME, AWAY, null, null, null, List.of(), false), "cada set");
    }

    @Test
    void aScoreThatDisagreesWithTheSetsIsRejected() {
        rejects(() -> SETS.build(HOME, AWAY, 0, 2, null, sets(6, 4, 6, 2), false), "no coincide");
        assertThat(SETS.build(HOME, AWAY, 2, 0, null, sets(6, 4, 6, 2), false).homeScore()).isEqualTo(2);
    }

    @Test
    void aWalkoverWithoutSetsAwardsTheWholeGame() {
        GameResult result = SETS.build(HOME, AWAY, null, null, Forfeit.AWAY_WINS, List.of(), false);

        assertThat(result.homeScore()).isZero();
        assertThat(result.awayScore()).isEqualTo(2);
        assertThat(result.forfeit()).isEqualTo(Forfeit.AWAY_WINS);
    }

    @Test
    void withASingleScoreThePeriodsMustAddUpToIt() {
        GameResult result = ResultFormat.SINGLE_SCORE.build(HOME, AWAY, 42, 38, null, sets(20, 18, 22, 20), false);
        assertThat(result.parts()).hasSize(2);

        rejects(() -> ResultFormat.SINGLE_SCORE.build(HOME, AWAY, 50, 38, null, sets(20, 18, 22, 20), false),
                "no coincide");
    }

    @Test
    void aSingleScoreIsRequiredAndADrawNeedsToBeAllowed() {
        rejects(() -> ResultFormat.SINGLE_SCORE.build(HOME, AWAY, 1, null, null, List.of(), true), "dos equipos");
        rejects(() -> ResultFormat.SINGLE_SCORE.build(HOME, AWAY, 1, 1, null, List.of(), false), "empates");
        rejects(() -> ResultFormat.SINGLE_SCORE.build(HOME, AWAY, null, null, Forfeit.HOME_WINS, List.of(), true),
                "incomparecencia");
        assertThat(ResultFormat.SINGLE_SCORE.build(HOME, AWAY, 1, 1, null, List.of(), true).forfeit())
                .isEqualTo(Forfeit.NONE);
    }
}
