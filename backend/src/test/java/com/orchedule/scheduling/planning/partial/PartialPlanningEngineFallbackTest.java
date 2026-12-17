package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.planning.partial.PartialPlanningEngine.Game;
import com.orchedule.scheduling.planning.partial.PartialPlanningEngine.Slot;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class PartialPlanningEngineFallbackTest {

    private static final Instant NOON = Instant.parse("2035-01-02T12:00:00Z");

    private final PartialPlanningEngine engine = new PartialPlanningEngine();
    private final UUID field1 = UUID.randomUUID();
    private final UUID field2 = UUID.randomUUID();
    private final Game gameA = new Game(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID());
    private final Game gameB = new Game(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID());

    private PartialPlanningEngine.Result solve(Map<UUID, List<Slot>> strict, Map<UUID, List<Slot>> relaxed) {
        return engine.solveWithFallback(List.of(gameA, gameB), strict, relaxed, Map.of(), 60, 10_000, 1_000_000_000L);
    }

    @Test
    void aGameWithoutAnyStrictSlotGetsTheFairestRelaxedOne() {
        Slot strictForA = new Slot(field1, NOON, 0);

        var result = solve(
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of()),
                Map.of(gameA.id(), List.of(strictForA),
                        gameB.id(), List.of(
                                new Slot(field1, NOON, 200),
                                new Slot(field2, NOON, 300),
                                new Slot(field2, NOON.plusSeconds(7200), 150))));

        assertTrue(result.pending().isEmpty());
        assertEquals(strictForA, result.assigned().get(gameA.id()));
        assertEquals(150, result.assigned().get(gameB.id()).penalty());
        assertEquals(NOON.plusSeconds(7200), result.assigned().get(gameB.id()).at());
    }

    @Test
    void assignmentsFromTheStrictPassAreNeverMoved() {
        Slot strictForA = new Slot(field1, NOON, 5);
        Slot betterButRelaxed = new Slot(field1, NOON.plusSeconds(3600), 0);

        var result = solve(
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of()),
                Map.of(gameA.id(), List.of(betterButRelaxed),
                        gameB.id(), List.of(new Slot(field2, NOON, 100))));

        assertEquals(strictForA, result.assigned().get(gameA.id()));
    }

    @Test
    void theFallbackNeverOverlapsAGameThatIsAlreadyPlaced() {
        Slot strictForA = new Slot(field1, NOON, 0);

        var result = solve(
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of()),
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of(new Slot(field1, NOON, 1))));

        assertTrue(result.pending().contains(gameB.id()));
        assertEquals(strictForA, result.assigned().get(gameA.id()));
    }

    @Test
    void aGameStaysPendingOnlyWhenEvenTheRelaxedPassHasNoSlot() {
        Slot strictForA = new Slot(field1, NOON, 0);

        var result = solve(
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of()),
                Map.of(gameA.id(), List.of(strictForA), gameB.id(), List.of()));

        assertEquals(java.util.Set.of(gameB.id()), result.pending());
    }

    @Test
    void whenEverythingFitsStrictlyTheSecondPassIsNotNeeded() {
        Slot slotA = new Slot(field1, NOON, 0);
        Slot slotB = new Slot(field2, NOON, 0);

        var result = solve(
                Map.of(gameA.id(), List.of(slotA), gameB.id(), List.of(slotB)),
                Map.of());

        assertTrue(result.pending().isEmpty());
        assertEquals(slotB, result.assigned().get(gameB.id()));
    }
}
