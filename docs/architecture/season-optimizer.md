# Season Optimizer

Plans all the pending rounds of a season together with Google OR-Tools CP-SAT, so the cost of the unavoidable bad slots is shared between teams along the whole season. The round planner decides one round at a time and cannot do that.

## What it optimizes

Strict priority order, solved in one run:

1. Place as many games as possible.
2. Minimize the cost of the team that is worst off over the whole season.
3. Minimize the total cost of all teams.

The cost of a team is the sum of its preference costs plus a penalty each time it repeats the weekday, or the time, in two consecutive rounds.

| Item | Cost |
|---|---|
| Day or hour allowed but not first choice | 10 each |
| Day or hour outside the team's options | 100 each |
| Same weekday in two consecutive rounds | 40 |
| Same time in two consecutive rounds | 40 |

Hard constraints are the candidate slots themselves (open field, valid and future date, no booking or block, as found by the round planner) and that two games never overlap on a field in the same round. Confirmed games, games assigned by hand, and deferred games are never moved.

## Expected gain

Measured with a model of the same shape on random leagues of 12 teams (8 seeds, preference costs only, solved with HiGHS because OR-Tools was not available where I ran it). Compared with planning round by round at minimum total cost:

| Open slots per week (6 games) | Worst team | Spread between teams | Total cost |
|---|---|---|---|
| 20 | −52 % | −44 % | +6 % |
| 12 | −32 % | −32 % | +8 % |
| 8 | −4 % | −5 % | +6 % |

With very few slots the worst team is decided by its own preferences and there is little to share. A better per-round solution on its own (minimizing the worst game of each round) gave almost no gain, so the benefit comes from planning the season as a whole. These numbers come from simulated data; compare the preview on your own season.

## Using it

Preview, changes nothing:

```bash
curl -X POST "$API/api/v1/planning/seasons/$SEASON_ID/optimize" -H "Authorization: Bearer $TOKEN"
```

Apply, replaces the drafts of the rounds that are not confirmed:

```bash
curl -X POST "$API/api/v1/planning/seasons/$SEASON_ID/optimize?dryRun=false" -H "Authorization: Bearer $TOKEN"
```

The answer has the metrics before and after (games, pending games, games outside preferences, total cost, worst team cost, mean, deviation) and one line per team with its cost and games outside preferences before and after. `improved` is true only when the new plan places more games, or the same number with a lower worst team, or the same worst team with a lower total. The plan is applied only when it improves.

Restricted to the roles `ADMIN` and `ORGANIZER`.

## Configuration

| Property | Default | Meaning |
|---|---|---|
| `orchedule.planning.optimizer.time-limit-ms` | 15000 | Time budget of the solver, 1000 to 120000 |
| `orchedule.planning.optimizer.workers` | 1 | Solver threads; 0 uses all cores. One thread gives the same result on every run |

When the time budget ends before the solver proves the optimum, the best plan found is used and the round is marked as search limited.

## Requirements

- Dependency `com.google.ortools:ortools-java`, version 9.15.6755 (Apache 2.0). It carries the native libraries.
- A glibc-based runtime image (for example Debian or Ubuntu). Verify that the native library loads in the container before relying on it; if it does not, the endpoint answers `503` and nothing changes.

## Current limits

- The endpoint runs in the request and holds the planning lock for up to the time limit.
- Minimum rest across consecutive weeks is not part of the cost.
- There is no screen yet; use the endpoint.
