# Orchedule

[![Status](https://img.shields.io/badge/status-in%20development-blue)](https://github.com/alpersant/Orchedule)
[![License](https://img.shields.io/badge/license-TBD-lightgrey)](LICENSE)
[![Platform](https://img.shields.io/badge/platform-web%20%7C%20iOS%20%7C%20Android-brightgreen)](https://flutter.dev)

Orchedule is a cross-platform sports scheduling application designed to generate fair, flexible, and optimized competition schedules under limited field and time availability.

The product balances team preferences, weekly availability changes, equitable rotation across the season, and transparent schedule auditing.

## Table of Contents

- [Problem Statement](#problem-statement)
- [Features](#features)
- [Current Status](#current-status)
- [Technology Stack](#technology-stack)
- [Repository Structure](#repository-structure)
- [Local Configuration](#local-configuration)
- [Testing](#testing)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Problem Statement

Sports organizers often need to schedule matches with:
- Limited fields.
- Limited time slots.
- Weekly changes in availability.
- Multiple teams with different preferences.
- A need for fair rotation across the season.

Manual scheduling is slow, hard to balance, and often perceived as unfair. Orchedule automates that process with an optimization-oriented approach and explains each decision.

Core principles: fairness over arbitrary assignment, optimization over manual effort, simplicity for first-time users, and flexibility for advanced users.

## Features

- Management of teams, venues, fields, competitions, and seasons.
- Day and hour preferences per team and competition.
- Weekly field availability.
- Schedule planning with rounds and matches.
- Round readiness check, to verify that a round can be scheduled.
- Audit view for rule and fairness checks.
- Authentication and role-based access control (administrator, organizer, and user).
- CSV data import with a preview step (see below).

### CSV import

Three imports share the same flow: template, preview without writing anything, explicit confirmation, and an atomic (all-or-nothing) write.

| Data | Target | Format |
|---|---|---|
| Teams | Global | Column `name` |
| Fields | One active venue | Column `name` |
| Preferences | One open competition | `team`, `restriction_type`, `excluded_day`, `excluded_hour`, `days_first`, `days_second`, `hours_first`, `hours_second` |

Common rules: UTF-8, 128 KiB maximum, duplicate detection, rejection of control characters and of cells starting with `=`, `+`, `-` or `@` (formula injection), and a check that the confirmed file is the one that was previewed. Existing preferences are only replaced when explicitly requested.

Sample templates are in `templates/import/` and the detail of each format is in `docs/imports/`. In the app, the import screen is at the `/import` route (also reachable from the teams screen).

## Current Status

The project is under active development. Product definition and architecture are complete, and implementation advances in phases.

| Area | Status |
|---|---|
| Product definition and business rules | Done |
| Domain model and API contracts | Done |
| Modular backend (Spring Modulith) with module verification | Working |
| Application startup, security, and CI | Done |
| Templates and CSV import (teams, fields, preferences) with Flutter UI | Done |
| Schedules, rounds, availability, and audit | Implemented; evolving |
| Schedule export | Pending |

## Technology Stack

### Frontend
- Flutter (web, iOS, and Android from a single codebase).
- Riverpod for state management, go_router for navigation, and Dio for networking.

### Backend
- Java 17/21, Spring Boot, and Hibernate 6.
- REST API consumed by the Flutter client.
- Modular monolith with the modules `availability`, `competition`, `field`, `identity`, `match`, `scheduling`, `season`, `team`, and `venue`. A modularity test prevents forbidden dependencies between them.
- Hexagonal approach: domain, application, API, and infrastructure are separated inside each module.

### Data Layer
- PostgreSQL with versioned migrations.
- Integration tests run against a real database in a container.

### Deployment
- Docker image for the backend and `docker-compose.yml` for the local environment. Production deployment is still to be defined.

## Repository Structure

```text
.
├── backend/        API, domain, and persistence
├── frontend/       Flutter client
├── docs/
│   ├── product/    Product, MVP, rules, and flows
│   ├── ux/         User experience design
│   ├── domain/     Domain model
│   ├── architecture/
│   └── imports/    CSV import formats
├── templates/
│   └── import/     Sample CSV templates
├── docker-compose.yml
├── .env.example
└── README.md
```

## Local Configuration

This project does not store secrets in the repository. Before running the backend, define the required environment variables locally.

### Required environment variables

```bash
export DB_URL=jdbc:postgresql://localhost:5432/orchedule
export DB_USERNAME=your_local_username
export DB_PASSWORD=your_local_password
export SPRING_PROFILES_ACTIVE=dev
```

### Optional environment variables

```bash
export SERVER_PORT=8080
export LOG_SQL_LEVEL=info
```

The repository includes `.env.example` as an example only; it must not contain real credentials.

Do not commit `.env`, local `application-local.yml` files, database passwords, private keys, or tokens or secrets of any kind. If any secret is committed by mistake, rotate it immediately and remove it from Git history.

### Running the client

The Flutter app uses `http://localhost:8080/api` by default; override it with `--dart-define=API_BASE_URL=...`.

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

## Testing

Backend (integration tests require Docker):

```bash
cd backend
mvn test -Dorchedule.it.requireDocker=true
```

Frontend:

```bash
cd frontend
flutter analyze
flutter test
```

## Roadmap

### Phase 1: Product Definition (done)
- [x] Project name and main scheduling problem.
- [x] MVP scope and business rules in final form.

### Phase 2: Architecture (done)
- [x] Domain model and API contracts.
- [x] Backend and frontend structure.

### Phase 3: Implementation (evolving)
- [x] Management of teams, venues, fields, competitions, and seasons.
- [x] Preferences and weekly availability.
- [x] Schedule planning and round readiness.
- [x] Rule and fairness audit.
- [ ] Ongoing review of the scheduling engine and calendar visualization.

### Phase 4: Evolution
- [x] Templates and CSV import (teams, fields, and preferences).
- [ ] Schedule export.
- [ ] Rule configurators.
- [ ] Advanced analytics.
- [ ] Multi-organization support.

## Contributing

Contributions will be welcome once the initial product structure is established. If you plan to contribute, please keep the following in mind:
- Follow the established architecture.
- Write code comments and Javadoc in English.
- Keep text shown to end users (errors, notifications, labels) in Spanish.
- Prefer small, focused changes.
- Update documentation when behavior changes.
- Use Conventional Commits for commit messages (`feat`, `fix`, `test`, `docs`...).

## License

License to be defined.

---

## Project Notes

Orchedule is being built with a product-first mindset. Business rules, UX decisions, and technical architecture evolve aligned with each other.
