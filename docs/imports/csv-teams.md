# Team CSV Import

## Format

A single column named `name`, one team per row.

```csv
name
Equipo Norte
Equipo Sur
```

- 1 to 500 rows; names of 1 to 120 characters; lines up to 1024 characters.
- A name must not repeat inside the file and must not match an existing team (case-insensitive).
- Existing teams are never modified.

## API

Requires `ADMIN` or `ORGANIZER`.

| Method | Path | Result |
|---|---|---|
| GET | `/api/v1/teams/imports/csv/template` | Sample CSV |
| POST | `/api/v1/teams/imports/csv/preview` (`text/csv`) | `sha256`, `count`, `valid`, `rows[]` (`line`, `name`, `errors`) |
| POST | `/api/v1/teams/imports/csv/confirm?sha256=HASH` (`text/csv`) | `{"created": N}` |

Confirmation revalidates the file and creates every team through the existing `CreateTeamService` in a single transaction.

## Tests

`TeamCsvReaderTest` and `TeamCsvImportIntegrationTest` (PostgreSQL in a container).
