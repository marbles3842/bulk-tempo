---
date: 2026-12-05T18:27:33+0100
researcher: Dimitri (with Claude)
git_commit: c23f06ab3b4b4aeea7f5178ecf7f1723d13a71bd
branch: main
repository: bulk_tempo
topic: "Test rollout Phase 1 — pace status, ISO-week assignment and thin-data handling (test-plan §2 #1, #3, #4)"
tags: [research, testing, dashboard, pace-assessment, week-date-utils, workout-import]
status: complete
last_updated: 2026-12-05
last_updated_by: Dimitri (with Claude)
---

# Research: Pace status, ISO-week assignment and thin-data handling

**Date**: 2026-12-05T18:27:33+0100
**Researcher**: Dimitri (with Claude)
**Git Commit**: c23f06ab3b4b4aeea7f5178ecf7f1723d13a71bd (working tree has uncommitted context files; cited `lib/` and `test/` paths are unmodified per `git status`)
**Branch**: main
**Repository**: bulk_tempo

## Research Question

Risks to verify (test-plan §2 #1, #3, #4): where pace status and weekly averages are computed and how few weigh-ins / partial weeks / outliers / exact target boundaries are handled; how entries are bucketed into ISO weeks (local vs UTC, Sun 23:30 / Mon 00:30 under UTC+ and UTC− offsets) and whether weight and workout weeks agree; whether tests can pin timezone independent of the CI machine; how <2 prior weeks, gap weeks and interrupted workout imports surface (missing/incomplete vs confident status / "0 workouts"). Audit the existing dashboard calculator tests: which edge cases they cover vs gaps, and whether expected values are hand-computed or derived from the calculator.

## Summary

- **Status formula exists, but its source of truth is a change plan, not the PRD.** PRD Open Questions 1 and 3 (formula/boundaries; sparse-data behaviour) are still marked `Block: yes` (`context/foundation/prd.md:116,118`). The rule was decided in `context/changes/contextual-pace-assessment/plan.md:28,101,122` and implemented as `computeBaselineStatus`: `pace <= 0` → stagnant, `pace < min` → tooSlow, `pace <= max` → onTarget, else tooFast (`lib/features/dashboard/domain/calculators/pace_assessment_calculator.dart:69-83`). An independent oracle for Phase 1 must be written from that plan's rule (and the PRD text it implements), not from the calculator.
- **The status the user sees is the AI's status, not the baseline, whenever the AI returns any valid enum name.** `_resolveHybridStatus` returns the AI's `status` if it matches any `PaceAssessmentStatus` value and falls back to the baseline only for an unknown/non-string value (`lib/features/dashboard/data/datasources/pace_assessment_ai_data_source.dart:357-369`). The "only shift between adjacent statuses near a boundary" rule exists only as prompt text (`:118-122`, `:185`); code does not enforce it. This is a material gap for risk #1.
- **Weekly average is an unweighted mean of one entry per logged day; there is no minimum-days rule and no outlier handling.** (`lib/features/weight/domain/models/weekly_weight_summary_entity.dart:23-98`). A 1-day week contributes to pace exactly like a 7-day week. Pace is rounded to 2 decimals **before** the boundary comparison (`lib/core/utils/week_date_utils.dart:94-96`; calculator `:276-301`).
- **Week assignment is date-only and agrees between weight and workouts within one device timezone.** Weight dates are stored as the user's chosen local calendar date (`YYYY-MM-DD`); workouts convert Hevy `start_time` with `toLocal()` then take the calendar fields (`lib/features/workout/data/models/workout_dto.dart:201-210`). Both group with `WeekDateUtils.startOfIsoWeekUtc` on a UTC-midnight container. They can diverge only if the device timezone changes between logging and a workout re-fetch.
- **Timezone is not pinnable in-process today.** `WorkoutDto.toEntity` depends on the process timezone via `toLocal()`; no `timezone`/`clock` package and no `TZ` setting exist in `pubspec.yaml`, `test/` or `.github/workflows/ci.yml` (CI runs `flutter test --coverage` at `ci.yml:113` on ubuntu, i.e. UTC). Calculators and the dashboard take an injectable `now` (`lib/core/providers/clock_provider.dart:8`).
- **Thin data mostly surfaces as an ineligible state, not a status** — `insufficientWeightWeeks` when there is no current/previous assessed week or fewer than 2 prior recorded weeks in the 12-week window (calculator `:165-177`). But a 1-day assessed week, gap-interpolated pace, and a silent 15-page import cap all still produce a confident result.
- **A failed workout import is not shown as "0".** The KPI tile renders `—` + "Sync error" for `error` (`lib/features/dashboard/presentation/widgets/dashboard_kpi_row.dart:178-180`). Remaining gaps: the KPI ignores `isWorkoutOutdated` after a failed refresh; a truncated import (15-page cap) returns success with no flag (`lib/features/workout/data/repositories/workout_repository_impl.dart:154-172`).
- **Existing tests use hand-computed literal oracles (no oracle problem found)**, but fixtures pass the weekly average in directly, so averaging, single-weigh-in weeks, outliers and rounding-at-boundary are not exercised; no test touches near-midnight or non-UTC offsets.

## Detailed Findings

### 1. Pace status and weekly averages (risk #1)

- **Statuses**: `PaceAssessmentStatus { onTarget, tooFast, tooSlow, stagnant }`; thin data is modelled as `PaceAssessmentIneligible` with reasons `unauthenticated, missingGainTarget, workoutUnconfigured, noWorkoutsInWindow, insufficientWeightWeeks` (`lib/features/dashboard/domain/models/pace_assessment_entity.dart:7-16`).
- **Boundaries** (`pace_assessment_calculator.dart:69-83`): `pace <= 0.0` stagnant (`:73`); `pace < min` tooSlow (`:76`, strict); `pace <= max` onTarget (`:79`, inclusive); otherwise tooFast. No epsilon.
- **Target validity**: finite, non-NaN, `0 < min < max` (`lib/features/gain_target/domain/models/gain_target_entity.dart:25-31`); invalid → `missingGainTarget` (calculator `:129`).
- **Pace** (`_computePaceByWeekIso`, calculator `:276-301`; same logic in `weekly_progress_calculator.dart:61-75`): `roundToTwoDecimals((avg_week − avg_prevLoggedWeek) / weeksBetween)`, where `weeksBetween = daysBetweenMondays ~/ 7`. Across a gap the delta is amortised (80.00 → 80.60 over 3 weeks = 0.20). Computed over all sorted weights, so the first in-window week can use a prior week from outside the 12-week window.
- **Rounding before comparison**: raw 0.2549 rounds to 0.25 and is onTarget; raw 0.2550 rounds to 0.26 (assuming `roundToDouble` half-away-from-zero) and is tooFast (`week_date_utils.dart:94-96`).
- **Weekly mean** (`weekly_weight_summary_entity.dart:23-98`): dedupe per `dateIso` keeping latest `updatedAt` (`:37`, tie → later entry); `average = roundToTwoDecimals(sum / days)` (`:77-80`); `loggedDaysCount = entries.length`. No weighting by day count, no minimum days, no median/trim/clamp. Outlier handling appears only as a hint in the AI prompt.
- **Partial week**: the assessed week may be the current partial week; `isPartialWeek = loggedDays > 0 && loggedDays < 7` (calculator `:314`) is passed to the AI but does not change the baseline.
- **AI override**: see Summary. `_resolveHybridStatus` (`pace_assessment_ai_data_source.dart:357-369`) trusts any valid AI status; test coverage is one fallback case, "hybrid guardrail falls back to input.baselineStatus when AI returns unknown status string" (`test/features/dashboard/data/datasources/pace_assessment_ai_data_source_test.dart:209`). No test asserts that a non-adjacent AI jump (e.g. baseline stagnant → AI tooFast) is rejected — because the code accepts it.
- **`WeeklyProgressCalculator`** produces only the numeric pace and 12 calendar slots, no status. Its `currentPaceKgPerWeek` needs `>= 2` recorded weeks with the latest being current or previous week (`weekly_progress_calculator.dart:127-130`) — a weaker rule than the assessment's 3 weeks. Its dedupe does not filter `loggedDaysCount <= 0` weeks, unlike the assessment version (calculator `:255`). Whether the two numbers can disagree for the same input is untested.
- **Clock**: both calculators take `required DateTime now` (calculator `:93`; weekly_progress `:12`); no `DateTime.now()` in `lib/features/dashboard`.

### 2. ISO-week assignment and timezones (risk #3)

- **`WeekDateUtils`** is date-only: `normalizeDateUtc` = `DateTime.utc(d.year, d.month, d.day)` (`lib/core/utils/week_date_utils.dart:8-10`), so it keeps whichever calendar day the caller's `DateTime` holds (local fields for a local value, UTC fields for a UTC value). `startOfIsoWeekUtc` subtracts `weekday − 1` days; the week key is the Monday `YYYY-MM-DD`. No `toUtc()`/`toLocal()` in this file.
- **Weight path**: stored in RTDB under `users/$uid/weight_entries/<YYYY-MM-DD>` (`weight_remote_data_source.dart:112`); DTO accepts only an ISO date string (`weight_entry_dto.dart:22-58`). Default date is `normalizeDateUtc(DateTime.now())` = device-local calendar day (`weight_entry_view_model.dart:33,42`), user can override via date picker. Grouping: `startOfIsoWeekUtc(entry.date)` (`weekly_weight_summary_entity.dart:45`).
- **Workout path**: `DateTime.parse(startTime).toLocal()` then `DateTime.utc(y, m, d)` (`workout_dto.dart:202-209`); grouped via `startOfIsoWeekUtc(workout.localDate)` (`weekly_workout_summary_entity.dart:56-127`). Fetch cutoff uses `now.toLocal()` fields (`workout_repository_impl.dart:142-149`).
- **Dashboard join**: `currentMonday = startOfIsoWeekUtc(now)` with `now` from `clockProvider` (default `DateTime.now`, local) (`weekly_progress_calculator.dart:14`; `dashboard_view_model.dart:26`). Weight and workout summaries are matched to slots by Monday-string equality.
- **Predicted outcomes (code reading, not executed)** — reference Sunday 2026-10-11 (week 10-05) / Monday 2026-10-12:

| Event (device TZ) | Instant | Weight week | Workout week |
|---|---|---|---|
| Sun 23:30, UTC+2 | Sun 21:30Z | 10-05 | 10-05 |
| Mon 00:30, UTC+2 | Sun 22:30Z | 10-12 | 10-12 |
| Sun 23:30, UTC−5 | Mon 04:30Z | 10-05 | 10-05 |
| Mon 00:30, UTC−5 | Mon 05:30Z | 10-12 | 10-12 |

  Agreement holds when the device TZ is unchanged. Divergence cases: (a) device TZ changes — weight date stays frozen, workout `localDate` is recomputed on each fetch; (b) a Hevy `start_time` without offset would parse as local (`DateTime.parse` semantics) — fixtures use `Z` (`workout_remote_data_source_test.dart:139`), real Hevy format not verified.
- **Historical claim check**: archive `2026-10-12-weekly-progress-overview/plan.md:11-12` says weights are "UTC-normalized" and workouts grouped by `localDate`. *Partial*: code matches the plan, but "UTC-normalized" is a container convention — the weight date is the user's local calendar date, not a UTC-converted instant. The test-plan §2 #3 source wording inherits this ambiguity.
- **Testability**: injectable `now` via `clockProvider` (`lib/core/providers/clock_provider.dart:8`) used by `dashboard_view_model.dart`, `pace_assessment_repository_impl.dart:35`, `pace_assessment_view_model.dart:52`; `WorkoutRepositoryImpl.getWorkoutsForLastWeeks` takes `now`. Not injectable: `weight_entry_view_model.dart:33,42,165`, `weight_entry_bottom_sheet.dart:85` (`DateTime.now()`), and the implicit process TZ in `WorkoutDto.toEntity`. Options for TZ-independent tests: (1) construct inputs as explicit UTC instants and pass already-local calendar dates where the code takes dates (covers week math, not `toLocal()`); (2) run a dedicated test invocation under `TZ=Etc/GMT-2` / `TZ=America/New_York` (process-level; cannot be set from inside a Dart test; not verified on the CI image); (3) add a seam (offset/converter parameter) to `toEntity` — a production change for the plan to decide.

### 3. Thin or missing data (risk #4)

- **Sufficiency decision lives in the calculator** (`evaluateEligibility`, calculator `:85-181`), order: gain target (`:129`) → workouts configured (`:138`) → `totalWorkoutsInWindow > 0` (`:156-163`) → recent assessed week (current or previous ISO week) and `priorWeightWeeksCount >= 2` (`:165-171`) → non-null pace (`:177`). Window = 12 ISO weeks ending at the current Monday, current partial week included (`:66,111-117`). Non-adjacent prior weeks count.
- **VM mapping** (`pace_assessment_view_model.dart`): `PaceAssessmentViewStatus { loading, ineligible, error, loaded }` (`pace_assessment_state.dart:8`). Upstream weight/workout `Error` → `error` when nothing is shown, or `loaded` + `isOutdated` + `refreshErrorMessage` when an assessment exists (`:382-452`, esp. `:415-430`). The error check runs before eligibility, so a failed import does not become `noWorkoutsInWindow`.
- **Dashboard**: `DashboardCardStatus { loading, error, unconfigured, empty, loaded }` (`dashboard_state.dart:8-30`). Workout `Loaded` always maps to `loaded` even with zero workouts; `empty` is never produced for workouts (`dashboard_view_model.dart:70-76`). `hasAnyWorkoutInWindow` is computed (`:112`) but no widget reads it (grep over `lib/`, excluding generated files).
- **KPI rendering** (`dashboard_kpi_row.dart:166-190`): `loaded` → count + "this week"; `unconfigured` → `—` / "Not connected"; `error` → `—` / "Sync error"; `loading`/`empty` → `...`. So a first-load import failure is not "0". After a failed refresh with cached data, the chart card shows an Outdated badge (`weekly_workouts_chart_card.dart:34`) but the KPI shows the stale count without a marker (inferred from `:172-174`).
- **Interrupted import**: pages 1..15 (`hevy_api_constants.dart:8`), page size 10; any page exception escapes the loop to the outer catch → `Result.failure` (no partial list) (`workout_repository_impl.dart:154-207`). 429 maps to a generic `ServerException` with no retry (`workout_remote_data_source.dart:101-150`). **Silent truncation**: hitting the 15-page cap before the cutoff returns `Result.success` with a partial list and no flag (`:154-172`); the test "stops at 15-page safety cap" (`workout_repository_impl_test.dart:229`) locks this in. No prior decision documents how to tell the user (`context/changes/import-workout-progress/plan.md:24,481`).
- **Gap weeks**: weight calendar slots show `averageWeightKg: null` (marked missing) (`weekly_progress_calculator.dart:89-109`); pace for the week after a gap is interpolated and not flagged; pace chart draws null as an invisible bar (`weekly_pace_chart_card.dart:173-174`). Workout gap weeks render as `0` bars by design (`context/archive/2026-10-12-weekly-progress-overview/plan-brief.md:26`).

### 4. Existing test audit

Expected values in the calculator tests are hand-computed literals with arithmetic comments (e.g. `equals(0.20)` "80.20 → 80.60 over 2 weeks"; `equals(0.18)` "(78.50 − 76.50)/11"). Exceptions (fixture-building only, not assertions): `_createWorkoutSummary` uses production `roundToTwoDecimals` (`pace_assessment_calculator_test.dart:55-69`); the recency loop builds week keys with `WeekDateUtils.toIsoDateString` (`weekly_progress_calculator_test.dart:237`). Fixture `_createWeightSummary` sets every entry to the supplied average, so the averaging code is bypassed.

| Edge case | Covered by | Gap |
|---|---|---|
| Single weigh-in assessed week | — | No `loggedDaysCount: 1` feeding pace; mean of one value not exercised |
| 3-day / 7-day week | `pace_assessment_calculator_test.dart:477` (3-day partial current), 7-day default | Average passed in directly; weighting/averaging untested |
| Outlier day | — | No tests, no implementation |
| Boundaries via `computeBaselineStatus` | 0.0, −0.20 (`:132`); 0.01, 0.14 (`:149`); 0.15, 0.20, 0.25 (`:166`); 0.26, 0.50 (`:193`) | No rounding-induced boundary (raw 0.2549/0.2550, 0.1449/0.1450); no non-default target; boundaries never tested end-to-end through `evaluateEligibility` |
| AI vs baseline status | `pace_assessment_ai_data_source_test.dart:209` (unknown → baseline) | No test for valid-but-non-adjacent AI override |
| <2 prior weeks | calculator `:353` (0/0/1 prior), stale latest `:436`; VM `pace_assessment_view_model_test.dart:418`; widget `pace_assessment_card_test.dart:151` (title says 4 messages vs 5 reasons — body unverified) | — |
| Gap week | `weekly_progress_calculator_test.dart:176`; calculator `:477` | No VM/widget test; gap-interpolated pace not flagged |
| Zero-entry week filter | — | `loggedDaysCount <= 0` filter (calculator `:255`) untested |
| Weekly-progress vs assessment pace consistency | — | Untested |
| `groupEntriesByIsoWeek` (mean, same-day dedupe) | indirectly `weight_remote_data_source_test.dart:96` (mid-week only) | No dedicated domain test |
| Near-midnight / UTC± offsets / ISO week 53 / DST | `week_date_utils_test.dart:81,101,115` (Mon/Sun, month, Dec 28 → Jan 3), all `DateTime.utc` midnight | All missing; `refNow = DateTime.utc(2026,10,14,15,30)` everywhere |
| `WorkoutDto.toEntity` near midnight; `groupWorkoutsByIsoWeek` | `workout_repository_impl_test.dart:133,163-177` (local noon only) | No boundary test; tests TZ-independent only because they use noon |
| Interrupted import | `workout_repository_impl_test.dart:272` (mid-pagination error → failure) | No 429 / page-timeout test for `fetchWorkoutsPage`; truncation at cap asserted as success |
| Error vs "0" rendering | VM: `workout_progress_view_model_test.dart:190,211`; `pace_assessment_view_model_test.dart:303` | No widget test of KPI "Sync error" / "Not connected" / Outdated; `hasAnyWorkoutInWindow` unused |

Fakes (`test/test_helpers/fakes/`): `FakeWorkoutRepository` supports `getWorkoutsFailure`, one-shot `nextFailure`, and a `getWorkoutsCompleter`, but returns a whole `Result` — mid-pagination failures need the mocktail `WorkoutRemoteDataSource` mock as in the repository test.

## Code References

- `lib/features/dashboard/domain/calculators/pace_assessment_calculator.dart:66,69-83,85-181,255,276-301,314` — window, baseline status, eligibility, pace, partial flag
- `lib/features/dashboard/data/datasources/pace_assessment_ai_data_source.dart:114-122,185,316-369` — prompt guardrail and hybrid status resolution
- `lib/features/dashboard/domain/calculators/weekly_progress_calculator.dart:14,61-75,89-109,127-148` — KPI pace, slots
- `lib/features/weight/domain/models/weekly_weight_summary_entity.dart:23-98` — weekly mean and dedupe
- `lib/core/utils/week_date_utils.dart:8-10,48-58,94-96` — date-only week math, rounding
- `lib/features/workout/data/models/workout_dto.dart:201-210` — `toLocal()` date derivation
- `lib/features/workout/data/repositories/workout_repository_impl.dart:142-207` — cutoff, pagination, cap, error mapping
- `lib/features/dashboard/presentation/widgets/dashboard_kpi_row.dart:166-190` — workouts tile states
- `lib/features/dashboard/presentation/view_models/dashboard_view_model.dart:26,50-76,112` — clock, workout status mapping
- `lib/features/dashboard/presentation/view_models/pace_assessment_view_model.dart:382-472` — upstream error vs eligibility
- `lib/core/providers/clock_provider.dart:8` — injectable clock
- `.github/workflows/ci.yml:113` — `flutter test --coverage`, no TZ

## Architecture Insights

- Domain calculators are pure and take `now`, so table-driven unit tests with hand-computed oracles are cheap for status, window and gap logic.
- The user-visible status passes through a non-deterministic AI step whose guardrail is advisory. A deterministic check of the final status is only possible at the resolver boundary (`_resolveHybridStatus`), which is static and testable with a canned JSON response.
- Timezone sensitivity is concentrated in one place (`WorkoutDto.toEntity` `toLocal()`) plus `now` sources; the rest is date-only.

## Historical Context (from prior changes)

- `context/changes/contextual-pace-assessment/plan.md:28,101,122,447-448` — decided eligibility (assessed week + ≥2 earlier recorded ISO weeks in 12-week window, non-adjacent allowed) and the four baseline boundaries; *supported* by current code.
- `context/changes/contextual-pace-assessment/research.md:77-78` — flagged threshold and continuity rules as open; the plan settled thresholds but left continuity/minimum-days unspecified (still true).
- `context/archive/2026-10-12-weekly-progress-overview/plan.md:11-12,30` and `plan-brief.md:26-27,70` — weight UTC-normalized vs workout localDate (*partial*, see §2); KPI `—` + subtitle for non-loaded states and Outdated badges (*supported* for chart card; KPI does not show Outdated).
- `context/changes/import-workout-progress/plan.md:24,481` — 12-week cutoff and 15-page cap; no decision on signalling truncation.
- `context/changes/dashboard-ui-contract/` — contains no documents.

## Related Research

- `context/changes/contextual-pace-assessment/research.md`

## Open Questions

1. **Oracle source**: PRD Open Questions 1 and 3 are still `Block: yes`. Should Phase 1 treat the `contextual-pace-assessment` plan's rule (boundaries + eligibility) as the specification for hand-computed oracles, and should the PRD be updated to record it?
2. **AI override**: is it intended that a valid AI status can replace the baseline without an adjacency/near-boundary check? If not, the test should assert the guardrail and a code change is required; if yes, risk #1 tests can only assert the baseline and the resolver's fallback.
3. **Single-weigh-in / partial assessed week**: is a 1-day current week acceptable as the assessed week (current behaviour), or should it yield an incomplete state? Tests should document whichever is decided.
4. **Rounding before comparison**: intended? A table row at raw 0.2549 / 0.2550 will pin it.
5. **TZ strategy for tests**: process-level `TZ` runs in CI vs a code seam in `WorkoutDto.toEntity` — the plan must pick one (CLAUDE.md forbids authoring CI YAML in this lesson, which favours a seam or UTC-instant inputs).
6. **Import truncation and stale KPI**: should the 15-page cap and a failed refresh be surfaced as incomplete/outdated? Currently success/unmarked.
7. **Hevy `start_time` format** (offset vs `Z` vs none) not verified against the real API.
