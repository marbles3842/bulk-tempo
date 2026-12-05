---
change_id: testing-pace-and-week-correctness
title: Test rollout Phase 1 — pace status and week assignment correctness
status: implementing
created: 2026-12-05
updated: 2026-12-05
archived_at: null
---

## Notes

Open a change folder for rollout Phase 1 of context/foundation/test-plan.md: "Pace and week correctness".
Risks covered: #1 (wrong pace status from few weigh-ins / partial week), #3 (week/timezone boundary misassignment), #4 (thin or missing data shown as a confident status). Test types planned: unit + view-model.
Risk response intent:
- #1: hand-computed example weeks derived from the PRD rule yield the correct status (single weigh-in, 3/7-day week, outlier, exact target boundaries); oracle must not be copied from the calculator.
- #3: entries at Sunday 23:30 / Monday 00:30 local, under UTC+ and UTC- offsets, land in the expected ISO week; weight and workout weeks agree; tests must not depend on the CI machine's timezone.
- #4: fewer than two prior weeks or a gap week shows a missing/incomplete state, not a status; an interrupted workout import is not shown as "0 workouts".
The project already has 51 test files, including dashboard calculator tests: audit and extend them rather than duplicate.
After creating the folder, follow the downstream continuation rule.
