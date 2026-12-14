# Flutter Import Screen

Guided CSV import available at `/import?kind=teams|fields|preferences`, inside the app shell (no extra item in the navigation bar). It is reachable from the teams screen, and the kind can be changed on the screen itself.

## Flow

1. Choose what to import.
2. Choose the target (venue or competition), only when the kind needs one.
3. Copy the template to the clipboard.
4. Select the CSV file.
5. Review the preview, with the rows that have errors, and confirm explicitly.

## Structure

Feature `features/data_import`:

- `domain/import_kind.dart`: kinds, templates, format hints, and the file size limit.
- `domain/import_models.dart`: preview, rows, result, and the immutable `ImportState`.
- `data/data_import_api.dart`: `DataImportApi` interface and its Dio implementation.
- `presentation/import_controller.dart`: state machine (`StateNotifier`), testable without plugins.
- `presentation/import_providers.dart`: Riverpod providers.
- `presentation/import_page.dart`: the screen.

## Design decisions

- **File picking** uses `file_selector`, the official Flutter package, for a stable API on web, iOS, and Android.
- **Template**: it is copied to the clipboard instead of downloaded, to avoid different storage permissions on each platform. The client templates duplicate the backend ones; update both if a format changes.
- **Request body**: the CSV is sent as text (`text/csv; charset=utf-8`) so a retry after a token refresh resends the same body.
- **Client checks** (128 KiB, strict UTF-8) run before the file is read into memory. The server repeats every validation.
- **Confirm** is only enabled with a valid and current preview. Changing the file, the target, or the replace switch discards the preview. A failed confirmation also discards it, so the file is reviewed again.
- After importing teams, `teamsProvider` is invalidated so the list reloads.
- The competition selector uses `GET /competitions?size=100` (the backend maximum) and shows only draft or active ones. The venue selector uses `GET /v1/venues` and shows only active venues.

## Verification

```bash
cd frontend
flutter pub get
flutter analyze
flutter test
```

On web, the backend CORS configuration (`CorsConfig`) already allows the `Content-Type` header, but it only accepts `localhost` and `127.0.0.1` origins. Add the production origin there before deploying the web client.
