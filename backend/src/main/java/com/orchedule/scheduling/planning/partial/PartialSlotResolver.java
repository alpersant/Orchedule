package com.orchedule.scheduling.planning.partial;

import com.orchedule.scheduling.application.port.*;
import com.orchedule.scheduling.application.exception.InvalidScheduleException;
import com.orchedule.scheduling.planning.FixtureEngine;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Component;
import java.time.*;
import java.util.*;
import static com.orchedule.scheduling.planning.partial.PlanningData.*;

/**
 * Finds the slots where a game can be played.
 *
 * <p>It returns two lists per game. {@code candidates} honours every team preference and the rotation limit.
 * {@code relaxed} keeps only the hard constraints (open fields, valid dates, blocks, and bookings) and prices
 * each preference or rotation deviation, so the planner can always fall back to the fairest slot.</p>
 */
@Component
public class PartialSlotResolver {
    /** Cost of a day or an hour that is not among a team's options. */
    static final int OUTSIDE_COST = 100;
    /** Extra cost for every earlier game in which the same team was already placed outside its options. */
    static final int BURDEN_COST = 50;
    /** Cost of repeating the same day or hour for the third time in a row. */
    static final int ROTATION_COST = 40;

    private final PartialPlanningRepository repo;
    private final SeasonContextPort seasons;
    private final FieldAvailabilityPort fields;
    private final Clock clock;

    @Autowired
    public PartialSlotResolver(PartialPlanningRepository repo, SeasonContextPort seasons,
                               FieldAvailabilityPort fields) {
        this(repo, seasons, fields, Clock.systemUTC());
    }

    PartialSlotResolver(PartialPlanningRepository repo, SeasonContextPort seasons,
                        FieldAvailabilityPort fields, Clock clock) {
        this.repo = repo;
        this.seasons = seasons;
        this.fields = fields;
        this.clock = clock;
    }

