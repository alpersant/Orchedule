package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.planning.partial.PlanningData.Block;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

class BlockRulesTest {

    private static final UUID HOME = UUID.randomUUID();
    private static final UUID AWAY = UUID.randomUUID();
    private static final UUID VENUE = UUID.randomUUID();
    private static final Instant START = Instant.parse("2027-03-10T17:00:00Z");

    private static Block block(String scope, UUID reference) {
        return new Block(scope, reference, START, START.plusSeconds(3600));
    }

    @Test
    void noBlocksLeavesTheGameFree() {
        assertThat(BlockRules.manualConflict(List.of(), HOME, AWAY, VENUE)).isEmpty();
    }

    @Test
    void aBlockOnEitherTeamStopsTheGame() {
        assertThat(BlockRules.manualConflict(List.of(block("TEAM", HOME)), HOME, AWAY, VENUE))
                .contains("Un equipo está bloqueado en esa franja.");
        assertThat(BlockRules.manualConflict(List.of(block("TEAM", AWAY)), HOME, AWAY, VENUE)).isPresent();
    }

    @Test
    void aBlockOnTheVenueOfTheFieldStopsTheGame() {
        assertThat(BlockRules.manualConflict(List.of(block("VENUE", VENUE)), HOME, AWAY, VENUE))
                .contains("La instalación está bloqueada en esa franja.");
    }

    @Test
    void blocksOnOtherTeamsOrVenuesAreIgnored() {
        var blocks = List.of(block("TEAM", UUID.randomUUID()), block("VENUE", UUID.randomUUID()));

        assertThat(BlockRules.manualConflict(blocks, HOME, AWAY, VENUE)).isEmpty();
    }

    @Test
    void aGameWithoutFieldIsOnlyStoppedByTeamBlocks() {
        assertThat(BlockRules.manualConflict(List.of(block("VENUE", VENUE)), HOME, AWAY, null)).isEmpty();
        assertThat(BlockRules.manualConflict(List.of(block("TEAM", HOME)), HOME, AWAY, null)).isPresent();
    }
}
