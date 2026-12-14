# REST API Catalogue

All paths are relative to the server root; the Flutter client uses `http://localhost:8080/api` as base URL by default (`API_BASE_URL`). Unless noted, an endpoint requires an authenticated user; see [security.md](security.md) for roles.

Error bodies use the shape `{"message": "..."}` where the controller defines its own handler. Validation errors on imports return `400`; planning endpoints return `422` for invalid data, `404` for missing resources, and `409` for conflicts.

## Authentication (`/api/auth`)

| Method | Path | Notes |
|---|---|---|
| POST | `/login` | Public. Email and password |
| POST | `/refresh` | Public. Refresh token |
| POST | `/register` | Public. Returns `201` |
| POST | `/logout` | Authenticated. Refresh token in the body; returns `204` |

## Competitions (`/api/competitions`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | Create; `201` |
| GET | `/` | Paged: `page`, `size`, `status`, `search` |
| GET | `/{id}` | |
| PUT | `/{id}` | Name and description |
| PUT | `/{id}/defaults` | Default days, hours, and field count |
| POST | `/{id}/activate`, `/close`, `/archive` | Lifecycle |
| POST | `/{id}/duplicate` | New name in the body; `201` |
| DELETE | `/{id}` | `204` |
| POST | `/batch-delete` | `competitionIds` in the body |

## Seasons (`/api/v1/seasons`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | `201` with `Location` |
| GET | `/`, `/{seasonId}` | |
| GET | `/search` | `competitionId`, `search`, `status`, `page`, `size` |
| PUT | `/{seasonId}` | |
| PATCH | `/{seasonId}/activate`, `/close` | Lifecycle |
| DELETE | `/{seasonId}` | `204` |
| POST | `/batch-delete` | `seasonIds` in the body |

## Venues (`/api/v1/venues`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | `201` with `Location` |
| GET | `/`, `/{venueId}` | |
| GET | `/search` | `search`, `active`, `page`, `size` |
| PUT | `/{venueId}` | |
| PATCH | `/{venueId}/activate`, `/deactivate` | |
| DELETE | `/{venueId}` | `204` |

## Fields

| Method | Path | Notes |
|---|---|---|
| POST | `/api/fields` | Body: `venueId`, `name`; `201` |
| GET | `/api/fields` | Optional `venueId`; without it, returns all active fields |
| GET | `/api/fields/{id}` | |
| PUT | `/api/fields/{id}` | Rename |
| POST | `/api/fields/{id}/activate`, `/deactivate` | |
| GET, PUT | `/api/fields/availability` | Weekly availability (older route) |
| GET | `/api/v1/fields/availability` | `seasonId`, optional `weekNumber` |
| PUT | `/api/v1/fields/availability` | Set enabled fields for one week |
| POST | `/api/v1/fields/availability/apply` | Apply to several weeks |
| DELETE | `/api/v1/fields/availability` | `seasonId`, `weekNumber` |
| GET | `/api/v1/planning/fields` | Active fields with venue name, days, and hours |
| PUT | `/api/v1/planning/fields/{fieldId}/opening` | `ADMIN`/`ORGANIZER`. `409` if there are confirmed future matches |

## Teams (`/api/teams`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | `201` |
| GET | `/`, `/{teamId}` | |
| GET | `/search` | `search`, `active`, `page`, `size` |
| PUT | `/{teamId}` | |
| DELETE | `/{teamId}` | `204` |
| DELETE | `/bulk` | `teamIds` in the body; `204` |
| GET | `/{teamId}/preferences` | Query: `competitionId` |
| PUT | `/{teamId}/preferences` | Save preferences for a competition |

## Availability (`/api/v1/availability`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | `201` with `Location` |
| GET | `/`, `/{availabilityId}` | `/` accepts `scope` and `referenceId` |
| PUT | `/{availabilityId}` | |
| PATCH | `/{availabilityId}/activate`, `/deactivate` | |

