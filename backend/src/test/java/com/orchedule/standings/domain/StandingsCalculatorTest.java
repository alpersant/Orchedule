package com.orchedule.standings.domain;

import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class StandingsCalculatorTest {

    private static final UUID A = id("A");
    private static final UUID B = id("B");
    private static final UUID C = id("C");
    private static final UUID D = id("D");
    private static final UUID E = id("E");

    private static UUID id(String name) {
        return UUID.nameUUIDFromBytes(name.getBytes());
    }

    private static List<Participant> teams(UUID... ids) {
        return java.util.Arrays.stream(ids).map(id -> new Participant(id, name(id))).toList();
    }

    private static String name(UUID id) {
        for (String letter : List.of("A", "B", "C", "D", "E")) {
            if (id(letter).equals(id)) {
                return "Equipo " + letter;
            }
        }
        return "?";
    }

    private static ScoringRules points3(TieBreaker... breakers) {
        return new ScoringRules(3, 1, 0, true, List.of(breakers));
    }

    private static List<UUID> order(List<Standing> table) {
        return table.stream().map(Standing::teamId).toList();
    }

    @Test
    void ordersByPointsThenByTheNextCriterion() {
        var table = StandingsCalculator.calculate(
                points3(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.SCORE_DIFFERENCE),
                teams(A, B, C),
                List.of(new GameResult(A, B, 2, 0), new GameResult(A, C, 1, 1), new GameResult(B, C, 0, 3)));

        assertThat(order(table)).containsExactly(C, A, B);
        assertThat(table).extracting(Standing::rank).containsExactly(1, 2, 3);
        assertThat(table.get(0).points()).isEqualTo(4);
        assertThat(table.get(0).scoreFor()).isEqualTo(4);
        assertThat(table.get(0).scoreAgainst()).isEqualTo(1);
        assertThat(table.get(0).scoreDifference()).isEqualTo(3);
        assertThat(table.get(1).wins()).isEqualTo(1);
        assertThat(table.get(1).draws()).isEqualTo(1);
        assertThat(table.get(2).losses()).isEqualTo(2);
    }

    @Test
    void teamsWithoutGamesAppearWithZeros() {
        var table = StandingsCalculator.calculate(points3(), teams(B, A), List.of());

        assertThat(table).extracting(Standing::played).containsExactly(0, 0);
        assertThat(order(table)).containsExactly(A, B);
        assertThat(table).allMatch(Standing::tied);
    }

    @Test
    void theOrderOfTheCriteriaChangesTheTable() {
        var games = List.of(
                new GameResult(A, B, 1, 0),
                new GameResult(A, D, 0, 1),
                new GameResult(B, E, 5, 0),
                new GameResult(D, E, 0, 0));

        var headToHeadFirst = StandingsCalculator.calculate(
                points3(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.SCORE_DIFFERENCE), teams(A, B, D, E), games);
        var differenceFirst = StandingsCalculator.calculate(
                points3(TieBreaker.SCORE_DIFFERENCE, TieBreaker.HEAD_TO_HEAD_POINTS), teams(A, B, D, E), games);

        assertThat(order(headToHeadFirst)).containsExactly(D, A, B, E);
        assertThat(order(differenceFirst)).containsExactly(D, B, A, E);
    }

    @Test
    void headToHeadLooksOnlyAtTheGamesBetweenTheTiedTeams() {
        var games = List.of(
                new GameResult(A, B, 1, 0),
                new GameResult(B, C, 1, 1),
                new GameResult(C, A, 1, 0),
                new GameResult(A, D, 1, 1),
                new GameResult(B, D, 1, 0),
                new GameResult(C, D, 0, 1),
                new GameResult(D, E, 2, 0));

        var table = StandingsCalculator.calculate(points3(TieBreaker.HEAD_TO_HEAD_POINTS), teams(A, B, C, D, E), games);

        assertThat(order(table)).containsExactly(D, C, A, B, E);
        assertThat(table).extracting(Standing::rank).containsExactly(1, 2, 3, 4, 5);
        assertThat(table).noneMatch(Standing::tied);
    }

    @Test
    void teamsThatNothingSeparatesShareTheRankInAlphabeticalOrder() {
        var table = StandingsCalculator.calculate(
                points3(TieBreaker.HEAD_TO_HEAD_POINTS),
                teams(C, A, B),
                List.of(new GameResult(A, B, 1, 0), new GameResult(B, C, 1, 0), new GameResult(C, A, 1, 0)));

        assertThat(order(table)).containsExactly(A, B, C);
        assertThat(table).extracting(Standing::rank).containsExactly(1, 1, 1);
        assertThat(table).allMatch(Standing::tied);
    }

    @Test
    void aWalkoverGivesTheWinToTheNamedTeamWhateverTheScore() {
        var table = StandingsCalculator.calculate(
                points3(),
                teams(A, B),
                List.of(new GameResult(A, B, 0, 0, Forfeit.HOME_WINS)));

        assertThat(order(table)).containsExactly(A, B);
        assertThat(table.get(0).points()).isEqualTo(3);
        assertThat(table.get(0).wins()).isEqualTo(1);
        assertThat(table.get(1).losses()).isEqualTo(1);
        assertThat(table).extracting(Standing::played).containsExactly(1, 1);
    }

    @Test
    void aLossCanScorePointsInASportWithoutDraws() {
        var rules = new ScoringRules(2, 0, 1, false, List.of(TieBreaker.SCORE_DIFFERENCE));

        var table = StandingsCalculator.calculate(rules, teams(A, B), List.of(new GameResult(A, B, 80, 70)));

        assertThat(table.get(0).points()).isEqualTo(2);
        assertThat(table.get(1).points()).isEqualTo(1);
    }

    @Test
    void aCompetitionWithoutDrawsRejectsEqualScores() {
        var rules = new ScoringRules(2, 0, 1, false, List.of());

        assertThatThrownBy(() -> StandingsCalculator.calculate(rules, teams(A, B), List.of(new GameResult(A, B, 1, 1))))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("empates");
    }

    @Test
    void aResultOfATeamThatDoesNotTakePartIsRejected() {
        assertThatThrownBy(() -> StandingsCalculator.calculate(points3(), teams(A, B), List.of(new GameResult(A, C, 1, 0))))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("no participa");
    }

    private static Standing row(List<Standing> table, UUID id) {
        return table.stream().filter(standing -> standing.teamId().equals(id)).findFirst().orElseThrow();
    }

    @Test
    void headToHeadScoreDifferenceComesBeforeTheOverallDifference() {
        var games = List.of(
                new GameResult(A, B, 2, 0),
                new GameResult(B, A, 1, 0),
                new GameResult(B, C, 6, 0),
                new GameResult(A, C, 1, 0));
        var participants = teams(A, B, C);

        var directFirst = StandingsCalculator.calculate(
                points3(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.HEAD_TO_HEAD_SCORE_DIFFERENCE,
                        TieBreaker.SCORE_DIFFERENCE, TieBreaker.SCORE_FOR), participants, games);
        var overallOnly = StandingsCalculator.calculate(
                points3(TieBreaker.SCORE_DIFFERENCE), participants, games);

        assertThat(order(directFirst)).containsExactly(A, B, C);
        assertThat(order(overallOnly)).containsExactly(B, A, C);
    }

    @Test
    void headToHeadScoredBreaksATieThatTheDifferencesLeaveOpen() {
        var rules = new ScoringRules(2, 0, 1, false,
                List.of(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.HEAD_TO_HEAD_SCORE_DIFFERENCE,
                        TieBreaker.HEAD_TO_HEAD_SCORE_FOR));

        var table = StandingsCalculator.calculate(rules, teams(A, B, C),
                List.of(new GameResult(A, B, 10, 8), new GameResult(B, C, 9, 7), new GameResult(C, A, 12, 10)));

        assertThat(order(table)).containsExactly(A, C, B);
        assertThat(table).noneMatch(Standing::tied);
    }

    @Test
    void losingByWalkoverCanScoreLessThanLosingAGame() {
        var rules = new ScoringRules(2, 0, 1, 0, false, List.of());

        var table = StandingsCalculator.calculate(rules, teams(A, B, C),
                List.of(new GameResult(A, B, 20, 0, Forfeit.HOME_WINS), new GameResult(A, C, 80, 70)));

        assertThat(row(table, A).points()).isEqualTo(4);
        assertThat(row(table, B).points()).isEqualTo(0);
        assertThat(row(table, C).points()).isEqualTo(1);
        assertThat(row(table, B).scoreAgainst()).isEqualTo(20);
    }

    @Test
    void gamesDecideATieThatTheSetsLeaveOpen() {
        var rules = new ScoringRules(3, 0, 0, false,
                List.of(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.SCORE_DIFFERENCE, TieBreaker.PART_DIFFERENCE,
                        TieBreaker.PART_FOR));

        var table = StandingsCalculator.calculate(rules, teams(A, B, C), List.of(
                new GameResult(A, C, 2, 0, Forfeit.NONE, List.of(new PartScore(6, 0), new PartScore(6, 0))),
                new GameResult(B, C, 2, 0, Forfeit.NONE, List.of(new PartScore(6, 4), new PartScore(6, 4)))));

        assertThat(order(table)).containsExactly(A, B, C);
        assertThat(table).noneMatch(Standing::tied);
    }

    @Test
    void gamesScoredBreakATieInTheGameDifference() {
        var rules = new ScoringRules(3, 0, 0, false,
                List.of(TieBreaker.SCORE_DIFFERENCE, TieBreaker.PART_DIFFERENCE, TieBreaker.PART_FOR));

        var table = StandingsCalculator.calculate(rules, teams(A, B, C), List.of(
                new GameResult(A, C, 2, 0, Forfeit.NONE, List.of(new PartScore(6, 4), new PartScore(6, 4))),
                new GameResult(B, C, 2, 0, Forfeit.NONE, List.of(new PartScore(7, 5), new PartScore(7, 5)))));

        assertThat(order(table)).containsExactly(B, A, C);
    }
}
