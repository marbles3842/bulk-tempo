# Test Rollout Phase 1 — Pace Status and Week Correctness — Plan Brief

> Full plan: `context/changes/testing-pace-and-week-correctness/plan.md`
> Research: `context/changes/testing-pace-and-week-correctness/research.md`

## What & Why

This phase adds risk-driven tests for test-plan risks #1 (wrong pace status from partial or few-weigh-in weeks), #3 (near-midnight or timezone entries landing in the wrong ISO week) and #4 (thin or failed data shown as a confident status). The aim is to prove the weekly decision users rely on against **independent, hand-computed** examples, not against the calculator itself.

## Starting Point

The calculator tests already use literal oracles, but they pass weekly averages in directly, so averaging, rounding-onto-boundary and single-weigh-in weeks are never exercised. No test hits near-midnight or non-UTC offsets. The AI step can replace the baseline status with any valid label. "Sync error" exists in the KPI tile but no widget test pins it.

## Desired End State

Raw weigh-ins go through grouping → eligibility and produce the rule's status. The tables cover single, 3- and 7-day weeks, an outlier, exact boundaries, values that round onto a boundary and a non-default target. Timezone tables pass in any machine timezone. Thin and failed data render as ineligible or "Sync error", checked by rendered text. Every accepted defect is a named `KNOWN GAP` test, and test-plan §6.1, §6.2 and §6.6 hold the recipe.

## Key Decisions Made

| Decision | Choice | Why (1 sentence) | Source |
| --- | --- | --- | --- |
| Oracle source | `contextual-pace-assessment` plan rule; PRD Open Q1 marked decided | A written spec independent of the calculator | Plan |
| AI override | Pin current pass-through as `KNOWN GAP`; guardrail in a follow-up | Keeps this phase test-only | Plan |
| 1-day assessed week | Pin as eligible + partial; PRD Open Q3 stays open | Documents reality without inventing a product rule | Plan |
| Rounding before comparison | Intended; pinned at 0.145/0.255 rows | The status agrees with the 2-dp pace the user sees | Plan |
| Timezone strategy | Optional `toLocalTime` param on `WorkoutDto.toEntity` + fixed-offset tests | The only process-timezone dependency, testable in UTC CI without YAML | Plan / Research |
| Truncation & stale KPI | Pin as `KNOWN GAP`; signalling goes to a follow-up | Consistent with the AI-override choice | Plan |
| Binary rounding drift | Assert actual pace, keep status; flag as `KNOWN GAP` | Probed: 0.245 → 0.24 in code, no status flip | Plan (Dart probe 2026-12-05) |
| Hevy `start_time` format | Deferred; fixtures use explicit `Z`/offset | Not verifiable without the real API | Research Q7 |

## Scope

**In scope:** calculator status and sufficiency tables, weekly-mean tests, the resolver baseline × AI table, DTO/week timezone tables plus the seam, VM/widget rendered-value tests, characterizations of the cap and stale KPI, §6 cookbook, PRD Q1 note.

**Out of scope:** the AI guardrail, a truncation flag, a KPI Outdated marker, a minimum-days rule, DST tests, CI YAML, hooks, e2e, chart rendering.

## Architecture / Approach

Pure calculators take `now`, so most coverage is table-driven unit tests from raw `WeightEntryEntity` lists, with literal expected values and an arithmetic comment on each. A one-parameter seam isolates the only process-timezone conversion. View-model tests reuse the existing fakes, and widget tests assert rendered text inside keyed tiles.

## Phases at a Glance

| Phase | What it delivers | Key risk |
| --- | --- | --- |
| 1. Pace status end-to-end | Hand-computed table through averaging → eligibility; pace consistency check | Oracle accidentally built with production helpers |
| 2. AI override | 16-row baseline × AI table; non-adjacent rows flagged | Gap rows mistaken for intended behaviour |
| 3. ISO week & timezone | Seam + ±offset / week-53 tables; agreement; timezone-change divergence pinned | Tests passing only in UTC |
| 4. Thin & missing data | Sufficiency edges; "Sync error"/"0"/ineligible rendered; cap + stale KPI pinned | Asserting a state without its rendered value |
| 5. Cookbook & docs | test-plan §6.1/§6.2/§6.6; PRD Open Q1 | §6 drifting from what shipped |

**Prerequisites:** research complete; Flutter 3.47.6 toolchain; `TZ` env honoured by `flutter test` on the dev machine (checked in Phase 3).
**Estimated effort:** ~3–4 sessions across 5 phases.

## Open Risks & Assumptions

- `TZ=… flutter test` may not change the Dart VM timezone on every OS. The seam-based tests do not depend on it.
- The stale-KPI VM fields are inferred from research. Phase 4 pins what the VM actually exposes.
- Follow-up change needed: AI adjacency guardrail plus truncation/stale-KPI signalling (it will flip the `KNOWN GAP` tests).

## Success Criteria (Summary)

- A reader can see, for each example week, why the status is what it is, and the test proves the app agrees.
- The tests are green in UTC CI and under non-UTC `TZ`.
- Every accepted defect is a named, failing-on-fix test listed in §6.6.
