# Team Preference CSV Import

Imports the day and hour preferences of several teams for one competition.

## Format

Exact header:

```csv
team,restriction_type,excluded_day,excluded_hour,days_first,days_second,hours_first,hours_second
Equipo Norte,EXCLUDED_HOUR,,22:00,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00,20:00;21:00
Equipo Sur,EXCLUDED_DAY,FRIDAY,,MONDAY;TUESDAY;WEDNESDAY,THURSDAY,18:00;19:00;20:00;21:00,22:00
```

| Column | Content |
|---|---|
| `team` | Team name (case-insensitive). The team must exist, be active, and have a unique name. |
| `restriction_type` | `EXCLUDED_DAY` or `EXCLUDED_HOUR`. |
| `excluded_day` | `MONDAY` to `SUNDAY`. Required with `EXCLUDED_DAY`; empty with `EXCLUDED_HOUR`. |
| `excluded_hour` | `18:00` to `22:00`. Required with `EXCLUDED_HOUR`; empty with `EXCLUDED_DAY`. |
| `days_first`, `days_second` | Day lists separated by `;` (first and second priority). |
| `hours_first`, `hours_second` | Hour lists separated by `;` (first and second priority). |

Domain rules, reused from `TeamPreferenceValidator`:
- At least 3 days in `days_first`.
- With `EXCLUDED_DAY`, at least 4 hours in `hours_first`.
- No day or hour may appear twice.

Additional import rules: at least one hour overall (the existing request DTO requires a non-empty list), a team can appear only once per file, and the file may have 1 to 500 rows with lines up to 512 characters.

## Existing preferences

`SaveTeamPreferenceService` performs an upsert. To avoid silent overwrites, a team that already has preferences in the competition is reported as an error unless `replaceExisting=true` is sent. With that flag the row is marked `replacing` and the preferences are replaced.

## Target competition

Only competitions in `DRAFT` or `ACTIVE` status are accepted; unknown, closed, or archived competitions return `400`. This and the exclusion of inactive teams are import decisions that can be relaxed in `JdbcImportCompetitionPort` and `resolveTeam`.

## API

Requires `ADMIN` or `ORGANIZER`.

| Method | Path | Result |
|---|---|---|
| GET | `/api/v1/competitions/{competitionId}/team-preferences/imports/csv/template` | Sample CSV |
| POST | `.../preview?replaceExisting=false` (`text/csv`) | `sha256`, `count`, `valid`, `replaceExisting`, `rows[]` (`line`, `team`, `replacing`, `errors`) |
| POST | `.../confirm?sha256=HASH&replaceExisting=false` (`text/csv`) | `{"created": N, "replaced": M}` |

Confirmation locks the competition row (`FOR UPDATE`), revalidates, and saves every preference through `SaveTeamPreferenceService` in one transaction.

## Notes

- Known domain messages (in English) are translated to Spanish for the user; unknown ones fall back to a generic Spanish message.
- Teams and preferences are read once per operation; saving makes one service call per row.

## Manual test

Store the token in `TOKEN` and the competition in `COMPETITION_ID` (never commit them). The template uses the teams "Equipo Norte" and "Equipo Sur", which must exist first.

```bash
curl -H "Authorization: Bearer $TOKEN" -H 'Content-Type: text/csv' \
  --data-binary @templates/import/team-preferences.csv \
  "http://localhost:8080/api/v1/competitions/$COMPETITION_ID/team-preferences/imports/csv/preview"
```

## Tests

`CsvTableReaderTest`, `TeamPreferenceCsvImportIntegrationTest`, and `ModularityTest`.
