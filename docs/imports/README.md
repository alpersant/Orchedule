# CSV Imports

Orchedule can load teams, fields, and team preferences from CSV files. All three imports share the same flow:

1. **Template**: a sample file with the exact header (`templates/import/`). The Flutter app can copy it to the clipboard.
2. **Preview**: the file is validated row by row and nothing is written. The response includes a SHA-256 hash of the file.
3. **Confirm**: the same file is sent again together with the hash. The server revalidates it inside a transaction and writes everything or nothing.

| Import | Document | Target |
|---|---|---|
| Teams | [csv-teams.md](csv-teams.md) | Global |
| Fields | [csv-fields.md](csv-fields.md) | One active venue |
| Team preferences | [csv-team-preferences.md](csv-team-preferences.md) | One open competition |
| Flutter screen | [flutter-import.md](flutter-import.md) | `/import` route |

## Common rules

- UTF-8 with an optional BOM. The first line must be exactly the expected header.
- Maximum file size: 128 KiB. Line breaks inside cells are not supported.
- Cells may be quoted with double quotes; a quote inside a quoted cell is escaped by doubling it.
- Control characters are rejected, and so are values starting with `=`, `+`, `-`, or `@` (spreadsheet formula injection).
- Duplicates are detected case-insensitively, both inside the file and against existing data.
- The hash only proves that the confirmed file is the previewed one. It is not an authorization token.
- Access requires the `ADMIN` or `ORGANIZER` role, enforced in the controller and in the service.
- Error responses: invalid format, invalid data, modified file, or unavailable target return `400` with a `message`; missing credentials return `401`; an insufficient role returns `403`.
- User-facing messages are written in Spanish.

## Shared code

The strict readers live in `shared.csv` (`CsvTableReader`, `SingleColumnCsvReader`, `CsvNames`), exposed to other modules through the named interface `csv`. Each module keeps its own validation rules and reuses its existing creation use cases, so imports never bypass domain rules.