    public Options resolve(Round round, List<Game> games) {
        UUID competition = seasons.getCompetitionIdForSeason(round.season());
        repo.lockFieldInputs(round);

        List<FieldScheduleSlot> slots;
        try {
            slots = fields.getSchedulingContext(competition, round.season(), round.week()).slots();
        } catch (InvalidScheduleException expectedAvailabilityProblem) {
            slots = List.of();
        }

        Map<UUID, List<PartialPlanningEngine.Slot>> candidates = new LinkedHashMap<>();
        Map<UUID, List<PartialPlanningEngine.Slot>> relaxed = new LinkedHashMap<>();
        Map<UUID, Issue> issues = new HashMap<>();
        Map<UUID, Counts> counts = new HashMap<>();

        if (slots.isEmpty()) {
            for (Game game : games) {
                Counts c = new Counts(0, 0, 0, 0, 0);
                candidates.put(game.id(), List.of());
                relaxed.put(game.id(), List.of());
                counts.put(game.id(), c);
                issues.put(game.id(), diagnose(c, false));
            }
            return new Options(candidates, issues, counts, relaxed);
        }

        Set<UUID> teamIds = new HashSet<>();
        Set<UUID> fieldIds = new HashSet<>();

        for (Game g : games) {
            teamIds.add(g.home());
            teamIds.add(g.away());
        }
        slots.forEach(s -> fieldIds.add(s.fieldId()));

        var venues = repo.venues(fieldIds);
        Set<UUID> venueIds = new HashSet<>(venues.values());
        var profiles = repo.preferences(competition, teamIds);

        Map<UUID, List<ZonedDateTime>> history = new HashMap<>();
        for (History h : repo.history(round)) {
            history.computeIfAbsent(h.team(), k -> new ArrayList<>())
                    .add(h.at().atZone(round.zone()));
        }

        Map<UUID, Integer> burden = new HashMap<>();
        for (UUID team : teamIds) {
            burden.put(team, outsideBefore(profiles.get(team), history.get(team)));
        }

        LocalDate monday = FixtureEngine.monday(round.start(), round.week());
        Instant from = monday.minusDays(1).atStartOfDay(round.zone()).toInstant();
        Instant to = monday.plusWeeks(1).atStartOfDay(round.zone()).toInstant();

        var bookings = repo.bookings(round, from, to, teamIds, fieldIds, venueIds);
        var blocks = repo.blocks(from, to);
        var proposals = repo.proposals(round);

        Set<String> opening = new HashSet<>();
        for (var s : slots) {
            opening.add(s.fieldId() + "/" + s.day() + "/" + s.hour());
        }

        Instant now = clock.instant();

        for (Game game : games) {
            Preferences home = profiles.get(game.home());
            Preferences away = profiles.get(game.away());
            boolean missing = home == null || away == null || !home.valid() || !away.valid();

            int dates = 0;
            int compatible = 0;
            int rotation = 0;
            int free = 0;
            List<PartialPlanningEngine.Slot> possible = new ArrayList<>();
            List<PartialPlanningEngine.Slot> fallback = new ArrayList<>();

            for (var slot : slots) {
                LocalDate date = monday.plusDays(slot.day().getValue() - 1L);
                if (date.isBefore(round.start()) || date.isAfter(round.end())) {
                    continue;
                }

                LocalDateTime local = date.atTime(slot.hour());
                var offsets = round.zone().getRules().getValidOffsets(local);
                if (offsets.size() != 1) {
                    continue;
                }

                Instant at = local.toInstant(offsets.getFirst());
                if (at.isBefore(now)
                        || at.plusSeconds(round.duration() * 60L)
                        .isAfter(date.plusDays(1).atStartOfDay(round.zone()).toInstant())) {
                    continue;
                }

                boolean covered = true;
                for (int minute = 0; minute < round.duration(); minute += 60) {
                    if (!opening.contains(slot.fieldId() + "/" + slot.day() + "/"
                            + slot.hour().plusMinutes(minute))) {
                        covered = false;
                        break;
                    }
                }
                if (!covered) {
                    continue;
                }
                dates++;

                boolean allowedByBoth = !missing && allowed(home, slot) && allowed(away, slot);
                if (allowedByBoth) {
                    compatible++;
                }

                boolean repeated = overused(history.get(game.home()), slot)
                        || overused(history.get(game.away()), slot);
                if (allowedByBoth && !repeated) {
                    rotation++;
                }

                if (occupied(game, slot, at, round, venues, blocks, bookings, proposals)) {
                    continue;
                }

                int penalty = cost(home, slot) + cost(away, slot);
                for (UUID id : List.of(game.home(), game.away())) {
                    for (var h : history.getOrDefault(id, List.of())) {
                        if (h.getDayOfWeek().equals(slot.day())) {
                            penalty += 2;
                        }
                        if (h.toLocalTime().equals(slot.hour())) {
                            penalty += 2;
                        }
                    }
                }

                if (allowedByBoth && !repeated) {
                    free++;
                    possible.add(new PartialPlanningEngine.Slot(slot.fieldId(), at, penalty));
                }

                int extra = fallbackExtra(home, slot, burden.getOrDefault(game.home(), 0))
                        + fallbackExtra(away, slot, burden.getOrDefault(game.away(), 0))
                        + (repeated ? ROTATION_COST : 0);
                fallback.add(new PartialPlanningEngine.Slot(slot.fieldId(), at, penalty + extra));
            }

            Counts c = new Counts(slots.size(), dates, compatible, rotation, free);
            counts.put(game.id(), c);
            candidates.put(game.id(), List.copyOf(possible));
            relaxed.put(game.id(), List.copyOf(fallback));

            if (fallback.isEmpty()) {
                issues.put(game.id(), diagnoseHard(c));
            }
        }

        return new Options(candidates, issues, counts, relaxed);
    }

    private static boolean occupied(Game game, FieldScheduleSlot slot, Instant at, Round round,
                                    Map<UUID, UUID> venues, List<Block> blocks,
                                    List<Booking> bookings, List<Game> proposals) {
        for (Block block : blocks) {
            boolean affected =
                    ("TEAM".equals(block.scope())
                            && (Objects.equals(block.reference(), game.home())
                            || Objects.equals(block.reference(), game.away())))
                            || ("VENUE".equals(block.scope())
                            && Objects.equals(block.reference(), venues.get(slot.fieldId())));

            if (affected && at.isBefore(block.end())
                    && block.start().isBefore(at.plusSeconds(round.duration() * 60L))) {
                return true;
            }
        }

        for (Booking b : bookings) {
            boolean resource = Objects.equals(b.field(), slot.fieldId())
                    || (b.field() == null && Objects.equals(b.venue(), venues.get(slot.fieldId())))
                    || List.of(game.home(), game.away()).contains(b.home())
                    || List.of(game.home(), game.away()).contains(b.away());

            if (resource && FixtureEngine.overlaps(at, round.duration(), b.at(), b.duration())) {
                return true;
            }
        }

        for (Game proposal : proposals) {
            boolean affected = !proposal.id().equals(game.id())
                    && (proposal.home().equals(game.home())
                    || proposal.home().equals(game.away())
                    || proposal.away().equals(game.home())
                    || proposal.away().equals(game.away()));

            if (affected && FixtureEngine.overlaps(at, round.duration(),
                    proposal.at(), round.duration())) {
                return true;
            }
        }

        return false;
    }

