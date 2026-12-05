# Test Plan

> Phased test rollout for this project. Strategy is frozen at the top
> (§1–§5); cookbook patterns at the bottom (§6) fill in as phases ship.
> Read before writing any new test.
>
> Refresh: re-run `/10x-test-plan --refresh` when stale (see §8).
>
> Last updated: 2026-12-05

## 1. Strategy

Tests follow three non-negotiable principles for this project:

1. **Cost × signal.** The cheapest test that gives a real signal for the
   risk wins. Do not promote to e2e because e2e "feels safer." Do not put a
   vision model on top of a deterministic visual diff that already catches
   the regression.
2. **User concerns are first-class evidence.** Risks anchored in "the
   team is worried about X, and the failure would surface somewhere in
   <area>" carry the same weight as PRD lines or hot-spot data.
3. **Risks are scenarios, not code locations.** This plan documents *what
   could fail* and *why we believe it's likely* — drawn from documents,
   interview, and codebase *signal* (churn, structure, test base). It does
   NOT claim to know which line owns the failure. That knowledge is
   produced by `/10x-research` during each rollout phase. If the plan and
   research disagree about where the failure lives, research is the
   ground truth.

This project already has a meaningful suite (51 test files across
features). Every rollout phase **fills gaps against a risk**; it does not
rebuild or duplicate existing tests. Research must audit what the existing
tests actually assert before planning new ones.

Hot-spot scope used for likelihood weighting: `lib/` (excluding generated
`*.g.dart`, `*.freezed.dart`, and `l10n/`). The 30-day window had 1 commit,
so the 90-day window (56 commits) was used instead.

## 2. Risk Map

