package com.orchedule.scheduling.planning.audit;

import com.orchedule.scheduling.planning.audit.AuditModel.AuditInput;
import com.orchedule.scheduling.planning.audit.AuditModel.RuleResult;
import com.orchedule.scheduling.planning.audit.AuditModel.RuleStatus;
import org.junit.jupiter.api.Test;

import java.time.DayOfWeek;
import java.time.LocalTime;
import java.util.List;
import java.util.Map;
import java.util.Set;

import static com.orchedule.scheduling.planning.audit.AuditTestSupport.TEAM_A;
import static com.orchedule.scheduling.planning.audit.AuditTestSupport.TEAM_B;
import static com.orchedule.scheduling.planning.audit.AuditTestSupport.game;
import static com.orchedule.scheduling.planning.audit.AuditTestSupport.input;
import static com.orchedule.scheduling.planning.audit.AuditTestSupport.preferences;
import static org.assertj.core.api.Assertions.assertThat;

/** Preferences are soft: games outside them are reported as information and never fail the audit. */
class PreferenceComplianceInfoTest {

    private final PreferenceComplianceRule rule = new PreferenceComplianceRule();

    @Test
    void gamesOutsideThePreferencesAreListedButTheRuleStillPasses() {
        // Monday 19:00 local; both teams only accept Tuesday and Wednesday.
        AuditInput input = input(
                List.of(game(1, TEAM_A, TEAM_B, "2035-01-01T18:00:00Z")),
                Map.of(),
                Map.of(TEAM_A, preferences(Set.of(DayOfWeek.TUESDAY, DayOfWeek.WEDNESDAY), Set.of(LocalTime.of(19, 0))),
                        TEAM_B, preferences(Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0)))));

        RuleResult result = rule.evaluate(input);

        assertThat(result.status()).isEqualTo(RuleStatus.PASS);
        assertThat(result.checked()).isEqualTo(2);
        assertThat(result.violationCount()).isEqualTo(2);
        assertThat(result.violations()).hasSize(2);
        assertThat(result.notes()).anyMatch(note -> note.contains("fuera de preferencias"));
        assertThat(result.notes()).anyMatch(note -> note.startsWith("Reparto por equipo"));
    }

    @Test
    void gamesInsideThePreferencesLeaveNoNotes() {
        AuditInput input = input(
                List.of(game(1, TEAM_A, TEAM_B, "2035-01-02T18:00:00Z")),
                Map.of(),
                Map.of(TEAM_A, preferences(Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0))),
                        TEAM_B, preferences(Set.of(DayOfWeek.TUESDAY), Set.of(LocalTime.of(19, 0)))));

        RuleResult result = rule.evaluate(input);

        assertThat(result.status()).isEqualTo(RuleStatus.PASS);
        assertThat(result.violationCount()).isZero();
        assertThat(result.notes()).isEmpty();
    }

    @Test
    void isNotApplicableWhenNobodyHasUsablePreferences() {
        RuleResult result = rule.evaluate(input(List.of(game(1, TEAM_A, TEAM_B, "2035-01-02T18:00:00Z"))));

        assertThat(result.status()).isEqualTo(RuleStatus.NOT_APPLICABLE);
    }
}
