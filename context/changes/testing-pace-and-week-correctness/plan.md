# Test Rollout Phase 1 — Pace Status and Week Correctness Implementation Plan

## Overview

Rollout Phase 1 of `context/foundation/test-plan.md` (§3 row 1) covers risks **#1** (wrong pace status), **#3** (week/timezone misassignment) and **#4** (thin or missing data shown as confident). It adds unit, view-model and widget tests. Expected values are hand-computed from the rule decided in `context/changes/contextual-pace-assessment/plan.md`, and fixtures start from raw weigh-ins. Behaviour that is wrong but accepted for now is pinned with characterization tests named `KNOWN GAP` and recorded in test-plan §6.6. The only production change is an optional timezone-converter parameter on `WorkoutDto.toEntity`, which keeps its current default.

## Current State Analysis

From `research.md`, verified against the code at `c23f06a`:

- **Status rule** (`lib/features/dashboard/domain/calculators/pace_assessment_calculator.dart:69-83`): `pace <= 0` → stagnant, `pace < min` → tooSlow, `pace <= max` → onTarget, otherwise tooFast. Today it is tested only by calling `computeBaselineStatus` with a literal pace (`test/.../pace_assessment_calculator_test.dart:131-210`). It is never tested end-to-end through `evaluateEligibility`.
- **The averaging code is bypassed in tests.** `_createWeightSummary` (`pace_assessment_calculator_test.dart:13`) gives every entry the supplied average, so `WeeklyWeightSummaryEntity.groupEntriesByIsoWeek` (`lib/features/weight/domain/models/weekly_weight_summary_entity.dart:23-98`) is never exercised on the pace path.
- **Double rounding**: the weekly mean is rounded to 2 dp (`weekly_weight_summary_entity.dart:77-80`), and pace is rounded to 2 dp before comparison (`pace_assessment_calculator.dart:276-301`, `lib/core/utils/week_date_utils.dart:94-96`).
- **AI override**: `_resolveHybridStatus` (`lib/features/dashboard/data/datasources/pace_assessment_ai_data_source.dart:356-369`) returns any valid AI label. The adjacency rule exists only in the prompt (`:114-122`). The single existing test covers the unknown-label fallback (`pace_assessment_ai_data_source_test.dart:209`).
- **Timezone**: weight dates are local calendar dates. Workouts derive `localDate` via `DateTime.parse(startTime).toLocal()` in `WorkoutDto.toEntity` (`lib/features/workout/data/models/workout_dto.dart:201-221`), the only dependency on the process timezone. Week tests use only `DateTime.utc` midnights (`test/core/utils/week_date_utils_test.dart:80-131`), and workout tests use local noon (`workout_repository_impl_test.dart:133,163-177`). CI runs in UTC (`.github/workflows/ci.yml:113`).
- **Thin data**: eligibility is decided in the calculator (`:85-181`) in this order: target → workouts configured → workouts in window → recent assessed week and ≥2 prior weeks → non-null pace. The KPI tile renders `—` + "Sync error" on `error` (`lib/features/dashboard/presentation/widgets/dashboard_kpi_row.dart:166-190`), but no widget test pins it. The 15-page cap returns success with no flag (`workout_repository_impl.dart:154-172`), and the existing test at `workout_repository_impl_test.dart:229` locks that in.

## Desired End State

- A table of hand-computed example weeks, built from raw `WeightEntryEntity` lists, passes through `groupEntriesByIsoWeek` → `evaluateEligibility`. Each row yields the expected `baselineStatus` and `currentPaceKgPerWeek`, including rounding-onto-boundary rows and a non-default target.
- The resolver's full baseline × AI-label behaviour is pinned. Non-adjacent pass-through is a named `KNOWN GAP`.
- Sun 23:30 / Mon 00:30 under UTC+2 and UTC−5, plus the ISO week 53 → 2027 boundary, land in the hand-stated ISO week on both the weight and workout paths. The two paths agree, and the divergence after a device timezone change is pinned. The tests pass in any machine timezone.
- Thin-data edges (1 vs 2 prior weeks, stale latest week, window edge, zero-entry week, gap interpolation, 1-day week) are pinned at calculator level. The view-model and widget tests assert the **rendered** value ("—"/"Sync error", "Not connected", "0", the ineligible copy). Truncation and the stale KPI count are pinned as `KNOWN GAP`.
- Test-plan §6.1, §6.2 and §6.6 describe the patterns that shipped. PRD Open Question 1 records the decided rule.