## Matches (`/api/v1/matches`)

| Method | Path | Notes |
|---|---|---|
| POST | `/` | `201` with `Location` |
| GET | `/`, `/{matchId}`, `/season/{seasonId}` | |
| PUT | `/{matchId}` | |
| PATCH | `/{matchId}/confirm`, `/cancel` | |

## Schedule rounds

| Method | Path | Notes |
|---|---|---|
| POST | `/api/schedules/seasons/{seasonId}/rounds/{weekNumber}` | Generate a round; `201` |
| GET | `/api/schedules/rounds/{id}` | |
| GET | `/api/schedules/rounds` | `seasonId`, optional `weekNumber` |
| POST | `/api/schedules/rounds/{id}/confirm`, `/cancel`, `/regenerate` | |
| GET | `/api/v1/schedules/seasons/{seasonId}/rounds/{weekNumber}/readiness` | Week 1 to 60 |

## Season planning (`/api/v1/planning/seasons/{seasonId}`)

| Method | Path | Notes |
|---|---|---|
| GET | `` | Read the full plan. Authenticated |
| POST | `` | Configure the plan; `ADMIN`/`ORGANIZER`; `201`. Mode `MANUAL`, `SINGLE`, or `DOUBLE`; up to 64 teams and 126 rounds; duration 15 to 240 minutes |
| POST | `/rounds/{number}/{action}` | Round action; body `version` (optimistic revision); `ADMIN`/`ORGANIZER` |
| POST | `/preflight` | Capacity check before creating a calendar; `ADMIN`/`ORGANIZER`. `503` if it exceeds its time limit |
| PATCH | `/end-date` | Extend the season end date; `ADMIN`/`ORGANIZER` |
| GET | `/audit` | Fairness and rule audit; `includeDraft` (default `false`); `ADMIN`/`ORGANIZER`; `404` if there is no calendar |
| GET, PUT | `/rules` | Season rules |
| PUT | `/teams/{teamId}/rules` | Team rules inside the season |
| GET | `/history` | Change history |
| PUT | `/games/{gameId}/assignment` | Assign start time and field; body `version`, `localStart`, `fieldId`; `204` |
| DELETE | `/games/{gameId}/assignment` | Clear assignment; query `version`; `204` |
| GET | `/games/{gameId}/assignment/fields` | Available fields for a start time; query `version`, `localStart` |
| POST | `/games/{gameId}/assignment/confirm`, `/unconfirm` | Body `version`; `204` |
| PUT | `/games/{gameId}/pending` | Defer or resume a game; `ADMIN`/`ORGANIZER`; `409` for confirmed or scheduled games |

Game-level routes outside the season prefix (`/api/v1/planning`):

| Method | Path | Notes |
|---|---|---|
| PATCH | `/games/{gameId}/confirm`, `/unconfirm` | |
| GET, POST | `/games/{gameId}/alternatives` | List or propose alternatives; `201` on create |
| PATCH | `/alternatives/{alternativeId}/accept`, `/reject` | |

## CSV imports

| Import | Base path |
|---|---|
| Teams | `/api/v1/teams/imports/csv` |
| Fields | `/api/v1/venues/{venueId}/fields/imports/csv` |
| Team preferences | `/api/v1/competitions/{competitionId}/team-preferences/imports/csv` |

Each one exposes `GET /template`, `POST /preview`, and `POST /confirm`. All require `ADMIN` or `ORGANIZER`. Details in [../imports/README.md](../imports/README.md).

## Observations

- Two URL styles coexist: `/api/...` (authentication, competitions, teams, fields, and schedules) and `/api/v1/...` (the rest). Pick a single versioned style before publishing the API to third parties.
- Weekly field availability is exposed twice: `/api/fields/availability` and `/api/v1/fields/availability`. The versioned route is the one with the full set of operations.
- The planning update routes (`/api/v1/planning/games/...`, `/rules`, and `/history`) do not declare roles at the controller level.
