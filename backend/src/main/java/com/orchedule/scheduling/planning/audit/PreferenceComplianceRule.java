package com.orchedule.scheduling.planning.audit;

import com.orchedule.scheduling.planning.audit.AuditModel.AuditInput;
import com.orchedule.scheduling.planning.audit.AuditModel.RuleResult;
import com.orchedule.scheduling.planning.audit.AuditModel.RuleStatus;
import com.orchedule.scheduling.planning.audit.AuditModel.ScheduledGame;
import com.orchedule.scheduling.planning.audit.AuditModel.Violation;
import com.orchedule.scheduling.planning.partial.PlanningData.Preferences;
import org.springframework.core.annotation.Order;
import org.springframework.stereotype.Component;

import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Informative rule: reports the games that fall outside the days or hours chosen by a team.
 *
 * <p>Preferences are soft. The planner always schedules every game and picks the fairest slot, so a game
 * outside a team's options is data for the organizer, not a rule violation. The result is therefore never
 * {@code FAIL}; the cases are listed as details and counted per team in the notes.</p>
 */
@Component
@Order(40)
public class PreferenceComplianceRule implements AuditRule {

    public static final String CODE = "PREFERENCE_COMPLIANCE";

    private static final int MAX_TEAMS_IN_NOTE = 10;

    @Override
    public String code() {
        return CODE;
    }

    @Override
    public RuleResult evaluate(AuditInput input) {
        List<Violation> outside = new ArrayList<>();
        Map<UUID, Integer> outsideByTeam = new LinkedHashMap<>();
        Set<UUID> notEvaluated = new LinkedHashSet<>();
        int checked = 0;

        for (ScheduledGame game : input.games()) {
            ZonedDateTime local = game.at().atZone(input.zone());

            for (UUID team : List.of(game.home(), game.away())) {
                Preferences prefs = input.preferences().get(team);
                if (prefs == null || !prefs.valid()) {
                    notEvaluated.add(team);
                    continue;
                }

                checked++;
                if (!prefs.days().contains(local.getDayOfWeek()) || !prefs.hours().contains(local.toLocalTime())) {
                    outside.add(new Violation(team, game.id(), game.roundNumber(), AuditFormat.text(
                            "%s juega %s a las %s (jornada %d), fuera de sus preferencias.",
                            input.nameOf(team), AuditFormat.day(local.getDayOfWeek()),
                            local.toLocalTime(), game.roundNumber())));
                    outsideByTeam.merge(team, 1, Integer::sum);
                }
            }
        }

        List<String> notes = new ArrayList<>();
        if (!notEvaluated.isEmpty()) {
            notes.add(AuditFormat.text("%d equipo(s) sin preferencias válidas: no se han podido evaluar.",
                    notEvaluated.size()));
        }
        if (!outside.isEmpty()) {
            notes.add(AuditFormat.text(
                    "%d caso(s) fuera de preferencias. Son un dato informativo: el calendario siempre se genera "
                            + "con la franja más justa disponible.", outside.size()));
            notes.add("Reparto por equipo: " + distribution(input, outsideByTeam));
        }

        RuleResult capped = RuleResult.of(CODE, checked, outside, notes);
        RuleStatus status = checked == 0 ? RuleStatus.NOT_APPLICABLE : RuleStatus.PASS;
        return new RuleResult(CODE, status, capped.checked(), capped.violationCount(),
                capped.violations(), capped.notes());
    }

    private static String distribution(AuditInput input, Map<UUID, Integer> outsideByTeam) {
        List<String> parts = new ArrayList<>();
        outsideByTeam.entrySet().stream()
                .sorted(Map.Entry.<UUID, Integer>comparingByValue().reversed())
                .limit(MAX_TEAMS_IN_NOTE)
                .forEach(entry -> parts.add(input.nameOf(entry.getKey()) + " (" + entry.getValue() + ")"));

        String text = String.join(", ", parts);
        return outsideByTeam.size() > MAX_TEAMS_IN_NOTE ? text + "…" : text + ".";
    }
}
