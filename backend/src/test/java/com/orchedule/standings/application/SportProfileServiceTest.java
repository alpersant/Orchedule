package com.orchedule.standings.application;

import com.orchedule.standings.domain.ResultFormat;
import com.orchedule.standings.domain.ScoringRules;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.standings.domain.TieBreaker;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class SportProfileServiceTest {

    private static final ScoringRules RULES = new ScoringRules(3, 1, 0, true, List.of(TieBreaker.SCORE_DIFFERENCE));

    private final SportProfileRepository repository = mock(SportProfileRepository.class);
    private final SportProfileService service = new SportProfileService(repository);

    private static SportProfile profile(UUID id, boolean preset) {
        return new SportProfile(id, "Liga", preset, "Goles", RULES);
    }

    private static void assertStatus(Throwable error, HttpStatus status) {
        assertThat(error).isInstanceOfSatisfying(ResponseStatusException.class,
                e -> assertThat(e.getStatusCode()).isEqualTo(status));
    }

    @Test
    void createsACustomProfileWithATrimmedNameAndTheDefaultLabel() {
        when(repository.existsByName("Mi liga", null)).thenReturn(false);

        SportProfile created = service.create("  Mi liga ", " ", RULES);

        assertThat(created.name()).isEqualTo("Mi liga");
        assertThat(created.preset()).isFalse();
        assertThat(created.scoreLabel()).isEqualTo("Puntos");
        verify(repository).insert(created);
    }

    @Test
    void rejectsADuplicatedName() {
        when(repository.existsByName("Mi liga", null)).thenReturn(true);

        assertThatThrownBy(() -> service.create("Mi liga", "Goles", RULES))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        verify(repository, never()).insert(any());
    }

    @Test
    void aPresetCannotBeEditedNorDeleted() {
        UUID id = UUID.randomUUID();
        when(repository.findById(id)).thenReturn(Optional.of(profile(id, true)));

        assertThatThrownBy(() -> service.update(id, "Otro", "Goles", RULES))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        assertThatThrownBy(() -> service.delete(id))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        verify(repository, never()).update(any());
        verify(repository, never()).delete(any());
    }

    @Test
    void aProfileInUseCannotBeDeletedButAFreeOneCan() {
        UUID used = UUID.randomUUID();
        UUID free = UUID.randomUUID();
        when(repository.findById(used)).thenReturn(Optional.of(profile(used, false)));
        when(repository.findById(free)).thenReturn(Optional.of(profile(free, false)));
        when(repository.inUse(used)).thenReturn(true);

        assertThatThrownBy(() -> service.delete(used))
                .satisfies(error -> assertStatus(error, HttpStatus.CONFLICT));
        service.delete(free);

        verify(repository, never()).delete(used);
        verify(repository).delete(free);
    }

    @Test
    void assigningNeedsAnExistingCompetitionAndProfile() {
        UUID competition = UUID.randomUUID();
        UUID id = UUID.randomUUID();

        when(repository.competitionExists(competition)).thenReturn(false);
        assertThatThrownBy(() -> service.assign(competition, id))
                .satisfies(error -> assertStatus(error, HttpStatus.NOT_FOUND));

        when(repository.competitionExists(competition)).thenReturn(true);
        when(repository.findById(id)).thenReturn(Optional.empty());
        assertThatThrownBy(() -> service.assign(competition, id))
                .satisfies(error -> assertStatus(error, HttpStatus.NOT_FOUND));

        when(repository.findById(id)).thenReturn(Optional.of(profile(id, true)));
        assertThat(service.assign(competition, id).id()).isEqualTo(id);
        verify(repository).assign(competition, id);
    }

    @Test
    void updatesACustomProfileKeepingItsId() {
        UUID id = UUID.randomUUID();
        when(repository.findById(id)).thenReturn(Optional.of(profile(id, false)));
        when(repository.existsByName("Nueva", id)).thenReturn(false);

        SportProfile updated = service.update(id, "Nueva", "Sets", RULES);

        assertThat(updated.id()).isEqualTo(id);
        assertThat(updated.scoreLabel()).isEqualTo("Sets");
        verify(repository).update(updated);
        verify(repository, never()).existsByName(any(), isNull());
    }

    @Test
    void keepsTheResultFormatOfACustomProfile() {
        when(repository.existsByName("Mi pádel", null)).thenReturn(false);

        SportProfile created = service.create("Mi pádel", "Sets", RULES, new ResultFormat(true, 3));

        assertThat(created.format().scoreFromParts()).isTrue();
        assertThat(created.format().partsToWin()).isEqualTo(3);
        verify(repository).insert(created);
    }
}
