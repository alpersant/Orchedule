# Field CSV Import

## Format

A single column named `name`, one field per row. The venue is selected in the URL.

```csv
name
Campo 1
Campo 2
```

- 1 to 200 rows; names of 1 to 100 characters; maximum 128 KiB.
- Duplicates are rejected case-insensitively, inside the file and against the fields already in the venue.
- Only new fields are created. Opening days and hours are configured afterwards with the existing field features.

## API

Requires `ADMIN` or `ORGANIZER`.

| Method | Path | Result |
|---|---|---|
| GET | `/api/v1/venues/{venueId}/fields/imports/csv/template` | Sample CSV |
| POST | `/api/v1/venues/{venueId}/fields/imports/csv/preview` (`text/csv`) | `sha256`, `count`, `valid`, `rows[]` |
| POST | `/api/v1/venues/{venueId}/fields/imports/csv/confirm?sha256=HASH` (`text/csv`) | `{"created": N}` |

A missing or inactive venue returns `400`.

## Design notes

- The venue is checked through the `ImportVenuePort` port and a parameterized JDBC query, so the `field` module does not depend on the `venue` domain model.
- Confirmation locks the venue row (`FOR UPDATE`), revalidates the file, and creates all fields through the existing `CreateFieldService` in one transaction. The lock serializes concurrent imports into the same venue.
- The limit is one insert per row, which is acceptable for 200 rows.

## Tests

`SingleColumnCsvReaderTest`, `FieldCsvImportIntegrationTest`, and `ModularityTest` (verifies that `shared.csv` is accessible through its named interface).