    static boolean allowed(Preferences p, FieldScheduleSlot s) {
        return p.days().contains(s.day()) && p.hours().contains(s.hour());
    }

    static int preferenceCost(Preferences p, FieldScheduleSlot s) {
        return (p.firstDays().contains(s.day()) ? 0 : 10)
                + (p.firstHours().contains(s.hour()) ? 0 : 10);
    }

    /** Preference cost that tolerates teams without usable preferences: they have no preference to miss. */
    static int cost(Preferences p, FieldScheduleSlot s) {
        return p == null || !p.valid() ? 0 : preferenceCost(p, s);
    }

    /**
     * Extra cost of using a slot that is not among the team's options. Teams already placed outside their
     * options in earlier games pay more, so the burden rotates between teams along the season.
     */
    static int fallbackExtra(Preferences p, FieldScheduleSlot s, int outsideBefore) {
        if (p == null || !p.valid()) {
            return 0;
        }

        int extra = 0;
        boolean outside = false;

        if (!p.days().contains(s.day())) {
            extra += OUTSIDE_COST;
            outside = true;
        }
        if (!p.hours().contains(s.hour())) {
            extra += OUTSIDE_COST;
            outside = true;
        }

        return outside ? extra + BURDEN_COST * outsideBefore : extra;
    }

    static int outsideBefore(Preferences p, List<ZonedDateTime> played) {
        if (p == null || !p.valid() || played == null) {
            return 0;
        }

        int outside = 0;
        for (ZonedDateTime when : played) {
            if (!p.days().contains(when.getDayOfWeek()) || !p.hours().contains(when.toLocalTime())) {
                outside++;
            }
        }
        return outside;
    }

    static boolean overused(List<ZonedDateTime> h, FieldScheduleSlot s) {
        if (h == null || h.size() < 2) {
            return false;
        }

        return h.get(0).getDayOfWeek().equals(s.day())
                && h.get(1).getDayOfWeek().equals(s.day())
                || h.get(0).toLocalTime().equals(s.hour())
                && h.get(1).toLocalTime().equals(s.hour());
    }

    static Issue diagnose(Counts c, boolean missing) {
        if (c.total() == 0) {
            return new Issue("NO_FIELDS_ENABLED",
                    "No hay campos y franjas habilitados en esta semana. Revisa Campos y horarios.", c);
        }
        if (missing) {
            return new Issue("MISSING_PREFERENCES",
                    "Faltan preferencias válidas o hay un participante inactivo. "
                            + "Revisa las preferencias de ambos equipos.", c);
        }
        if (c.dates() == 0) {
            return new Issue("NO_VALID_DATES",
                    "No quedan franjas válidas dentro de las fechas de esta semana. "
                            + "Revisa el inicio, el final, las fechas pasadas y la apertura de los campos.", c);
        }
        if (c.compatible() == 0) {
            return new Issue("NO_SHARED_AVAILABILITY",
                    "Ninguna franja de los campos habilitados es compatible con los días y horas admitidos "
                            + "por ambos equipos. Las exclusiones se mantienen.", c);
        }
        if (c.rotation() == 0) {
            return new Issue("ROTATION_LIMIT",
                    "Las franjas compatibles repetirían el mismo día u hora por tercera vez en el histórico "
                            + "disponible. No se ha relajado la regla de rotación.", c);
        }
        return new Issue("RESOURCE_CONFLICT",
                "Las franjas compatibles están ocupadas o bloqueadas para un equipo o instalación. "
                        + "Revisa disponibilidad y reservas.", c);
    }

    /**
     * Diagnosis for a game that cannot be placed even when preferences are ignored. Only hard causes
     * remain: no open fields, no valid dates, or every open slot already taken or blocked.
     */
    static Issue diagnoseHard(Counts c) {
        if (c.total() == 0) {
            return new Issue("NO_FIELDS_ENABLED",
                    "No hay campos y franjas habilitados en esta semana. Revisa Campos y horarios.", c);
        }
        if (c.dates() == 0) {
            return new Issue("NO_VALID_DATES",
                    "No quedan franjas válidas dentro de las fechas de esta semana. "
                            + "Revisa el inicio, el final, las fechas pasadas y la apertura de los campos.", c);
        }
        return new Issue("RESOURCE_CONFLICT",
                "Todas las franjas abiertas están ocupadas o bloqueadas para un equipo o instalación. "
                        + "Amplía la disponibilidad de campos o revisa las reservas y bloqueos.", c);
    }
}
