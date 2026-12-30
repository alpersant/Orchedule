package com.orchedule.standings.application;

import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.Participant;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.standings.domain.StandingsDataRepository;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class StandingsServiceTest {

    private final UUID season = UUID.randomUUID();
    private final UUID competition = UUID.randomUUID();
    private final UUID a = UUID.randomUUID();
    private final UUID b = UUID.randomUUID();
    private final UUID c = UUID.randomUUID();

    private final StandingsDataRepository data = mock(StandingsDataRepository.class);
    private final SportProfileRepository profiles = mock(SportProfileRepository.class);
    private final StandingsService service = new StandingsService(data, profiles);

    private static SportProfile profile(boolean allowDraws) {
        return new SportProfile(UUID.randomUUID(), "Fútbol", true, "Goles",
                new ScoringRules(3, 1, 0, allowDraws, List.of()));
    }

    private static void assertStatus(Throwable error, HttpStatus status) {
        assertThat(error).isInstanceOfSatisfying(ResponseStatusException.class,
                e -> assertThat(e.getStatusCode()).isEqualTo(status));
    }

    @Test
    void buildsTheTableFromTheProfileTheTeamsAndTheResults() {
        when(data.competitionOf(season)).thenReturn(Optional.of(competition));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(profile(true)));
        when(data.participants(season)).thenReturn(
                List.of(new Participant(a, "A"), new Participant(b, "B"), new Participant(c, "C")));
        when(data.results(season)).thenReturn(List.of(new GameResult(a, b, 2, 0)));
        when(data.counts(season)).thenReturn(new StandingsDataRepository.GameCounts(3, 1));

        var view = service.read(season);

        assertThat(view.rows()).extracting(row -> row.teamId()).startsWith(a);
        assertThat(view.rows().getFirst().points()).isEqualTo(3);
        assertThat(view.rows()).hasSize(3);
        assertThat(view.gamesTotal()).isEqualTo(3);
        assertThat(view.gamesWithResult()).isEqualTo(1);
        assertThat(view.profile().name()).isEqualTo("Fútbol");
    }

    @Test
    void anUnknownSeasonIsNotFound() {
        when(data.competitionOf(season)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.read(season)).satisfies(error -> assertStatus(error, HttpStatus.NOT_FOUND));
    }

    @Test
    void aCompetitionWithoutProfileCannotShowATable() {
        when(data.competitionOf(season)).thenReturn(Optional.of(competition));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.empty());

        assertThatThrownBy(() -> service.read(season)).satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
    }

    @Test
    void aResultThatBreaksTheRulesIsAConflictWithTheReason() {
        when(data.competitionOf(season)).thenReturn(Optional.of(competition));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(profile(false)));
        when(data.participants(season)).thenReturn(List.of(new Participant(a, "A"), new Participant(b, "B")));
        when(data.results(season)).thenReturn(List.of(new GameResult(a, b, 1, 1)));

        assertThatThrownBy(() -> service.read(season))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT))
                .hasMessageContaining("no admite empates");
    }
}