Verify with: `flutter test`, `flutter analyze --fatal-infos --fatal-warnings`, `dart format --set-exit-if-changed lib test`, and the Phase 3 files run under `TZ=America/New_York` and `TZ=Asia/Kolkata`.

### Key Discoveries:

- **Probed in Dart 2026-12-05 (scratch script)**: `(80.29−80.00)/2` → 0.15 (onTarget, raw 0.145 < min), `(80.51−80.00)/2` → 0.26 (tooFast), and mean of `[80.14, 80.15]` → 80.15 → pace 0.15 (onTarget). These match decimal half-up at the status boundaries. Off-boundary binary drift exists: `(80.49−80.00)/2` → **0.24** in code where decimal half-up gives 0.25, and `(80.27−80.00)/2` → 0.13 where decimal gives 0.14. Neither flips a status at the default target.
- `WorkoutDto.toEntity` puts the parsed instant into `startTime`/`endTime` unchanged. Only `localDate`/`localDateIso` depend on the local conversion, so the seam affects nothing else.
- `FakeWorkoutRepository` returns a whole `Result` (with `nextFailure` / `getWorkoutsFailure`). Mid-pagination failures still need the mocktail `WorkoutRemoteDataSource`, as in `workout_repository_impl_test.dart:272`.
- 2026 has 53 ISO weeks: week 53 runs Mon 2026-12-28 to Sun 2027-01-03. At Mon 2027-01-04 00:30 in UTC+2 the instant is `2027-01-03T22:30Z`, so grouping on the UTC date would misplace it.

## What We're NOT Doing

- **Not enforcing the AI adjacency guardrail** (decision: pin + flag). A follow-up change owns it, and its tests will flip the `KNOWN GAP` rows.
- **Not adding a truncation flag or a KPI Outdated marker** (decision: pin + flag), for the same reason: they belong to a follow-up change.
- **No minimum-days rule for the assessed week.** A 1-day week stays eligible (pinned), and PRD Open Q3 stays open for the sparse-data minimum.
- **No change to rounding-before-comparison.** It is intended and pinned.
- **Hevy `start_time` format** (research Q7) is not verified against the real API. Fixtures use explicit `Z`/offset strings only. Deferred.
- No CI YAML, hooks, e2e or `fl_chart` rendering tests (lesson boundaries, test-plan §7). No DST-transition tests: the seam uses fixed offsets.
- No changes to the existing `computeBaselineStatus` literal tests or the `week_date_utils_test` cases. They are extended, not duplicated.

## Implementation Approach

