package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.planning.partial.PlanningData.Block;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Which blocks stop a game from being placed by hand. */
final class BlockRules {

    private BlockRules() {}

    /**
     * The message of the first block that touches the game, or empty when none does. A block touches a game when
     * it is on one of its two teams or on the venue of the field where it is placed.
     *
     * @param blocks the blocks that overlap the time of the game
     * @param venue  the venue of the field, or null when the game has no field yet
     */
    static Optional<String> manualConflict(List<Block> blocks, UUID home, UUID away, UUID venue) {
        for (Block block : blocks) {
            if ("TEAM".equals(block.scope())
                    && (block.reference().equals(home) || block.reference().equals(away))) {
                return Optional.of("Un equipo está bloqueado en esa franja.");
            }
            if ("VENUE".equals(block.scope()) && venue != null && block.reference().equals(venue)) {
                return Optional.of("La instalación está bloqueada en esa franja.");
            }
        }
        return Optional.empty();
    }
}
