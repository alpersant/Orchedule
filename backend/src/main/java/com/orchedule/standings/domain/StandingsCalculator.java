package com.orchedule.standings.domain;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;

/**
 * Builds the table of a competition from its results and its scoring rules. It is a pure calculation:
 * it reads nothing and changes nothing, so the same results always give the same table.
 */
public final class StandingsCalculator {

    private enum Side { HOME, AWAY, DRAW }

    private enum Metric { POINTS, SCORE_DIFFERENCE, SCORE_FOR }

    private interface Criterion {
        int of(Stats team, List<Stats> tied);
    }

    private static final class Stats {
        final UUID id;
        final String name;
        int played;
        int wins;
        int draws;
        int losses;
        int scoreFor;
        int scoreAgainst;
        int points;
        int partFor;
        int partAgainst;

        Stats(Participant participant) {
            this.id = participant.id();
            this.name = participant.name();
        }
    }

    private final ScoringRules rules;
    private final List<GameResult> results;

    private StandingsCalculator(ScoringRules rules, List<GameResult> results) {
        this.rules = rules;
        this.results = results;
    }

    public static List<Standing> calculate(ScoringRules rules, List<Participant> participants,
                                           List<GameResult> results) {
        return new StandingsCalculator(rules, List.copyOf(results)).run(participants);
    }

    private List<Standing> run(List<Participant> participants) {
        Map<UUID, Stats> stats = new LinkedHashMap<>();
        for (Participant participant : participants) {
            if (stats.putIfAbsent(participant.id(), new Stats(participant)) != null) {
                throw new IllegalArgumentException("Un equipo aparece repetido en la clasificación.");
            }
        }

        for (GameResult result : results) {
            Stats home = stats.get(result.home());
            Stats away = stats.get(result.away());
            if (home == null || away == null) {
                throw new IllegalArgumentException("Hay un resultado de un equipo que no participa.");
            }
            Side side = outcome(result);
            apply(home, result.homeScore(), result.awayScore(), points(result, side, true), side, true);
            apply(away, result.awayScore(), result.homeScore(), points(result, side, false), side, false);
            for (PartScore part : result.parts()) {
                home.partFor += part.home();
                home.partAgainst += part.away();
                away.partFor += part.away();
                away.partAgainst += part.home();
            }
        }

        List<Criterion> criteria = new ArrayList<>();
        criteria.add((team, tied) -> team.points);
        for (TieBreaker breaker : rules.tieBreakers()) {
            criteria.add(criterion(breaker));
        }

        List<List<Stats>> buckets = resolve(new ArrayList<>(stats.values()), criteria);

        List<Standing> table = new ArrayList<>();
        int placed = 0;
        for (List<Stats> bucket : buckets) {
            for (Stats team : bucket) {
                table.add(new Standing(placed + 1, bucket.size() > 1, team.id, team.name, team.played, team.wins,
                        team.draws, team.losses, team.scoreFor, team.scoreAgainst, team.points));
            }
            placed += bucket.size();
        }
        return table;
    }

    /** Orders the teams criterion by criterion. Each returned group holds teams that no criterion separated. */
    private List<List<Stats>> resolve(List<Stats> group, List<Criterion> criteria) {
        if (group.size() == 1) {
            return List.of(group);
        }
        if (criteria.isEmpty()) {
            List<Stats> byName = new ArrayList<>(group);
            byName.sort(Comparator.comparing((Stats team) -> team.name, String.CASE_INSENSITIVE_ORDER)
                    .thenComparing(team -> team.id));
            return List.of(byName);
        }

        Criterion first = criteria.get(0);
        List<Criterion> rest = criteria.subList(1, criteria.size());

        Map<Integer, List<Stats>> byKey = new TreeMap<>(Comparator.reverseOrder());
        for (Stats team : group) {
            byKey.computeIfAbsent(first.of(team, group), key -> new ArrayList<>()).add(team);
        }

        List<List<Stats>> ordered = new ArrayList<>();
        for (List<Stats> sameKey : byKey.values()) {
            ordered.addAll(resolve(sameKey, rest));
        }
        return ordered;
    }

    private Criterion criterion(TieBreaker breaker) {
        return switch (breaker) {
            case WINS -> (team, tied) -> team.wins;
            case SCORE_DIFFERENCE -> (team, tied) -> team.scoreFor - team.scoreAgainst;
            case SCORE_FOR -> (team, tied) -> team.scoreFor;
            case PART_DIFFERENCE -> (team, tied) -> team.partFor - team.partAgainst;
            case PART_FOR -> (team, tied) -> team.partFor;
            case HEAD_TO_HEAD_POINTS -> (team, tied) -> headToHead(team, tied, Metric.POINTS);
            case HEAD_TO_HEAD_SCORE_DIFFERENCE -> (team, tied) -> headToHead(team, tied, Metric.SCORE_DIFFERENCE);
            case HEAD_TO_HEAD_SCORE_FOR -> (team, tied) -> headToHead(team, tied, Metric.SCORE_FOR);
        };
    }

    /** What a team achieved in the games played only between the teams of the group. */
    private int headToHead(Stats team, List<Stats> tied, Metric metric) {
        Set<UUID> members = new HashSet<>();
        tied.forEach(member -> members.add(member.id));

        int total = 0;
        for (GameResult result : results) {
            boolean isHome = result.home().equals(team.id);
            boolean isAway = result.away().equals(team.id);
            if ((isHome || isAway) && members.contains(result.home()) && members.contains(result.away())) {
                int scored = isHome ? result.homeScore() : result.awayScore();
                int conceded = isHome ? result.awayScore() : result.homeScore();
                total += switch (metric) {
                    case POINTS -> points(result, outcome(result), isHome);
                    case SCORE_DIFFERENCE -> scored - conceded;
                    case SCORE_FOR -> scored;
                };
            }
        }
        return total;
    }

    private Side outcome(GameResult result) {
        switch (result.forfeit()) {
            case HOME_WINS:
                return Side.HOME;
            case AWAY_WINS:
                return Side.AWAY;
            default:
                break;
        }
        if (result.homeScore() > result.awayScore()) {
            return Side.HOME;
        }
        if (result.homeScore() < result.awayScore()) {
            return Side.AWAY;
        }
        if (!rules.allowDraws()) {
            throw new IllegalArgumentException("Esta competición no admite empates.");
        }
        return Side.DRAW;
    }

    private int points(GameResult result, Side side, boolean forHome) {
        if (side == Side.DRAW) {
            return rules.drawPoints();
        }
        boolean won = (side == Side.HOME) == forHome;
        if (won) {
            return rules.winPoints();
        }
        return result.forfeit() == Forfeit.NONE ? rules.lossPoints() : rules.forfeitLossPoints();
    }

    private static void apply(Stats team, int scored, int conceded, int points, Side side, boolean isHome) {
        team.played++;
        team.scoreFor += scored;
        team.scoreAgainst += conceded;
        team.points += points;
        if (side == Side.DRAW) {
            team.draws++;
        } else if ((side == Side.HOME) == isHome) {
            team.wins++;
        } else {
            team.losses++;
        }
    }
}