The phases are ordered by risk priority × cost/signal: pure-calculator tables first (cheapest, highest signal for #1), then the resolver, then the timezone seam, then the view-model/widget layer for #4, then docs. Every test sub-phase follows these oracle rules:

1. **Expected values are literals written from the plan rule with decimal arithmetic in a comment** (e.g. `// (80.29 − 80.00) / 2 = 0.145 → 0.15 half-up → onTarget (min inclusive)`). No production helper (`roundToTwoDecimals`, `computeBaselineStatus`, `toIsoDateString`, `startOfIsoWeekUtc`) may build an expected value. Week keys are literal strings.
2. **Fixtures start from raw `WeightEntryEntity` lists** and go through `groupEntriesByIsoWeek`. The one exception is the `loggedDaysCount <= 0` filter test, which needs a summary that grouping can't produce; it carries a comment explaining why.
3. **A `KNOWN GAP` characterization** asserts the current behaviour. Its test name starts with `KNOWN GAP:`, says what the intended behaviour would be, and cites the follow-up. Phase 5 lists each one in §6.6.
4. **Binary rounding drift**: if a row's decimal oracle disagrees with the code only because of binary float, assert the actual pace and keep the status assertion. Name the row `KNOWN GAP: binary rounding`. Never quietly rewrite the oracle.
5. **Fixed clock**: `now = DateTime.utc(2026, 10, 14, 15, 30)` (Wed). Current week `2026-10-12`, previous `2026-10-05`, 12-week window start `2026-07-27`. Default target `0.15–0.25`.

---

## Phase 1: Pace status end-to-end (risk #1)

### Overview

Prove that hand-computed example weeks yield the rule's status when they go through averaging → pace → eligibility, rather than only through the boundary helper.

### Changes Required:

#### 1. Raw-entry fixture helpers

**File**: `test/features/dashboard/domain/calculators/pace_assessment_calculator_test.dart`

**Intent**: Add a helper that builds a week's summaries from explicit `(dateIso, weightKg)` pairs via `WeeklyWeightSummaryEntity.groupEntriesByIsoWeek`, so tests exercise the real mean. Keep `_createWeightSummary` for the existing tests.

**Contract**: The helper takes literal date strings and kg values, sets `date` from a literal `DateTime.utc(y, m, d)`, and sets `updatedAt` to a fixed instant. It must not call `WeekDateUtils` to derive dates.

#### 2. End-to-end status table

**File**: same file, new `group('evaluateEligibility — hand-computed status table (risk #1)')`

**Intent**: Build a table-driven test. Unless a row says otherwise, prior weeks are `2026-09-28` = 7×79.80 and `2026-10-05` = 7×80.00, the assessed week is current week `2026-10-12`, and the target is 0.15–0.25. Assert `baselineStatus`, `currentPaceKgPerWeek`, `assessedWeek.loggedWeightDaysCount` and `isPartialWeek`.

**Contract**: The rows (oracle = plan rule, decimal arithmetic):

| Row | Assessed-week weigh-ins | Mean | Pace | Status |
|---|---|---|---|---|
| single weigh-in | 10-13: 80.20 | 80.20 | 0.20 | onTarget, days 1, partial |
| 3-day | 80.10, 80.30, 80.20 | 80.20 | 0.20 | onTarget, days 3, partial |
| 7-day full (assessed = previous week 10-05; priors 09-21 79.80, 09-28 80.00) | 80.0…80.6 step 0.1 | 80.30 | 0.30 | tooFast, days 7, not partial |
| outlier day | 6×80.10 + 1×81.50 | 80.30 | 0.30 | tooFast (no outlier handling; without the outlier 0.10 → tooSlow) |
| zero | 80.00 | 80.00 | 0.00 | stagnant |
| negative | 79.90 | 79.90 | −0.10 | stagnant |
| below min | 80.14 | 80.14 | 0.14 | tooSlow |
| exact min | 80.15 | 80.15 | 0.15 | onTarget (min inclusive) |
| exact max | 80.25 | 80.25 | 0.25 | onTarget (max inclusive) |
| above max | 80.26 | 80.26 | 0.26 | tooFast |
| mean rounds onto min | 80.14, 80.15 | 80.145 → 80.15 | 0.15 | onTarget (raw 0.145 < min) |
| mean rounds above max | 80.25, 80.26 | 80.255 → 80.26 | 0.26 | tooFast |
| pace rounds onto min (gap: priors 09-21 79.80, 09-28 80.00, no 10-05) | 80.29 | 80.29 | 0.29/2 = 0.145 → 0.15 | onTarget |
| pace rounds above max (same gap) | 80.51 | 80.51 | 0.51/2 = 0.255 → 0.26 | tooFast |
| binary drift probe (same gap) | 80.49 | 80.49 | decimal 0.245 → 0.25; code 0.24 | onTarget — `KNOWN GAP: binary rounding` on the pace value |
| non-default target 0.30–0.50 | 80.40 | 80.40 | 0.40 | onTarget (default target would say tooFast) |
| non-default target 0.30–0.50 | 80.25 | 80.25 | 0.25 | tooSlow (default would say onTarget) |

#### 3. Weekly-mean domain tests

**File**: `test/features/weight/domain/models/weekly_weight_summary_entity_test.dart` (new; mirrors the `lib/` layout)

**Intent**: Pin the mean directly: a single entry, an unweighted mean of 3 values, rounding half-up of a 2-entry mean (80.145 → 80.15), same-day dedupe keeping the later `updatedAt` (and on a tie, the later input entry), and a Sunday vs the next Monday landing in different weeks.

**Contract**: Uses literal week keys and literal means only.

#### 4. Pace consistency across calculators

**File**: `test/features/dashboard/domain/calculators/weekly_progress_calculator_test.dart`

**Intent**: For two table inputs (3-day current week, gap week), assert that `WeeklyProgressCalculator`'s `currentPaceKgPerWeek` equals the same hand-computed literal as the assessment. This proves the KPI pace and the status pace cannot disagree for those inputs.

**Contract**: The expected value is the same literal used in the table, not one calculator's output fed to the other.

**Per-test record** (applies to items 2–4):
- **Behaviour asserted**: the user-visible baseline status and pace for realistic weeks, computed from raw weigh-ins.
- **Regression caught**: a change to averaging, weighting, rounding order, boundary inclusivity or target plumbing.
- **Research source**: research §1, §4 audit rows "Single weigh-in", "3/7-day", "Outlier", "Boundaries", "Weekly-progress vs assessment".
- **Edge/boundary**: exact min/max/zero, values that round onto a boundary, binary drift, a non-default target.
- **Anti-pattern avoided**: oracle copied from the calculator; fixtures that pass the weekly average in directly.

### Success Criteria:

#### Automated Verification:

- Status table and weekly-mean tests pass: `flutter test test/features/dashboard/domain/calculators/ test/features/weight/domain/`
- No production helper builds an expected value in the new tests: `grep -nE "expect\(.*(roundToTwoDecimals|computeBaselineStatus|toIsoDateString|startOfIsoWeekUtc)" test/features/dashboard/domain test/features/weight/domain` returns nothing
- Analyzer and format clean: `flutter analyze --fatal-infos --fatal-warnings && dart format --set-exit-if-changed lib test`

#### Manual Verification:

- Reviewer spot-checks three table rows' arithmetic comments against the `contextual-pace-assessment` plan rule

**Implementation Note**: After automated verification passes, pause for manual confirmation before Phase 2.

---

## Phase 2: AI status override characterization (risk #1)

### Overview

Pin what the user-visible status can be when the AI's label differs from the baseline, so the gap is explicit and the follow-up guardrail has tests ready to flip.

### Changes Required:

#### 1. Resolver table

**File**: `test/features/dashboard/data/datasources/pace_assessment_ai_data_source_test.dart`

**Intent**: Add a table over all 4 baselines × 4 valid AI labels (16 rows) through `generateAssessment`, with a mocked `generateJson` returning `buildValidAiJson(status: …)`. Assert `dto.status` and `dto.baselineStatus`. Group rows by distance on the scale stagnant → tooSlow → onTarget → tooFast. Same or adjacent labels are asserted as accepted (intended). Distance ≥ 2 rows (e.g. baseline stagnant → AI tooFast) are named `KNOWN GAP: non-adjacent AI label replaces baseline (guardrail is prompt-only)` and assert the AI label is shown. Also add `' tooFast '` (trimmed → accepted), a non-string `42` → baseline, and a missing `status` key → baseline, alongside the existing unknown-string test.

**Contract**: Uses the existing `buildInput` / `buildValidAiJson` helpers. No production change.

**Per-test record**:
- **Behaviour asserted**: the exact set of statuses a user can see for each baseline.
- **Regression caught**: the resolver silently trusting malformed labels. Once the follow-up lands, the gap rows fail and must be flipped.
- **Research source**: research §1 "AI override", Summary bullet 2, open question 2.
- **Edge/boundary**: whitespace, non-string, missing key, maximum distance (stagnant ↔ tooFast).
- **Anti-pattern avoided**: assuming the deterministic baseline is the status users see.

### Success Criteria:

#### Automated Verification:

- Resolver table passes: `flutter test test/features/dashboard/data/datasources/pace_assessment_ai_data_source_test.dart`
- Every non-adjacent row is named as a known gap: `grep -c "KNOWN GAP: non-adjacent" test/features/dashboard/data/datasources/pace_assessment_ai_data_source_test.dart` ≥ 1 (a parametrised name covering the 6 distance-≥2 rows)

---

## Phase 3: ISO-week and timezone assignment (risk #3)

### Overview

Add a small seam so the instant → local conversion is testable in any machine timezone. Then prove that near-midnight and year-boundary entries land in the hand-stated ISO week on both paths, and that the paths agree.

### Changes Required:

#### 1. Conversion seam

**File**: `lib/features/workout/data/models/workout_dto.dart`

**Intent**: Let tests supply the local-time conversion instead of relying on the process timezone. Production callers stay unchanged.

**Contract**: `WorkoutEntity toEntity({DateTime Function(DateTime instant)? toLocalTime})`, defaulting to `(i) => i.toLocal()`. Only `localDate`/`localDateIso` use it, and `startTime`/`endTime` keep the parsed instant. The doc comment says the parameter is a test seam. Run `build_runner` only if freezed regeneration is required (a method on the class body should not require it).

#### 2. DTO boundary tests

**File**: `test/features/workout/data/models/workout_dto_test.dart` (new)

**Intent**: Use fixed-offset converters `(i) => i.toUtc().add(Duration(hours: 2))` and `(i) => i.toUtc().subtract(Duration(hours: 5))`. Assert `localDateIso` and the week from `groupWorkoutsByIsoWeek` for these instants:

| Local event | Offset | `start_time` instant | localDateIso | ISO week (Monday) |
|---|---|---|---|---|
| Sun 2026-10-11 23:30 | +2 | `2026-10-11T21:30:00Z` | 2026-10-11 | 2026-10-05 |
| Mon 2026-10-12 00:30 | +2 | `2026-10-11T22:30:00Z` | 2026-10-12 | 2026-10-12 |
| Sun 2026-10-11 23:30 | −5 | `2026-10-12T04:30:00Z` | 2026-10-11 | 2026-10-05 |
| Mon 2026-10-12 00:30 | −5 | `2026-10-12T05:30:00Z` | 2026-10-12 | 2026-10-12 |
| Sun 2027-01-03 23:30 (ISO week 53) | −5 | `2027-01-04T04:30:00Z` | 2027-01-03 | 2026-12-28 |
| Mon 2027-01-04 00:30 | +2 | `2027-01-03T22:30:00Z` | 2027-01-04 | 2027-01-04 |

Add one row with an explicit-offset string `2026-10-12T00:30:00+02:00` to show that parsing honours the offset.

#### 3. Weight ↔ workout agreement and timezone-change characterization

**File**: `test/features/dashboard/domain/calculators/weekly_progress_calculator_test.dart` (new group)

**Intent**: For each table row, build a weight entry on the same local date (literal) and a workout via the DTO with the matching converter. Run `WeeklyProgressCalculator` with the fixed `now` and assert both land in the same week slot with the literal Monday. Then add a characterization: a weight logged at Mon 2026-10-12 00:30 (+2) keeps date `2026-10-12`. The same Hevy instant re-mapped after the device moves to −5 gives `2026-10-11`, so the workout moves to week `2026-10-05` while the weight stays in `2026-10-12`. Name it `documents divergence after device timezone change`; it is accepted behaviour, recorded in §6.6.

#### 4. Week-utils boundary additions

**File**: `test/core/utils/week_date_utils_test.dart`

**Intent**: Extend the existing groups instead of duplicating them. Add Sun 2027-01-03 → `2026-12-28` and Mon 2027-01-04 → `2027-01-04` (week 53 exit), plus a non-midnight UTC value (`DateTime.utc(2026,10,11,23,30)`) to show the time is ignored. Also add a **local** `DateTime(2026,10,11,23,30)` to pin that the calendar fields are used as-is, whatever the machine timezone.

**Per-test record** (items 2–4):
- **Behaviour asserted**: the ISO week a near-midnight entry belongs to, under both offsets, on both paths.
- **Regression caught**: someone switching to `toUtc()` grouping, dropping `toLocal()`, or computing the week from the instant.
- **Research source**: research §2 (predicted outcomes table, testability options), open question 5.
- **Edge/boundary**: Sun 23:30 / Mon 00:30, ±offsets, ISO week 53 → year boundary, a device timezone change.
- **Anti-pattern avoided**: tests that pass only in the CI timezone, and noon timestamps that never hit a boundary.

### Success Criteria:

#### Automated Verification:

- Timezone tests pass: `flutter test test/features/workout/data/models/workout_dto_test.dart test/core/utils/week_date_utils_test.dart test/features/dashboard/domain/calculators/weekly_progress_calculator_test.dart`
- Same files pass under non-UTC machine timezones: `TZ=America/New_York flutter test <same files>` and `TZ=Asia/Kolkata flutter test <same files>`
- Existing workout tests unchanged and green: `flutter test test/features/workout/`
- Analyzer and format clean: `flutter analyze --fatal-infos --fatal-warnings && dart format --set-exit-if-changed lib test`

#### Manual Verification:

- Reviewer confirms the `toEntity` diff is limited to the optional parameter and its default

---

## Phase 4: Thin and missing data (risk #4)

### Overview

Prove that thin history produces an ineligible or missing state at the calculator and view-model levels, and that failures render as failures and not as "0". Pin the three accepted gaps.

### Changes Required:

#### 1. Calculator sufficiency edges

**File**: `test/features/dashboard/domain/calculators/pace_assessment_calculator_test.dart` (new group, raw-entry fixtures)

**Intent**: Audit the existing cases at `:353` and `:436`, then add only what is missing. Assert reason and counts:
- 1 prior week (10-05 + current) → `insufficientWeightWeeks`, recorded 2, prior 1.
- 2 non-adjacent prior weeks (09-07, 09-21 + current) → eligible.
- Latest week 09-28 (two weeks old) → `insufficientWeightWeeks`.
- Window edge: weeks 07-20, 07-27 + current → prior 1, ineligible (07-20 is outside). Weeks 07-27, 08-03 + current → eligible.
- Zero-entry summary (built directly, with a comment) is ignored by the counts.
- Gap interpolation: priors 09-21 79.80, 09-28 80.00, current 80.60, no 10-05 → pace 0.30, tooFast, no gap flag in the input. `KNOWN GAP: gap-interpolated pace is presented as confident`.
- Workouts `Loaded` but zero in window → `noWorkoutsInWindow`, not a status.

#### 2. Pace view-model ordering and rendered ineligible copy

**Files**: `test/features/dashboard/presentation/view_models/pace_assessment_view_model_test.dart`, `test/features/dashboard/presentation/widgets/pace_assessment_card_test.dart`

**Intent**:
- **VM**: with an upstream workout error **and** weights that would be insufficient, the status is `error`, not `ineligible` (the error check runs first). With workouts loaded but empty, the status is `ineligible` with `noWorkoutsInWindow`.
- **Card**: audit the test at `:151` ("all 4 ineligibility messages" vs 5 reasons). Make it assert the rendered English text for `insufficientWeightWeeks` and `noWorkoutsInWindow`, and that no status label (on target / too fast / …) is rendered.

#### 3. Dashboard KPI rendered values

**Files**: `test/features/dashboard/presentation/widgets/dashboard_kpi_row_test.dart` (new), `test/features/dashboard/presentation/view_models/dashboard_view_model_test.dart`

**Intent**:
- **Widget**: pump `DashboardKpiRow` and find text inside `Key('dashboard_kpi_workouts_tile')`. `error` → `—` + "Sync error". `unconfigured` → `—` + "Not connected". `loaded` with 0 workouts → `0` + "this week". `loading` → `...`. Assert "0" is **absent** in the error case.
- **VM**: a gap week in the 12 slots has `averageWeightKg == null`, not 0. On a refresh failure after a successful load with 3 workouts this week, the workout state keeps the count, `isWorkoutOutdated` is true, and the KPI widget renders `3` with no outdated marker. That last case is `KNOWN GAP: stale KPI count after failed refresh`. Pin whatever fields the VM actually exposes, and read them before asserting.

#### 4. Import truncation and failure

**Files**: `test/features/workout/data/repositories/workout_repository_impl_test.dart`, `test/features/workout/data/datasources/workout_remote_data_source_test.dart`

**Intent**: Rename and extend the existing cap test at `:229` instead of duplicating it. Name: `KNOWN GAP: 15-page cap returns success with a partial list and no truncation flag`. Assert success, exactly 15 pages fetched, and 150 workouts. Add a 429 on a page → `ServerException` in the data-source test, and confirm the repository maps a mid-pagination error to failure with no partial list (the test at `:272` already covers this; audit it and extend only if the assertion lacks "no partial data").

**Per-test record** (items 1–4):
- **Behaviour asserted**: thin, failed or partial data is ineligible, missing or "Sync error". The known gaps are explicitly pinned.
- **Regression caught**: an ineligible path becoming a status; an error rendering "0"; a reordered error/eligibility check; a gap week shown as 0.
- **Research source**: research §3, §4 rows "<2 prior weeks", "Gap week", "Zero-entry week", "Interrupted import", "Error vs 0"; open question 6.
- **Edge/boundary**: 1 vs 2 prior weeks, the window edge, a stale latest week, zero-entry weeks, the 15-page cap, 429, a failed refresh after success.
- **Anti-pattern avoided**: happy-path-only fixtures; asserting only that a state exists without checking the rendered value.

### Success Criteria:

#### Automated Verification:

- Thin-data tests pass: `flutter test test/features/dashboard/ test/features/workout/`
- Known gaps are named: `grep -rn "KNOWN GAP" test/` lists the gap-interpolation, stale-KPI and truncation tests (plus Phase 1–2 entries)
- Full suite green: `flutter test`
- Analyzer and format clean: `flutter analyze --fatal-infos --fatal-warnings && dart format --set-exit-if-changed lib test`

#### Manual Verification:

- Reviewer confirms each new widget test asserts rendered text, not only a status enum

---

## Phase 5: Cookbook and docs

### Overview

Turn what shipped into the canonical "how do I add a test for X" guidance, and record the decided rule.

### Changes Required:

#### 1. Test-plan cookbook

**File**: `context/foundation/test-plan.md`

**Intent**: Replace the TBD placeholders:
- **§6.1**: the location (`test/features/dashboard/domain/calculators/`), the raw-entry fixture helper, the table-row shape with an arithmetic comment, the oracle rules (literal values from the plan rule, no production helpers), the fixed `now`, the timezone pattern (`toLocalTime` converter with fixed offsets, local-date weight entries, the `TZ=… flutter test` check), and the run command.
- **§6.2**: the "ineligible/missing, not a status" pattern at calculator → VM → widget, asserting rendered text; the `KNOWN GAP:` naming convention; the run command.
- **§6.6**: Phase 1 notes. List the known gaps (non-adjacent AI override, gap-interpolated pace, 1-day assessed week, stale KPI count, 15-page truncation, binary rounding drift, divergence after a device timezone change) with their test names. Name the follow-up change for the AI guardrail and the truncation/stale-KPI signalling. Note that Hevy `start_time` format verification is deferred.

**Contract**: Edit only §6.1, §6.2 and §6.6. §1–§5 stay frozen, and the §3 status is advanced by `/10x-test-plan`, not by this phase.

#### 2. PRD Open Question 1 note

**File**: `context/foundation/prd.md`

**Intent**: Under Open Question 1, add a short note (in Polish, to match the PRD) that the rule decided in `context/changes/contextual-pace-assessment/plan.md` is now pinned by tests, with the four boundaries. Mark it `Block: no` (decided). Leave Open Question 3 open for the minimum-days rule.

**Contract**: Edit only the Open Questions item 1 line(s).

### Success Criteria:

#### Automated Verification:

- No TBD left in the shipped sections: `awk '/^### 6.1/,/^### 6.3/' context/foundation/test-plan.md | grep -c TBD` returns 0
- §6.6 lists every known gap: each `KNOWN GAP:` test name from `grep -rn "KNOWN GAP" test/` appears in §6.6

#### Manual Verification:

- §6.1/§6.2 read as a standalone recipe a new contributor could follow
- The PRD Open Q1 wording matches the plan rule (min inclusive, max inclusive, ≤0 stagnant)

---

## Testing Strategy

### Unit Tests:

- Calculator status table (Phase 1), weekly mean (Phase 1), resolver table (Phase 2), DTO/week timezone tables (Phase 3), sufficiency edges (Phase 4).

### Integration Tests:

- View-model tests with existing fakes (`FakeWorkoutRepository`, `FakeWeightRepository`, `FakeGainTargetRepository`) and a `ProviderContainer`, plus widget tests via `test/test_helpers/pump_app.dart` (Phase 4).

### Manual Testing Steps:

1. Spot-check three Phase 1 arithmetic comments against the plan rule.
2. Review the `toEntity` diff.
3. Read §6.1/§6.2 as a newcomer.

## References

- Research: `context/changes/testing-pace-and-week-correctness/research.md`
- Test plan: `context/foundation/test-plan.md` §2 (#1, #3, #4), §3 row 1, §6
- Oracle source: `context/changes/contextual-pace-assessment/plan.md:28,101,122`
- Prior timezone decision: `context/archive/2026-10-12-weekly-progress-overview/plan.md:11-12`
- Import cap decision: `context/changes/import-workout-progress/plan.md:24,481`

## Progress

> Convention: `- [ ]` pending, `- [x]` done. Append ` — <commit sha>` when a step lands. Do not rename step titles. See `references/progress-format.md`.

### Phase 1: Pace status end-to-end (risk #1)

#### Automated

- [x] 1.1 Status table and weekly-mean tests pass — b48e439
- [x] 1.2 No production helper builds an expected value in the new tests — b48e439
- [x] 1.3 Analyzer and format clean — b48e439

#### Manual

- [x] 1.4 Reviewer spot-checks three table rows' arithmetic comments against the plan rule — b48e439

### Phase 2: AI status override characterization (risk #1)

#### Automated

- [x] 2.1 Resolver table passes — ea14e53
- [x] 2.2 Every non-adjacent row is named as a known gap — ea14e53

### Phase 3: ISO-week and timezone assignment (risk #3)

#### Automated

- [x] 3.1 Timezone tests pass — 9ce458b
- [x] 3.2 Same files pass under non-UTC machine timezones — 9ce458b
- [x] 3.3 Existing workout tests unchanged and green — 9ce458b
- [x] 3.4 Analyzer and format clean — 9ce458b

#### Manual

- [x] 3.5 Reviewer confirms the toEntity diff is limited to the optional parameter and its default — 9ce458b

### Phase 4: Thin and missing data (risk #4)

#### Automated

- [x] 4.1 Thin-data tests pass — faac754
- [x] 4.2 Known gaps are named — faac754
- [x] 4.3 Full suite green — faac754
- [x] 4.4 Analyzer and format clean — faac754

#### Manual

- [x] 4.5 Reviewer confirms each new widget test asserts rendered text, not only a status enum — faac754

### Phase 5: Cookbook and docs

#### Automated

- [x] 5.1 No TBD left in the shipped sections — a2c040b
- [x] 5.2 §6.6 lists every known gap — a2c040b

#### Manual

- [x] 5.3 §6.1/§6.2 read as a standalone recipe — a2c040b
- [x] 5.4 PRD Open Q1 wording matches the plan rule — a2c040b
