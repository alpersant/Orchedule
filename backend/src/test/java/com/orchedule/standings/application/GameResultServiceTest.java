package com.orchedule.standings.application;

import com.orchedule.standings.domain.Forfeit;
import com.orchedule.standings.domain.GameContext;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.GameResultRepository;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.ResultFormat;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.standings.domain.StoredResult;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class GameResultServiceTest {

    private static final Instant NOW = Instant.parse("2027-03-10T20:00:00Z");
    private static final Instant STARTED = Instant.parse("2027-03-10T18:00:00Z");

    private final UUID gameId = UUID.randomUUID();
    private final UUID competition = UUID.randomUUID();
    private final UUID home = UUID.randomUUID();
    private final UUID away = UUID.randomUUID();

    private final GameResultRepository results = mock(GameResultRepository.class);
    private final SportProfileRepository profiles = mock(SportProfileRepository.class);
    private final GameResultService service =
            new GameResultService(results, profiles, Clock.fixed(NOW, ZoneOffset.UTC));

    private final SportProfile football = new SportProfile(UUID.randomUUID(), "Fútbol", true, "Goles",
            new ScoringRules(3, 1, 0, true, List.of()));
    private final SportProfile padel = new SportProfile(UUID.randomUUID(), "Pádel", true, "Sets",
            new ScoringRules(3, 0, 0, false, List.of()), new ResultFormat(true, 2));

    private GameContext game(boolean confirmed, Instant scheduledAt) {
        return new GameContext(gameId, UUID.randomUUID(), competition, home, away, confirmed, scheduledAt);
    }

    private StoredResult stored(int homeScore, int awayScore) {
        return new StoredResult(new GameResult(home, away, homeScore, awayScore), 3, "user", NOW);
    }

    private static void assertStatus(Throwable error, HttpStatus status) {
        assertThat(error).isInstanceOfSatisfying(ResponseStatusException.class,
                e -> assertThat(e.getStatusCode()).isEqualTo(status));
    }

    private static GameResultService.Command score(int homeScore, int awayScore) {
        return new GameResultService.Command(homeScore, awayScore, null, List.of());
    }

    @Test
    void recordsTheScoreOfAConfirmedGameThatWasPlayed() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(football));
        when(results.find(gameId)).thenReturn(Optional.empty(), Optional.of(stored(2, 1)));

        StoredResult saved = service.record(gameId, score(2, 1));

        ArgumentCaptor<GameResult> captor = ArgumentCaptor.forClass(GameResult.class);
        verify(results).insert(eq(gameId), captor.capture(), anyString());
        assertThat(captor.getValue().homeScore()).isEqualTo(2);
        assertThat(captor.getValue().awayScore()).isEqualTo(1);
        assertThat(captor.getValue().home()).isEqualTo(home);
        assertThat(saved.version()).isEqualTo(3);
    }

    @Test
    void rejectsAGameThatIsNotConfirmedOrHasNotBeenPlayed() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(false, STARTED)));
        assertThatThrownBy(() -> service.record(gameId, score(1, 0)))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));

        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, NOW.plusSeconds(60))));
        assertThatThrownBy(() -> service.record(gameId, score(1, 0)))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));

        verify(results, never()).insert(any(), any(), anyString());
    }

    @Test
    void rejectsAnUnknownGameAndACompetitionWithoutProfile() {
        when(results.findGame(gameId)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.record(gameId, score(1, 0)))
                .satisfies(error -> assertStatus(error, HttpStatus.NOT_FOUND));

        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.record(gameId, score(1, 0)))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
    }

    @Test
    void aSecondResultIsRejectedBecauseItMustBeCorrected() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(football));
        when(results.find(gameId)).thenReturn(Optional.of(stored(2, 1)));

        assertThatThrownBy(() -> service.record(gameId, score(3, 0)))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        verify(results, never()).insert(any(), any(), anyString());
    }

    @Test
    void aRacketResultIsReadFromTheSets() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(padel));
        when(results.find(gameId)).thenReturn(Optional.empty(), Optional.of(stored(2, 1)));

        service.record(gameId, new GameResultService.Command(null, null, Forfeit.NONE,
                List.of(new PartScore(6, 4), new PartScore(3, 6), new PartScore(7, 5))));

        ArgumentCaptor<GameResult> captor = ArgumentCaptor.forClass(GameResult.class);
        verify(results).insert(eq(gameId), captor.capture(), anyString());
        assertThat(captor.getValue().homeScore()).isEqualTo(2);
        assertThat(captor.getValue().awayScore()).isEqualTo(1);
        assertThat(captor.getValue().parts()).hasSize(3);
    }

    @Test
    void anInvalidResultIsABadRequestWithTheReason() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(padel));

        assertThatThrownBy(() -> service.record(gameId, new GameResultService.Command(null, null, null,
                List.of(new PartScore(6, 1), new PartScore(3, 6)))))
                .satisfies(error -> assertStatus(error, HttpStatus.BAD_REQUEST))
                .hasMessageContaining("no está terminado");
    }

    @Test
    void aCorrectionNeedsTheCurrentVersion() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(profiles.findForCompetition(competition)).thenReturn(Optional.of(football));
        when(results.find(gameId)).thenReturn(Optional.of(stored(2, 1)));
        when(results.update(eq(gameId), any(), eq(2L), anyString())).thenReturn(false);
        when(results.update(eq(gameId), any(), eq(3L), anyString())).thenReturn(true);

        assertThatThrownBy(() -> service.correct(gameId, 2, score(2, 2)))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        assertThat(service.correct(gameId, 3, score(2, 2)).version()).isEqualTo(3);
    }

    @Test
    void removingNeedsAnExistingResultAndTheCurrentVersion() {
        when(results.findGame(gameId)).thenReturn(Optional.of(game(true, STARTED)));
        when(results.find(gameId)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.remove(gameId, 3))
                .satisfies(error -> assertStatus(error, HttpStatus.NOT_FOUND));

        when(results.find(gameId)).thenReturn(Optional.of(stored(2, 1)));
        when(results.delete(gameId, 2)).thenReturn(false);
        when(results.delete(gameId, 3)).thenReturn(true);
        assertThatThrownBy(() -> service.remove(gameId, 2))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        service.remove(gameId, 3);

        verify(results).delete(gameId, 3);
    }
}
