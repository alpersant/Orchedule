# Scheduling Rules

The rules that limit how often a team plays. They belong to a season's calendar and can be changed by organizers from the client (**Seasons**, then **Reglas de la temporada**, or **Calendarios**, then the season menu).

## The two rules

| Rule | Meaning | Allowed values |
|---|---|---|
| Minimum rest | Time between the end of one game and the start of the next game of the same team | 0 to 336 hours (14 days) |
| Maximum games per week | Games a team may play in one week | 1 to 7 |

## Precedence

1. Every season has default values, created with the calendar (48 hours of rest and 2 games per week).
2. A team can have an exception. Its exception replaces both values for that team only.
3. Removing the exception makes the team follow the season defaults again.

Changing the season defaults updates every team without an exception. A team that has an exception is not affected.

## Where the rules are used

- **Manual edits.** When the organizer assigns or changes the date, time, or field of a game, the planner rejects a slot that breaks the minimum rest or the weekly limit of either team.
- **Generated calendars.** A calendar has one game per team and week, so the rules are not enforced when a generated round is confirmed.
- The **audit** compares every confirmed game (and drafts, if requested) with the rules of each team and reports every case that does not meet them, including games in consecutive weeks (for example Sunday night and then Monday).
- Games already confirmed are never moved when a rule changes. After a change, open the audit to see which games no longer comply.

## API

All paths start with `/api/v1/planning`.

| Method and path | Purpose | Access |
|---|---|---|
| `GET /seasons/{seasonId}/rules/overview` | Season defaults, the effective rule of each participant, and whether the caller can edit | Authenticated |
| `GET /seasons/{seasonId}/rules` | Season defaults only | Authenticated |
| `PUT /seasons/{seasonId}/rules` | Change the season defaults; a missing value is left as it is | Admin or organizer |
| `PUT /seasons/{seasonId}/teams/{teamId}/rules` | Create or change a team exception | Admin or organizer |
| `DELETE /seasons/{seasonId}/teams/{teamId}/rules` | Remove a team exception | Admin or organizer |

Validation errors return `400` with the field messages in Spanish. A season without a calendar returns `404`, and so does a team that does not take part in the calendar. Every change is stored in the season history with the previous and the new values.

## Team preferences are soft

The days and hours a team chooses are the ones it prefers. They guide the planner, but they never prevent a game from being scheduled.

1. The planner first looks for a slot inside the options of both teams, with the best first-choice fit and without repeating a day or an hour three times in a row.
2. Only for the games that have no such slot, it uses the fairest slot that is still possible: open field, valid date, and no booking or block. Each deviation has a cost: a day or an hour outside a team's options, a repeated day or hour, and an extra amount for every earlier game in which that team was already placed outside its options, so the burden rotates between teams.
3. The fallback never moves a game placed in the first step.
4. A game is left without schedule only when no open slot exists at all: no enabled fields, no valid dates, or every open slot is taken or blocked.

The audit and the calendar mark the games outside the preferences of a team ("Fuera de preferencias"). The mark is information for the organizer and does not count as a rule violation. The audit lists each case and how many fall on each team.

Teams without usable preferences are scheduled as if they had no preference.

## Known gaps

- The audit measures rest from the end of one game to the start of the next, while `SchedulingRuleValidator` measures it between the start times of two games and counts weekly games by the planning week. Both should use the same definition.
- The planner does not take minimum rest across consecutive weeks into account when it proposes slots, so the audit can report short rests between games of neighbouring weeks.
- Only the two rules above are configurable. The rotation limits of the audit (no three identical days or hours in a row) are fixed.