The top failure scenarios this project must protect against, ordered by
risk = impact × likelihood. Risks are failure scenarios in user / business
terms, not test names. The Source column cites the *evidence that surfaced
this risk* — never a specific file as "where the failure lives" (that is
research's job, see §1 principle #3).

| # | Risk (failure scenario) | Impact | Likelihood | Source (evidence — not anchor) |
|---|-------------------------|--------|------------|--------------------------------|
| 1 | Dashboard reports the wrong pace status (e.g. "on target" while gaining too fast) because a week with few weigh-ins or a partial week skews the average | High | High | interview Q1, Q3, Q4; PRD §Success Criteria/Guardrails ("averages and trends computed correctly"), §Non-Functional Requirements (four statuses); roadmap S-07 Risk; change `contextual-pace-assessment/plan.md` (status boundaries and eligibility rule decided there while PRD Open Questions 1 and 3 remain open — this is the oracle source); hot-spot dir `lib/features/dashboard/presentation` (22 file changes/90d) |
| 2 | After logout or account switch, the next account sees the previous user's cached weights, Hevy key, gain target, or stored assessment | High | High | interview Q2 (burned before); open changes `clean-up-local-storage-logout`, `delete-heavy-key-logout`; hot-spot dir `lib/features/auth/presentation` (43 file changes/90d) |
| 3 | A weigh-in or workout near a week/timezone boundary lands in the wrong ISO week, distorting averages and week comparisons | High | Medium | interview Q4; archive `2026-10-12-weekly-progress-overview/plan.md` (weights and workouts both grouped by device-local calendar date; "UTC-normalized" there is a storage convention — backport from Phase 1 research: real exposure is a device timezone change between logging and workout re-import, plus untested near-midnight cases); roadmap S-02 Risk |
| 4 | Thin or missing data (fewer than two prior weeks, gap weeks, interrupted workout import) yields a confident status instead of a clearly marked missing/incomplete state | High | Medium | PRD §Guardrails ("missing data clearly marked"), US-01 AC, Open Question 3 (blocking); roadmap S-06 and S-07 Risk; interview Q4 |
| 5 | Abuse: an authenticated user reads or writes another account's data, or writes values the client would reject, because backend rules are not enforced as intended | High | Low | PRD §Access Control, §Non-Functional Requirements; roadmap F-01 (per-user Realtime Database security rules); test-base profile: no rules tests exist |
| 6 | Editing or deleting a past weigh-in leaves averages, pace, or the stored assessment stale, so the weekly decision rests on old numbers | Medium | Medium | roadmap S-03 Risk; archive `2026-10-11-correct-weight-entry/plan.md` (confirmed mutations must refresh derived weekly data) |

### Risk Response Guidance

| Risk | What would prove protection | Must challenge | Context `/10x-research` must ground | Likely cheapest layer | Anti-pattern to avoid |
|------|-----------------------------|----------------|--------------------------------------|-----------------------|-----------------------|
| #1 | Hand-computed example weeks derived from the pace rule decided in the `contextual-pace-assessment` plan (PRD Open Q1 still open) yield the correct status, including a single-weigh-in week, a 3/7-day week, an outlier day, values exactly on target boundaries and values that round onto a boundary; the status the user finally sees cannot drift arbitrarily from the deterministic rule when the AI step returns a different label | "Existing calculator tests are green, so the status is correct"; "the deterministic baseline is the status users see" (the AI step can replace it) | Actual status formula and boundaries; how partial weeks are weighted; what existing calculator tests assert | Unit (table-driven) | Expected values copied from the calculator implementation (oracle problem) |
| #2 | After logout then login as account B, no account-A data is observable in memory, secure storage, or session-cached state | "Logout clears everything because sign-out succeeded" | Inventory of session-cached state and local stores; teardown ordering on logout | Provider-container test with fakes | Asserting only on auth state, not on downstream data |
| #3 | Entries at Sunday 23:30 / Monday 00:30 local time, under UTC+ and UTC− offsets, fall into the expected ISO week (including ISO week 53 / year boundary); weight and workout weeks agree, and the behaviour after a device timezone change is documented by a test | "UTC normalization makes week grouping timezone-safe" (dates are local calendar dates; only the workout import converts an instant to local time) | How weight dates vs workout dates are mapped to weeks | Unit | Tests that pass only in the CI machine's timezone |
| #4 | With fewer than two prior weeks or a gap week, the dashboard shows a missing/incomplete state rather than a status; an interrupted import is not shown as "0 workouts" (already true on first load — research); a truncated import, a stale workout count after a failed refresh, and a 1-day or gap-interpolated assessed week are not presented as complete, confident data (or the accepted behaviour is pinned by a test) | "Empty list means no data, and the UI handles it"; "a successful import result means all workouts were fetched" | Data-sufficiency decision for the assessment; failure path of the workout import | Unit + view-model | Happy-path-only fixtures |
| #5 | Account B is denied read/write on account A's records; out-of-range or malformed writes are rejected even when they bypass the client form | "Client validation equals server validation" | How rules are deployed; parity between rules and client validation | Rules emulator (`@firebase/rules-unit-testing`) | Testing only client-side validation |
| #6 | Editing or deleting a past entry changes that week's average and the dashboard pace without an app restart | "Mutation confirmed, so the dashboard updated" | Propagation from a confirmed mutation to dashboard-derived state and stored-assessment freshness | Provider-container integration with fakes | Mocking the provider under test |

## 3. Phased Rollout

Each row is a discrete rollout phase that will open its own change folder
via `/10x-new`. Status moves left-to-right through the values below; the
orchestrator updates Status as artifacts appear on disk.

| # | Phase name | Goal (one line) | Risks covered | Test types | Status | Change folder |
|---|------------|-----------------|---------------|------------|--------|---------------|
| 1 | Pace and week correctness | Prove status and weekly averages hold on edge cases against independent hand-computed examples | #1, #3, #4 | unit + view-model | researched | testing-pace-and-week-correctness |
| 2 | Account isolation | Prove no data crosses accounts, in app state and in backend rules | #2, #5 | provider-container + rules emulator | not started | — |
| 3 | Data-change propagation | Prove edits and deletes reach the dashboard and stored assessment | #6 | provider-container integration | not started | — |
| 4 | Quality gates wiring | Lock rules tests into CI and add a local post-edit hook for calculator tests | cross-cutting | gates + post-edit hook | not started | — |

## 4. Stack

| Layer | Tool | Version | Notes |
|-------|------|---------|-------|
| unit + widget | `flutter_test` | SDK (Flutter 3.47.6 in CI) | Existing; layout mirrors `lib/` per `context/documentation/06_testing_strategy.md` |
| mocking | `mocktail` + shared fakes in `test/test_helpers/` | ^1.0.4 | Existing; prefer fakes at the repository boundary |
| state integration | Riverpod `ProviderContainer` | per `pubspec.lock` | Headless view-model and propagation tests; no widget tree |
| backend rules | Firebase Emulator (Realtime Database) + `@firebase/rules-unit-testing` — checked: 2026-12-05 | none yet — see Phase 2 | Node-based; the only supported way to mock `auth` in rules tests |
| e2e | `integration_test` | none — deliberately deferred | No risk requires it at current cost × signal |
| (optional) post-edit hook | Claude Code hook running targeted `flutter test` — checked: 2026-12-05 | none yet — see Phase 4 | When NOT to use: as a substitute for CI, or running the full suite on every edit |

**Stack grounding tools (current session):**
- Docs: Context7 — confirmed Realtime Database rules testing via emulator and `@firebase/rules-unit-testing` (`assertFails`/`assertSucceeds`, mocked auth); checked: 2026-12-05
- Search: Exa.ai — available, not needed; checked: 2026-12-05
- Runtime/browser: built-in browser and iOS Simulator tools — not used (no e2e phase); checked: 2026-12-05
- Provider/platform: none (no Firebase MCP) — not available in current session; checked: 2026-12-05

## 5. Quality Gates

| Gate | Where | Required? | Catches |
|------|-------|-----------|---------|
| format (`dart format --set-exit-if-changed`) | local + CI | required (wired) | formatting drift |
| analyze (`flutter analyze --fatal-infos --fatal-warnings`) | local + CI | required (wired) | lint / type drift |
| unit + widget (`flutter test --coverage`) | local + CI | required (wired); covers new tests from Phases 1–3 automatically | logic regressions |
| backend rules tests (emulator) | CI on PR | required after §3 Phase 4 | cross-account access, server-side validation drift |
| post-edit hook (calculator tests) | local (agent loop) | recommended after §3 Phase 4 | pace/average regressions at edit time |

## 6. Cookbook Patterns

How to add new tests in this project. Each sub-section is filled in once
the relevant rollout phase ships; before that, the sub-section reads
"TBD — see §3 Phase <N>."

### 6.1 Adding a calculator / pace-status edge-case test

- **Location:** `test/features/dashboard/domain/calculators/` (status/pace),
  `test/features/weight/domain/models/` (weekly mean),
  `test/core/utils/` and `test/features/workout/data/models/` (ISO week /
  timezone). Mirror the `lib/` path.
- **Fixtures start from raw weigh-ins.** Build `WeightEntryEntity` lists with
  `_rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20)` (plus
  `_rawSameWeight` / `_rawWeights` over literal per-week day lists, and the
  `_defaultPriors()` / `_gapPriors()` presets), then pass them through
  `_summariesFromRawEntries` (= `groupEntriesByIsoWeek`) into
  `evaluateEligibility`. Do not pass a weekly average in directly; the only
  exception is a summary grouping cannot produce (e.g. zero entries), with a
  comment saying why.
- **Add a table row, not a new test.** Append a `_StatusRow` to the group
  `evaluateEligibility — hand-computed status table (risk #1)`: `name`,
  `entries`, optional `target` / `assessedWeekIso`, and literal `mean`,
  `pace`, `status`, `days`, `partial`. Put the decimal arithmetic in a comment
  on the row, e.g.
  `// (80.29 − 80.00) / 2 = 0.145 → 0.15 half-up → onTarget (min inclusive)`.
- **Oracle rules.** Expected values are literals derived from the rule in
  `context/changes/contextual-pace-assessment/plan.md` (pace ≤ 0 stagnant;
  < min too slow; ≤ max on target; else too fast; mean and pace rounded
  half-up to 2 dp before comparison). No production helper
  (`roundToTwoDecimals`, `computeBaselineStatus`, `toIsoDateString`,
  `startOfIsoWeekUtc`) may build an expected value; week keys are literal
  strings. If binary float disagrees with the decimal oracle without flipping
  the status, assert the actual pace, keep the status assertion, and name the
  row `KNOWN GAP: binary rounding …` — never quietly rewrite the oracle.
- **Fixed clock and target.** `refNow = DateTime.utc(2026, 10, 14, 15, 30)`
  (Wed): current week `2026-10-12`, previous `2026-10-05`, 12-week window
  start `2026-07-27`. Default target 0.15–0.25.
- **Timezone pattern.** Never rely on the machine timezone. Workouts: build the
  DTO from an explicit `Z`/offset `start_time` string and call
  `toEntity(toLocalTime: _plus2)` / `_minus5` (fixed-offset converters, see
  `workout_dto_test.dart`). Weights: use the local calendar date as a literal
  `dateIso` + `DateTime.utc(y, m, d)`. Cover Sun 23:30 / Mon 00:30 under both
  offsets and the ISO week 53 → next-year boundary, and assert both paths land
  in the same literal Monday (`weekly_progress_calculator_test.dart`,
  group `weight and workout ISO-week agreement near midnight (risk #3)`).
- **Break-check.** Before committing, break the production rule (e.g. flip a
  boundary to exclusive), confirm the new row goes red, then restore.
- **Run:**
  `flutter test test/features/dashboard/domain/calculators/ test/features/weight/domain/`
  and, for timezone tests, the same files under non-UTC zones:
  `TZ=America/New_York flutter test test/features/workout/data/models/workout_dto_test.dart test/core/utils/week_date_utils_test.dart test/features/dashboard/domain/calculators/weekly_progress_calculator_test.dart`
  (repeat with `TZ=Asia/Kolkata`).

### 6.2 Adding a missing-data / insufficient-history test

- **Pattern: "ineligible / missing, not a status"**, pinned at every layer the
  user's value passes through:
  1. **Calculator** — group `evaluateEligibility — thin data sufficiency edges
     (risk #4)` in `pace_assessment_calculator_test.dart`, raw-entry fixtures
     (see §6.1). Assert `PaceAssessmentIneligible` with the exact reason and
     counts (e.g. `insufficientWeightWeeks`, recorded 2, prior 1), not just
     "not eligible".
  2. **View-model** — `pace_assessment_view_model_test.dart` (group `Thin and
     failed data ordering (risk #4)`) and `dashboard_view_model_test.dart`
     (group `DashboardViewModel thin and stale data (risk #4)`). Assert
     ordering (an upstream error wins over ineligibility) and that a gap week
     is `null`, never `0`.
  3. **Widget** — assert the **rendered text**, not only the state enum, and
     assert what must be absent. `pace_assessment_card_test.dart` checks the
     ineligibility copy and that no "On target" / "Too fast" / "Too slow" /
     "Stagnation" label renders; `dashboard_kpi_row_test.dart` finds text inside
     `Key('dashboard_kpi_workouts_tile')` (`—` + "Sync error", `—` + "Not
     connected", `0` + "This week", `...`) and checks `0` is absent on error.
     Expected strings are literal English ARB values, not looked up from l10n.
- **Data-source / repository failures** — assert the failure type and the
  absence of partial data (e.g. 429 → `ServerException`, single call, no
  retry in `workout_remote_data_source_test.dart`).
- **`KNOWN GAP:` naming convention.** When current behaviour is wrong but
  accepted for now, write a characterization test that asserts the current
  behaviour, and name it
  `KNOWN GAP: <what happens> — intended: <desired behaviour>; current: <actual> (<source>)`.
  List it in §6.6. The follow-up change that fixes it flips the assertion.
  Find all of them with `grep -rn "KNOWN GAP" test/`.
- **Break-check.** Break the production path (e.g. reorder the error check,
  render `0` on error), confirm red, restore.
- **Run:** `flutter test test/features/dashboard/ test/features/workout/`

### 6.3 Adding an account-isolation test (app state)

- TBD — see §3 Phase 2 for the logout → login-as-other-account leak check.

### 6.4 Adding a backend rules test

- TBD — see §3 Phase 2 for the emulator-based cross-account deny / invalid-write pattern.

### 6.5 Adding a mutation-propagation test

- TBD — see §3 Phase 3 for the edit/delete → dashboard recompute pattern.

### 6.6 Per-rollout-phase notes

(Appended by each phase's final sub-phase.)

**Phase 1 — Pace and week correctness** (`testing-pace-and-week-correctness`)

Known gaps pinned as characterization tests (current behaviour asserted;
flip when fixed):

| Gap | Test (file → name) | Owner |
|-----|--------------------|-------|
| Non-adjacent AI label replaces the baseline (guardrail is prompt-only) | `pace_assessment_ai_data_source_test.dart` → 6 rows (distance ≥ 2) `KNOWN GAP: non-adjacent AI label replaces baseline (guardrail is prompt-only) — intended: baseline <x> shown; current: AI <y> -> <y>` | follow-up change |
| Gap-interpolated pace shown as confident | `pace_assessment_calculator_test.dart` → `KNOWN GAP: gap-interpolated pace is presented as confident — …` | follow-up change |
| Stale workout KPI count after a failed refresh (no outdated marker) | `dashboard_view_model_test.dart` and `dashboard_kpi_row_test.dart` → `KNOWN GAP: stale KPI count after failed refresh — intended: …` | follow-up change |
| 15-page import cap returns success with a partial list | `workout_repository_impl_test.dart` → `KNOWN GAP: 15-page cap returns success with a partial list and no truncation flag — …` | follow-up change |
| Binary rounding drift (80.49 over a 2-week gap → 0.24, decimal 0.25; status on target either way) | `pace_assessment_calculator_test.dart` → `KNOWN GAP: binary rounding — gap-week pace 0.245 should round half-up to 0.25 but binary float yields 0.24; status onTarget either way` | accepted |

Accepted behaviour pinned without the `KNOWN GAP` prefix:

- **1-day assessed week** is eligible and partial — table row
  `single weigh-in → onTarget, 1 day, partial`. Pending product decision:
  PRD Open Question 3 (minimum days per assessed week).
- **Weight/workout divergence after a device timezone change** — weight keeps
  its stored local date, the re-imported workout moves week —
  `weekly_progress_calculator_test.dart` →
  `documents divergence after device timezone change`.

Follow-ups and deferrals:

- One follow-up change (not yet opened; suggested id
  `pace-guardrail-and-data-completeness`) owns the code-side AI adjacency
  guardrail and the truncation / stale-KPI signalling; its tests flip the
  `KNOWN GAP` rows above (plus the gap-interpolation flag if in scope).
- Hevy `start_time` format is not verified against the real API; fixtures use
  explicit `Z` / offset strings only. Deferred.
- Production seam added: `WorkoutDto.toEntity({toLocalTime})` (default
  `toLocal()`), used only by tests.

## 7. What We Deliberately Don't Test

- **Pixel-perfect chart rendering (`fl_chart`)** — visual snapshots break constantly and catch nothing. Re-evaluate if a chart starts carrying decision-critical encoding not shown elsewhere. (Source: Phase 2 interview Q5.)
- **AI-generated narrative text wording** — wording varies; only the status matters. Re-evaluate if narrative text starts driving a decision on its own. (Source: Phase 2 interview Q5.)
- **Localization strings** — generated l10n code is its own test. Re-evaluate if hand-written formatting logic (numbers, dates) is added. (Source: Phase 2 interview Q5.)
- **Freezed/json data classes in isolation** — covered where data flows (data source / repository tests). (Source: `context/documentation/06_testing_strategy.md`.)

## 8. Freshness Ledger

- Strategy (§1–§5) last reviewed: 2026-12-05
- Stack versions last verified: 2026-12-05
- AI-native tool references last verified: 2026-12-05

Refresh (`/10x-test-plan --refresh`) when:

- a new top-3 risk surfaces from the roadmap or archive,
- a recommended tool's `checked:` date is older than three months,
- the project's tech stack changes (new framework, new test runner),
- §7 negative-space no longer matches what the team believes.
