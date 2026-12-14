# Architecture Overview

## Purpose

This document describes the technical architecture of Orchedule as it is implemented today. It replaces the earlier direction-only version of this document.

## Architecture Style

A modular monolith with hexagonal boundaries. Each module separates `api`, `application`, `domain`, and `infrastructure` code, and modules talk to each other only through explicit interfaces (see [modularity.md](modularity.md)).

This fits the current scope: the scheduling logic is complex but centralized, and a single deployable unit keeps operations simple.

## Components

### Backend
- Java 17/21, Spring Boot, and Hibernate 6.
- REST API consumed by the Flutter client.
- Spring Modulith to verify module boundaries.
- Flyway for database migrations; Hibernate runs with `ddl-auto: validate`, so the schema is owned by migrations.
- `open-in-view` is disabled.

### Frontend
- Flutter, with web, iOS, and Android from a single codebase.
- Feature-based organization under `lib/features`; Riverpod for state, go_router for navigation, and Dio for networking.
- Tokens are stored with `flutter_secure_storage`.

### Data layer
- PostgreSQL (version 16 in the local `docker-compose.yml`).
- Integration tests run against a PostgreSQL container.

## Backend modules

| Module | Responsibility |
|---|---|
| `identity` | Registration, login, token refresh, and logout |
| `competition` | Competition lifecycle (draft, active, closed, archived), defaults, duplication, and deletion |
| `season` | Seasons of a competition: lifecycle, search, and deletion |
| `venue` | Venues (facilities): lifecycle and search |
| `field` | Fields inside a venue, weekly field availability per season and week, and opening hours |
| `team` | Teams, team preferences per competition, and CSV imports |
| `availability` | Availability windows by scope and reference |
| `match` | Individual matches: create, update, confirm, and cancel |
| `scheduling` | Schedule rounds, round readiness, season planning (fixtures, partial rounds, game assignment), rules, alternatives, history, and fairness audit |
| `shared` | Cross-cutting code: pagination and the strict CSV readers |
| `infrastructure` | Application configuration (security, CORS, Flyway), integration adapters, and JWT services |

The conceptual model in [../domain/model.md](../domain/model.md) describes the business concepts; the implemented model adds seasons, venues, and fixture rounds and games, and organizes persistence by module.

## Persistence

- Migrations live in `backend/src/main/resources/db/migration` (`V1` to `V10`): initial schema, seasons, availability, fixture planning, partial fixture planning, scheduling rules and confirmation history, explicit pending games, individual fixture assignments, performance indexes, and the Spring Modulith event publication table.
- Weekly overrides are kept separate from global defaults.
- Planning writes use optimistic revisions (a `version` field) and database locks to serialize concurrent changes on the same season, venue, or competition.
- Auditing keeps its own history so past decisions are not mutated.

## API principles

- REST over JSON; imports use `text/csv`.
- English for code and API names; Spanish for user-facing messages.
- Domain logic stays outside controllers.
- Error responses carry a `message` field. See [api-catalog.md](api-catalog.md) for the endpoints and their status codes.

## Non-functional principles

- Keep scheduling logic deterministic when possible and make audit results explainable.
- Make bulk operations atomic and idempotent where possible (for example, CSV imports are all-or-nothing and bound to a content hash).
- Avoid over-engineering, but preserve room to extract modules later.

## Operations

- `docker-compose.yml` starts PostgreSQL and the backend for local development. Required variables are listed in the README and `.env.example`.
- `/actuator/health` is public; the rest of the actuator endpoints require the `ADMIN` role (see [security.md](security.md)).
