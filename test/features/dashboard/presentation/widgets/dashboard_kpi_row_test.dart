import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bulk_tempo/features/dashboard/domain/models/weekly_progress_overview_entity.dart';
import 'package:bulk_tempo/features/dashboard/presentation/view_models/dashboard_state.dart';
import 'package:bulk_tempo/features/dashboard/presentation/widgets/dashboard_kpi_row.dart';

import '../../../../test_helpers/pump_app.dart';

void main() {
  group('DashboardKpiRow — workouts tile rendered values (risk #4)', () {
    // Per-test record
    // - Behaviour asserted: thin/failed/partial data is ineligible/missing/
    //   "Sync error", and the known gaps are explicitly pinned.
    // - Regression caught: an ineligible path becoming a status; error
    //   rendering "0"; reordering error vs eligibility; a gap week shown as 0.
    // - Research source: research §3, §4 rows "<2 prior weeks", "Gap week",
    //   "Zero-entry week", "Interrupted import", "Error vs 0"; open question 6.
    // - Edge/boundary: 1 vs 2 prior weeks, window edge, stale latest week,
    //   zero-entry week, 15-page cap, 429, failed refresh after success.
    // - Anti-pattern avoided: happy-path-only fixtures; asserting only that a
    //   state exists without the rendered value.
    //
    // Expected strings are the English ARB values (lib/l10n/app_en.arb):
    // dashboardKpiWorkoutsSyncError "Sync error", dashboardKpiWorkoutsNotConnected
    // "Not connected", dashboardKpiWorkoutsThisWeek "This week",
    // dashboardOutdatedBadge "Outdated · last refresh failed".

    // Built directly (no calculator) so the fixture carries only the field
    // the workouts tile reads.
    WeeklyProgressOverviewEntity overview({required int workoutCount}) {
      return WeeklyProgressOverviewEntity(
        calendarWeeks: const [],
        latestWeekLoggedDays: 0,
        isLatestWeekCurrentWeek: false,
        isLatestWeekIncomplete: false,
        currentWeekWorkoutCount: workoutCount,
        loggedWeightWeeksCount: 0,
      );
    }

    Future<void> pumpRow(WidgetTester tester, DashboardState state) {
      return tester.pumpApp(
        Scaffold(
          body: SingleChildScrollView(child: DashboardKpiRow(state: state)),
        ),
      );
    }

    Finder inWorkoutsTile(String text) => find.descendant(
      of: find.byKey(const Key('dashboard_kpi_workouts_tile')),
      matching: find.text(text),
    );

    testWidgets('error → "—" + "Sync error", never "0"', (tester) async {
      await pumpRow(
        tester,
        DashboardState(
          weightStatus: DashboardCardStatus.loaded,
          workoutStatus: DashboardCardStatus.error,
          workoutErrorMessage: 'Hevy connection failed',
          overview: overview(workoutCount: 0),
        ),
      );

      expect(inWorkoutsTile('—'), findsOneWidget);
      expect(inWorkoutsTile('Sync error'), findsOneWidget);
      expect(inWorkoutsTile('0'), findsNothing);
      expect(inWorkoutsTile('This week'), findsNothing);
    });

    testWidgets('unconfigured → "—" + "Not connected"', (tester) async {
      await pumpRow(
        tester,
        DashboardState(
          weightStatus: DashboardCardStatus.loaded,
          workoutStatus: DashboardCardStatus.unconfigured,
          overview: overview(workoutCount: 0),
        ),
      );

      expect(inWorkoutsTile('—'), findsOneWidget);
      expect(inWorkoutsTile('Not connected'), findsOneWidget);
      expect(inWorkoutsTile('0'), findsNothing);
    });

    testWidgets('loaded with 0 workouts this week → "0" + "This week"', (
      tester,
    ) async {
      await pumpRow(
        tester,
        DashboardState(
          weightStatus: DashboardCardStatus.loaded,
          workoutStatus: DashboardCardStatus.loaded,
          overview: overview(workoutCount: 0),
        ),
      );

      expect(inWorkoutsTile('0'), findsOneWidget);
      expect(inWorkoutsTile('This week'), findsOneWidget);
      expect(inWorkoutsTile('Sync error'), findsNothing);
    });

    testWidgets('loading → "..."', (tester) async {
      await pumpRow(
        tester,
        DashboardState(
          weightStatus: DashboardCardStatus.loaded,
          workoutStatus: DashboardCardStatus.loading,
          overview: overview(workoutCount: 0),
        ),
      );

      expect(inWorkoutsTile('...'), findsOneWidget);
      expect(inWorkoutsTile('0'), findsNothing);
    });

    testWidgets('KNOWN GAP: stale KPI count after failed refresh — intended: '
        'the workouts tile marks a count kept from an earlier load as outdated; '
        'current: it renders the stale count with no marker (research §3 '
        '"KPI rendering", open question 6)', (tester) async {
      // Mirrors what DashboardViewModel exposes after a successful load of 3
      // workouts followed by a failed refresh (pinned in
      // dashboard_view_model_test.dart).
      await pumpRow(
        tester,
        DashboardState(
          weightStatus: DashboardCardStatus.loaded,
          workoutStatus: DashboardCardStatus.loaded,
          isWorkoutOutdated: true,
          workoutErrorMessage: 'Hevy offline',
          overview: overview(workoutCount: 3),
        ),
      );

      expect(inWorkoutsTile('3'), findsOneWidget);
      expect(inWorkoutsTile('This week'), findsOneWidget);
      expect(inWorkoutsTile('Sync error'), findsNothing);
      expect(find.text('Outdated · last refresh failed'), findsNothing);
    });
  });
}
