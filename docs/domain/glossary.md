# Glossary

Terms used across the product, the API, and the code.

## Competition vs. season

| Term | Meaning | Holds | API |
|---|---|---|---|
| **Competition** | The league or tournament as a lasting concept, for example "Liga de empresas". | Name, description, status (draft, active, closed, archived), default days, default hours, default field count, and the team preferences. | `/api/competitions` |
| **Season** | One edition of a competition with concrete dates, for example "Temporada 2026/2027". | Name, start and end dates, status (draft, active, closed), and everything that is scheduled: weekly field availability, planning, rounds, rules, history, and audit. | `/api/v1/seasons` |

A season always belongs to one competition, and one competition can have many seasons over time. Setup that does not change between editions (defaults, team preferences) lives in the competition; everything that depends on dates lives in the season.

Typical order of work:
1. Create the competition and review its defaults.
2. Create a season for it with start and end dates.
3. Set the weekly field availability of the season.
4. Prepare each round and generate the calendar.
5. Review the audit and confirm the matches.

## Other terms

| Term | Meaning |
|---|---|
| **Venue** | A facility. It contains one or more fields. |
| **Field** | A place where matches are played, inside a venue. |
| **Team preference** | The days and hours a team prefers or excludes, stored per team and competition. |
| **Round** | The set of games scheduled for one week of a season. |
| **Game** | One match inside a round, with a start time and a field once it is assigned. |
| **Pending game** | A game explicitly left without schedule so it can be resolved later. |
| **Readiness** | The check that a round has what it needs (teams, fields, and availability) to be scheduled. |
| **Audit** | The report on rule compliance and fairness for a season. |
