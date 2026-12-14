# Modularity

Orchedule is a modular monolith. Boundaries are enforced with Spring Modulith, and a test fails the build when a module depends on something it must not.

## Rules

- A module exposes only what other modules need, through its API package or a named interface.
- A module never reads another module's persistence classes or domain model. When it needs data from another module it uses one of two patterns:
  - a port in its own `application` package, implemented by an adapter that calls the other module's public API, or
  - a port implemented with a parameterized JDBC query when only an existence check or a lock is required.
- Cross-module events go through Spring Modulith; the event publication table is created by migration `V10`.

## Examples

| Need | Pattern |
|---|---|
| Field import must check that a venue is active and lock it | `ImportVenuePort` in `field`, implemented with JDBC |
| Preference import must check that a competition is open and lock it | `ImportCompetitionPort` in `team`, implemented with JDBC |
| Scheduling needs season data | `SeasonContextPort` in `scheduling` |
| CSV reading shared by `team` and `field` | Named interface `csv` on the `shared.csv` package |

The JDBC port pattern keeps a module independent from the other module's domain model. The cost is that the SQL depends on the other module's table, so any change to those tables must update the port.

## Verification

The `ModularityTest` verifies the module structure on every test run:

```bash
cd backend
mvn test -Dtest=ModularityTest -Dorchedule.it.requireDocker=true
```

The actuator `modules` endpoint is exposed in `application.yml` and shows the detected modules (ADMIN role required).

## Adding a module or a dependency

1. Place the code under `com.orchedule.<module>` with `api`, `application`, `domain`, and `infrastructure` packages.
2. If another module needs a type, expose it through the API package or a named interface (`@NamedInterface` in `package-info.java`) instead of widening visibility.
3. Run `ModularityTest` and fix violations before opening the PR.
