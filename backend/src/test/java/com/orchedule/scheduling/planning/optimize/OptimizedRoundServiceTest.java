package com.orchedule.scheduling.planning.optimize;

import com.orchedule.scheduling.application.port.SeasonContextPort;
import com.orchedule.scheduling.planning.partial.GameAssignmentService;
import com.orchedule.scheduling.planning.partial.PartialPlanningRepository;
import com.orchedule.scheduling.planning.partial.PartialSlotResolver;
import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

class OptimizedRoundServiceTest {

    private final PartialPlanningRepository repo = mock(PartialPlanningRepository.class);
    private final SeasonCalendarGenerator generator = mock(SeasonCalendarGenerator.class);
    private final UUID season = UUID.randomUUID();
    private final OptimizedRoundService service = new OptimizedRoundService(
            repo, mock(PartialSlotResolver.class), mock(SeasonContextPort.class),
            mock(GameAssignmentService.class), generator, 1000, 1000L);

    @Test
    void schedulingARoundIsHandledByTheOptimizer() {
        when(generator.generateRound(season, 3, "schedule", 7L)).thenReturn(true);

        service.execute(season, 3, "schedule", 7L);

        verifyNoInteractions(repo);
    }

    @Test
    void theRoundPlannerIsUsedWhenTheOptimizerDoesNotHandleTheRound() {
        when(generator.generateRound(season, 3, "regenerate", 7L)).thenReturn(false);

        assertThrows(RuntimeException.class, () -> service.execute(season, 3, "regenerate", 7L));

        verify(repo).lock(season);
    }

    @Test
    void confirmingARoundNeverGoesThroughTheOptimizer() {
        assertThrows(RuntimeException.class, () -> service.execute(season, 3, "confirm", 7L));

        verifyNoInteractions(generator);
    }
}
