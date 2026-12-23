package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.application.port.FieldAvailabilityPort;
import com.orchedule.scheduling.application.port.FieldScheduleSlot;
import com.orchedule.scheduling.application.port.FieldSchedulingContext;
import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.partial.PlanningData.Options;
import com.orchedule.scheduling.planning.partial.PlanningData.Round;
import com.orchedule.testsupport.AbstractPostgresIntegrationTest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.DayOfWeek;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/** The relaxed list keeps the hard constraints but ignores preferences, so every game can be scheduled. */
class PartialSlotResolverRelaxedIntegrationTest extends AbstractPostgresIntegrationTest {

    private static final LocalDate START = LocalDate.of(2035, 1, 1);
    private static final Clock CLOCK = Clock.fixed(Instant.parse("2034-12-01T00:00:00Z"), ZoneOffset.UTC);
    private static final Instant WEDNESDAY_19 = Instant.parse("2035-01-03T18:00:00Z");

    private UUID competition;
    private UUID season;
    private UUID field;
    private UUID teamA;

    @BeforeEach
    void createScenario() {
        competition = data.competition();
        season = data.season(competition, START, START.plusMonths(6));
        data.plan(season);
        field = data.field(data.venue());
        teamA = data.fullyAvailableTeam(competition, "A");
    }

    /** A team that only accepts Tuesdays: Wednesday is excluded. */
    private UUID tuesdayOnlyTeam() {
        UUID team = data.team("R", true);
        data.preference(team, competition, "WEDNESDAY", null);
        data.dayPreference(team, competition, DayOfWeek.TUESDAY, "FIRST");
        data.dayPreference(team, competition, DayOfWeek.WEDNESDAY, "FIRST");
        data.hourPreference(team, competition, "19:00", "FIRST");
        data.hourPreference(team, competition, "20:00", "FIRST");
        return team;
    }

    @Test
    void aSlotThatNoPreferenceAllowsIsStillOfferedAsAFallback() {
        UUID restricted = tuesdayOnlyTeam();
        UUID round = data.round(season, 1, 1, "UNSCHEDULED");
        UUID game = data.game(round, teamA, restricted);

        Options options = resolve(1, List.of(new FieldScheduleSlot(field, DayOfWeek.WEDNESDAY, LocalTime.of(19, 0))));

        assertThat(options.candidates().get(game)).isEmpty();
        assertThat(options.counts().get(game).compatible()).isZero();
        assertThat(options.relaxed().get(game)).hasSize(1);
        assertThat(options.relaxed().get(game).getFirst().at()).isEqualTo(WEDNESDAY_19);
        assertThat(options.relaxed().get(game).getFirst().penalty()).isGreaterThanOrEqualTo(PartialSlotResolver.OUTSIDE_COST);
        assertThat(options.issues().get(game)).isNull();
    }

    @Test
    void theFallbackStillRespectsBlocks() {
        UUID restricted = tuesdayOnlyTeam();
        UUID round = data.round(season, 1, 1, "UNSCHEDULED");
        UUID game = data.game(round, teamA, restricted);
        data.blockRule("TEAM", teamA, Instant.parse("2035-01-03T17:30:00Z"),
                Instant.parse("2035-01-03T18:30:00Z"), "BLOCKED", true);

        Options options = resolve(1, List.of(new FieldScheduleSlot(field, DayOfWeek.WEDNESDAY, LocalTime.of(19, 0))));

        assertThat(options.relaxed().get(game)).isEmpty();
        assertThat(options.issues().get(game).code()).isEqualTo("RESOURCE_CONFLICT");
    }

    @Test
    void aTeamWithoutPreferencesIsNeverLeftOut() {
        UUID withoutPreferences = data.team("N", true);
        UUID round = data.round(season, 1, 1, "UNSCHEDULED");
        UUID game = data.game(round, teamA, withoutPreferences);

        Options options = resolve(1, List.of(
                new FieldScheduleSlot(field, DayOfWeek.TUESDAY, LocalTime.of(19, 0)),
                new FieldScheduleSlot(field, DayOfWeek.WEDNESDAY, LocalTime.of(19, 0))));

        assertThat(options.candidates().get(game)).isEmpty();
        assertThat(options.relaxed().get(game)).hasSize(2);
    }

    private Options resolve(int roundNumber, List<FieldScheduleSlot> slots) {
        return tx.execute(status -> {
            PartialPlanningRepository repo = new PartialPlanningRepository(db);
            SeasonContextPort seasons = new SeasonContextPort() {
                @Override
                public UUID getCompetitionIdForSeason(UUID seasonId) {
                    return competition;
                }

                @Override
                public void assertSeasonIsSchedulable(UUID seasonId) {
                    // The test season always accepts planning.
                }
            };
            FieldAvailabilityPort fields = (competitionId, seasonId, week) -> new FieldSchedulingContext(slots);
            PartialSlotResolver resolver = new PartialSlotResolver(repo, seasons, fields, CLOCK);

            Round round = repo.round(season, roundNumber);
            return resolver.resolve(round, repo.games(round));
        });
    }
}
