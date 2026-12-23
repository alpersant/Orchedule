# Scheduling Policy

## Purpose

This document defines how Orchedule assigns schedules when competition availability is limited and team preferences must be balanced with fairness.

The purpose of the policy is to make the scheduling engine deterministic, explainable, and adaptable to different competition types.

## Policy Objectives

Orchedule must optimize schedules according to the following goals:

1. Always produce a schedule: every game gets a date, a time, and a field whenever the fields allow it.
2. Respect all hard constraints.
3. Maximize preference satisfaction.
4. Distribute desirable and undesirable slots fairly.
5. Avoid repeated assignments of the same day or hour.
6. Keep the result understandable for users.
7. Produce an audit trail and flag every game that falls outside a team's preferences.

## Availability Model

### Competition availability
Each competition defines:
- active days,
- active hours,
- active fields,
- and optionally week-specific overrides.

### Default availability
The default availability should be:
- Monday to Friday.
- 18:00, 19:00, 20:00, 21:00, 22:00.

### Extended availability
The system must also support:
- Monday to Sunday.
- 09:00 to 22:00.
- Partial daily availability.
- Different availability by week.

## Team Preference Model

Each team may define:
- one excluded day or one excluded hour,
- preferred days,
- secondary days,
- preferred hours,
- secondary hours.

### Preference interpretation
Preferences are soft. They express what each team prefers, not what the planner may use.
- First-choice options are the preferred ones.
- Second-choice options are allowed but less desirable.
- Excluded or unselected options are outside the team's preferences. They are used only when no slot inside the options of both teams exists, and then only as the least harmful alternative.

### Initial configuration rule
For the first version:
- a team can exclude only one option at a time,
- either one day or one hour.

## Scheduling Priority Order

The engine follows this order:

### 1. Hard constraints
Never violated. A game can only be placed in a slot that satisfies all of them:
- the field is open in that slot,
- the slot is a valid date of the season and in the future,
- the field and both teams are free (no overlap with other games, bookings, or blocks),
- invalid competition references are rejected.

### 2. Preference satisfaction
Look first for a slot inside the options of both teams, preferring first-choice days and hours.

### 3. Fair rotation
Balance the schedule so that:
- no team is repeatedly assigned only undesirable slots,
- no team is permanently trapped in the same time band,
- rotation improves over the season.

### 4. Fallback
For every game with no slot satisfying the previous steps, choose the fairest slot that still satisfies the hard constraints. Each deviation has a cost: a day or an hour outside a team's options, a repeated day or hour, and an extra cost for every earlier game in which the same team was already placed outside its options. The engine picks the lowest total cost, so the burden is shared between teams.

The fallback never moves a game placed by steps 2 and 3.

### 5. Tie-breaking
If multiple solutions are equivalent:
- choose the one with better fairness,
- if still tied, choose the deterministic option.

## Rotation Rules

### Consecutive repetition control
The system avoids assigning the same day or hour more than two times in a row. When there is no alternative, the repetition is allowed, priced in the fallback, and reported by the audit.

### Weekly rotation
When possible, the engine rotates:
- days across weeks,
- hours across weeks,
- fields across weeks if multiple fields exist.

### Distribution principle
Over the full competition:
- first-choice slots should appear more often than second-choice slots,
- second-choice slots should still appear occasionally,
- slots outside a team's options should be rare and shared among teams.

## Day Assignment Policy

### If a team excludes one hour
- That hour is outside the team's options.
- The remaining hours are treated as first-choice hours.
- Day rotation continues normally.
- Repetition of the same hour is minimized.

### If a team excludes one day
- That day is outside the team's options.
- The user must define at least three preferred days when the strict preference policy is enabled.
- Remaining days may become second-choice days if needed.
- Weekly rotation spreads assignments across the preferred days.

## Hour Assignment Policy

### Standard case
When a team does not exclude a day:
- the engine prioritizes preferred hours,
- the engine rotates among all preferred hours,
- the same hour should not dominate the schedule.

### Day-excluded case
When a team excludes one day:
- the engine also considers hour distribution more aggressively,
- at least four hours should be treated as first-choice,
- one hour may remain as second-choice.

## Fairness Policy

Fairness is evaluated across the whole competition, not only one week.

The engine tracks:
- how many times each team receives first-choice slots,
- how many times each team receives second-choice slots,
- how many times each team is placed outside its options,
- whether some teams are overexposed to the same pattern.

### Fairness goals
- Similar teams receive similar treatment.
- Strongly preferred slots are distributed.
- Unfavorable assignments are shared.
- The system avoids hidden bias.

## Audit Policy

Every generated schedule includes an audit report.

The audit shows:
- assigned vs preferred days,
- assigned vs preferred hours,
- fairness distribution by team,
- repeated slot detection,
- hard constraint validation,
- every game outside a team's preferences, and how many fall on each team,
- warnings and trade-offs.

### Outside-preferences marking
A game outside the preferences of a team is marked as such in the calendar and in the audit. The mark is information for the organizer. It is not a rule violation, it does not block confirmation, and it does not change the status of the audit.

### Audit explanation rule
If a slot was assigned against a preference, the system explains why: no better valid slot existed, fairness required rotation, field availability was limited, or a higher-priority constraint took precedence.

## Template Policy

The system supports reusable templates for:
- default availability,
- team preference patterns,
- competition configuration,
- weekly field sets,
- weekly day sets,
- weekly hour sets.

Templates must:
- reduce manual input,
- be editable after loading,
- not lock the user into a rigid structure.

## UX Policy

The user interface follows these principles:
- Make the default case simple.
- Reveal advanced configuration progressively.
- Show clear labels for first-choice and second-choice options.
- Provide immediate feedback about conflicts.
- Make fairness visible in the audit.
- Show games outside preferences as data, not as errors.

## Open Decisions

The following points may become configurable later:
- exact fairness scoring formula,
- weights of the costs used by the fallback,
- whether day and hour rotation are weighted differently,
- how many candidate schedules the engine generates internally,
- whether manual overrides lock future rotations,
- whether the user can copy templates between competitions,
- whether minimum rest and the weekly game limit are also considered while the planner proposes slots.
