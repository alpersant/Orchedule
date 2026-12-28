package com.orchedule.team.domain;

import com.orchedule.competition.domain.CompetitionHour;
import org.junit.jupiter.api.Test;

import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;

import static org.assertj.core.api.Assertions.assertThat;

class MatchHourTest {

    @Test
    void coversEveryHourFromNineToTen() {
        assertThat(MatchHour.values()).hasSize(14);
        assertThat(MatchHour.values()[0].toLocalTime()).isEqualTo(LocalTime.of(9, 0));
        assertThat(MatchHour.values()[13].toLocalTime()).isEqualTo(LocalTime.of(22, 0));
    }

    @Test
    void hoursAreInChronologicalOrderOneHourApart() {
        MatchHour[] hours = MatchHour.values();
        for (int i = 1; i < hours.length; i++) {
            assertThat(hours[i].toLocalTime()).isEqualTo(hours[i - 1].toLocalTime().plusHours(1));
        }
    }

    @Test
    void everyCompetitionHourHasTheSameMatchHourAndLabel() {
        DateTimeFormatter label = DateTimeFormatter.ofPattern("HH:mm");
        assertThat(CompetitionHour.values()).hasSameSizeAs(MatchHour.values());
        Arrays.stream(CompetitionHour.values()).forEach(competitionHour -> {
            MatchHour matchHour = MatchHour.valueOf(competitionHour.name() + "_00");
            assertThat(matchHour.toLocalTime().format(label)).isEqualTo(competitionHour.getLabel());
        });
    }
}
