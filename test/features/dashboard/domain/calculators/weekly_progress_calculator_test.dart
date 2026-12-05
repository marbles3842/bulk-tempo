import 'package:bulk_tempo/core/utils/week_date_utils.dart';
import 'package:bulk_tempo/features/dashboard/domain/calculators/pace_assessment_calculator.dart';
import 'package:bulk_tempo/features/dashboard/domain/calculators/weekly_progress_calculator.dart';
import 'package:bulk_tempo/features/dashboard/domain/models/weekly_progress_overview_entity.dart';
import 'package:bulk_tempo/features/gain_target/domain/models/gain_target_entity.dart';
import 'package:bulk_tempo/features/weight/domain/models/weekly_weight_summary_entity.dart';
import 'package:bulk_tempo/features/weight/domain/models/weight_entry_entity.dart';
import 'package:bulk_tempo/features/workout/data/models/workout_dto.dart';
import 'package:bulk_tempo/features/workout/domain/models/weekly_workout_summary_entity.dart';
import 'package:flutter_test/flutter_test.dart';

WeeklyWeightSummaryEntity _createWeightSummary({
  required String weekStartIso,
  required double averageWeightKg,
  int loggedDaysCount = 7,
}) {
  final monday = WeekDateUtils.tryParseIsoDate(weekStartIso)!;
  final sunday = WeekDateUtils.endOfIsoWeekUtc(monday);
  final entries = List.generate(
    loggedDaysCount,
    (i) => WeightEntryEntity(
      dateIso: WeekDateUtils.toIsoDateString(monday.add(Duration(days: i))),
      date: monday.add(Duration(days: i)),
      weightKg: averageWeightKg,
      updatedAt: monday,
    ),
  );
  return WeeklyWeightSummaryEntity(
    weekStartIso: weekStartIso,
    weekStartMonday: monday,
    weekEndSunday: sunday,
    averageWeightKg: averageWeightKg,
    entries: entries,
  );
}

WeeklyWorkoutSummaryEntity _createWorkoutSummary({
  required String weekStartIso,
  required int workoutCount,
}) {
  final monday = WeekDateUtils.tryParseIsoDate(weekStartIso)!;
  final sunday = WeekDateUtils.endOfIsoWeekUtc(monday);
  return WeeklyWorkoutSummaryEntity(
    weekStartIso: weekStartIso,
    weekStartMonday: monday,
    weekEndSunday: sunday,
    workouts: const [],
    workoutCount: workoutCount,
    totalWorkingSets: workoutCount * 3,
    totalVolumeKg: workoutCount * 1000.0,
  );
}

// Raw-entry fixtures for the pace-consistency group: literal dates, real
// grouping via `groupEntriesByIsoWeek`, nothing derived through WeekDateUtils.
final DateTime _rawFixtureUpdatedAt = DateTime.utc(2026, 10, 14, 12);

WeightEntryEntity _rawEntry(String dateIso, DateTime date, double weightKg) {
  return WeightEntryEntity(
    dateIso: dateIso,
    date: date,
    weightKg: weightKg,
    updatedAt: _rawFixtureUpdatedAt,
  );
}

/// 7×79.80 on Mon 2026-09-21 .. Sun 2026-09-27.
List<WeightEntryEntity> _raw0921At7980() => [
  _rawEntry('2026-09-21', DateTime.utc(2026, 9, 21), 79.80),
  _rawEntry('2026-09-22', DateTime.utc(2026, 9, 22), 79.80),
  _rawEntry('2026-09-23', DateTime.utc(2026, 9, 23), 79.80),
  _rawEntry('2026-09-24', DateTime.utc(2026, 9, 24), 79.80),
  _rawEntry('2026-09-25', DateTime.utc(2026, 9, 25), 79.80),
  _rawEntry('2026-09-26', DateTime.utc(2026, 9, 26), 79.80),
  _rawEntry('2026-09-27', DateTime.utc(2026, 9, 27), 79.80),
];

/// 7×[weightKg] on Mon 2026-09-28 .. Sun 2026-10-04.
List<WeightEntryEntity> _raw0928(double weightKg) => [
  _rawEntry('2026-09-28', DateTime.utc(2026, 9, 28), weightKg),
  _rawEntry('2026-09-29', DateTime.utc(2026, 9, 29), weightKg),
  _rawEntry('2026-09-30', DateTime.utc(2026, 9, 30), weightKg),
  _rawEntry('2026-10-01', DateTime.utc(2026, 10, 1), weightKg),
  _rawEntry('2026-10-02', DateTime.utc(2026, 10, 2), weightKg),
  _rawEntry('2026-10-03', DateTime.utc(2026, 10, 3), weightKg),
  _rawEntry('2026-10-04', DateTime.utc(2026, 10, 4), weightKg),
];

/// 7×80.00 on Mon 2026-10-05 .. Sun 2026-10-11.
List<WeightEntryEntity> _raw1005At8000() => [
  _rawEntry('2026-10-05', DateTime.utc(2026, 10, 5), 80.00),
  _rawEntry('2026-10-06', DateTime.utc(2026, 10, 6), 80.00),
  _rawEntry('2026-10-07', DateTime.utc(2026, 10, 7), 80.00),
  _rawEntry('2026-10-08', DateTime.utc(2026, 10, 8), 80.00),
  _rawEntry('2026-10-09', DateTime.utc(2026, 10, 9), 80.00),
  _rawEntry('2026-10-10', DateTime.utc(2026, 10, 10), 80.00),
  _rawEntry('2026-10-11', DateTime.utc(2026, 10, 11), 80.00),
];

// Fixed-offset instant→local converters for the WorkoutDto seam: the result
// is a UTC DateTime carrying the wall-clock fields at that offset, so the
// ISO-week group never depends on the machine timezone.
DateTime _plus2(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 2));
DateTime _minus5(DateTime instant) =>
    instant.toUtc().subtract(const Duration(hours: 5));

WeeklyWorkoutSummaryEntity _rawWorkoutWeek(
  String startTime,
  DateTime Function(DateTime) toLocalTime,
) {
  final entity = WorkoutDto.fromJson(<String, dynamic>{
    'id': 'w-$startTime',
    'title': 'Session',
    'start_time': startTime,
    'end_time': startTime,
    'exercises': const <Object?>[],
  }).toEntity(toLocalTime: toLocalTime);
  return WeeklyWorkoutSummaryEntity.groupWorkoutsByIsoWeek([entity]).single;
}

void main() {
  group('WeeklyProgressCalculator', () {
    // Reference date: Wednesday 2026-10-14.
    // The current ISO week Monday is 2026-10-12 (Sunday 2026-10-18).
    final refNow = DateTime.utc(2026, 10, 14, 15, 30);

    test(
      'empty weights and empty workouts produces 12 calendar slots ending at current ISO week with nulls and zeros',
      () {
        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: const [],
          workoutSummaries: const [],
          now: refNow,
        );

        expect(overview.calendarWeeks.length, equals(12));
        expect(overview.loggedWeightWeeksCount, equals(0));
        expect(overview.currentPaceKgPerWeek, isNull);
        expect(overview.latestAverageWeightKg, isNull);
        expect(overview.latestWeekStartIso, isNull);
        expect(overview.latestWeekStartMonday, isNull);
        expect(overview.latestWeekEndSunday, isNull);
        expect(overview.latestWeekLoggedDays, equals(0));
        expect(overview.isLatestWeekCurrentWeek, isFalse);
        expect(overview.isLatestWeekIncomplete, isFalse);
        expect(overview.totalGainKg, isNull);
        expect(overview.currentWeekWorkoutCount, equals(0));

        // Check slot continuity: oldest index 0 is 11 weeks before current week.
        // Current week Monday: 2026-10-12
        // Slot 0 Monday: 2026-10-12 - 77 days = 2026-07-27
        expect(overview.calendarWeeks.first.weekStartIso, equals('2026-07-27'));
        expect(overview.calendarWeeks.first.isCurrentWeek, isFalse);
        expect(overview.calendarWeeks.last.weekStartIso, equals('2026-10-12'));
        expect(overview.calendarWeeks.last.isCurrentWeek, isTrue);

        for (final slot in overview.calendarWeeks) {
          expect(slot.averageWeightKg, isNull);
          expect(slot.loggedWeightDaysCount, equals(0));
          expect(slot.paceKgPerWeek, isNull);
          expect(slot.workoutCount, equals(0));
        }
      },
    );

    test(
      'single logged weight week in current week with 2 entries sets incomplete flag and null pace/total gain',
      () {
        final currentWeekSummary = _createWeightSummary(
          weekStartIso: '2026-10-12',
          averageWeightKg: 82.50,
          loggedDaysCount: 2,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [currentWeekSummary],
          workoutSummaries: const [],
          now: refNow,
        );

        expect(overview.loggedWeightWeeksCount, equals(1));
        expect(overview.latestAverageWeightKg, equals(82.50));
        expect(overview.latestWeekStartIso, equals('2026-10-12'));
        expect(overview.latestWeekLoggedDays, equals(2));
        expect(overview.isLatestWeekCurrentWeek, isTrue);
        expect(overview.isLatestWeekIncomplete, isTrue);
        expect(overview.currentPaceKgPerWeek, isNull);
        expect(overview.totalGainKg, isNull);

        // Slot 11 (current week) has the weight and null pace
        final currentSlot = overview.calendarWeeks.last;
        expect(currentSlot.averageWeightKg, equals(82.50));
        expect(currentSlot.loggedWeightDaysCount, equals(2));
        expect(currentSlot.paceKgPerWeek, isNull);
      },
    );

    test(
      'single logged weight week in current week with 7 entries sets isLatestWeekIncomplete false',
      () {
        final currentWeekSummary = _createWeightSummary(
          weekStartIso: '2026-10-12',
          averageWeightKg: 83.00,
          loggedDaysCount: 7,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [currentWeekSummary],
          workoutSummaries: const [],
          now: refNow,
        );

        expect(overview.isLatestWeekCurrentWeek, isTrue);
        expect(overview.isLatestWeekIncomplete, isFalse);
        expect(overview.latestWeekLoggedDays, equals(7));
        expect(overview.latestAverageWeightKg, equals(83.00));
        expect(overview.currentPaceKgPerWeek, isNull);
        expect(overview.totalGainKg, isNull);
      },
    );

    test(
      'latest logged weight week in a past week sets isLatestWeekCurrentWeek false and isLatestWeekIncomplete false',
      () {
        // Logged week in previous week (2026-10-05) with 4 entries
        final pastWeekSummary = _createWeightSummary(
          weekStartIso: '2026-10-05',
          averageWeightKg: 81.20,
          loggedDaysCount: 4,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [pastWeekSummary],
          workoutSummaries: const [],
          now: refNow,
        );

        expect(overview.latestWeekStartIso, equals('2026-10-05'));
        expect(overview.latestAverageWeightKg, equals(81.20));
        expect(overview.latestWeekLoggedDays, equals(4));
        expect(overview.isLatestWeekCurrentWeek, isFalse);
        expect(overview.isLatestWeekIncomplete, isFalse);
      },
    );

    test(
      'gap-adjusted pace: W1 avg 80.00 kg, W2-W3 unlogged, W4 avg 80.60 kg yields +0.20 kg/wk and slot 11 pace 0.20',
      () {
        // W1: 2026-09-21 (3 weeks prior to current week 2026-10-12)
        // W2: 2026-09-28 (unlogged)
        // W3: 2026-10-05 (unlogged)
        // W4: 2026-10-12 (current week)
        final w1 = _createWeightSummary(
          weekStartIso: '2026-09-21',
          averageWeightKg: 80.00,
        );
        final w4 = _createWeightSummary(
          weekStartIso: '2026-10-12',
          averageWeightKg: 80.60,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [w4, w1], // Pass unsorted to verify sorting
          workoutSummaries: const [],
          now: refNow,
        );

        expect(overview.loggedWeightWeeksCount, equals(2));
        expect(overview.currentPaceKgPerWeek, equals(0.20));
        expect(overview.totalGainKg, equals(0.60));
        expect(overview.latestAverageWeightKg, equals(80.60));

        // Find slots:
        // Index 8 is 2026-09-21 (W1)
        // Index 9 is 2026-09-28 (W2)
        // Index 10 is 2026-10-05 (W3)
        // Index 11 is 2026-10-12 (W4)
        final slotW1 = overview.calendarWeeks[8];
        final slotW2 = overview.calendarWeeks[9];
        final slotW3 = overview.calendarWeeks[10];
        final slotW4 = overview.calendarWeeks[11];

        expect(slotW1.weekStartIso, equals('2026-09-21'));
        expect(slotW1.averageWeightKg, equals(80.00));
        expect(slotW1.paceKgPerWeek, isNull); // first week in history

        expect(slotW2.weekStartIso, equals('2026-09-28'));
        expect(slotW2.averageWeightKg, isNull);
        expect(slotW2.paceKgPerWeek, isNull);

        expect(slotW3.weekStartIso, equals('2026-10-05'));
        expect(slotW3.averageWeightKg, isNull);
        expect(slotW3.paceKgPerWeek, isNull);

        expect(slotW4.weekStartIso, equals('2026-10-12'));
        expect(slotW4.averageWeightKg, equals(80.60));
        expect(slotW4.paceKgPerWeek, equals(0.20));
      },
    );

    for (final latestWeekIso in [
      '2026-10-05', // Previous week: still current enough for the KPI.
      '2026-09-28', // Two weeks ago: historical pace only.
      '2026-07-20', // Outside the chart window.
      '2026-10-19', // Future data must not become current pace.
    ]) {
      test('current pace recency for latest week $latestWeekIso', () {
        final latestMonday = WeekDateUtils.tryParseIsoDate(latestWeekIso)!;
        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [
            _createWeightSummary(
              weekStartIso: WeekDateUtils.toIsoDateString(
                latestMonday.subtract(const Duration(days: 7)),
              ),
              averageWeightKg: 80.0,
            ),
            _createWeightSummary(
              weekStartIso: latestWeekIso,
              averageWeightKg: 80.2,
            ),
          ],
          workoutSummaries: const [],
          now: refNow,
        );

        expect(
          overview.currentPaceKgPerWeek,
          latestWeekIso == '2026-10-05' ? equals(0.2) : isNull,
        );
        expect(overview.totalGainKg, equals(0.2));
        expect(overview.latestAverageWeightKg, equals(80.2));
        for (final slot in overview.calendarWeeks) {
          if (slot.weekStartIso == latestWeekIso) {
            expect(slot.paceKgPerWeek, equals(0.2));
          }
        }
      });
    }

    test('negative pace and negative total gain are preserved with sign', () {
      final w1 = _createWeightSummary(
        weekStartIso: '2026-10-05',
        averageWeightKg: 85.00,
      );
      final w2 = _createWeightSummary(
        weekStartIso: '2026-10-12',
        averageWeightKg: 84.65,
      );

      final overview = WeeklyProgressCalculator.calculate(
        allWeightSummaries: [w1, w2],
        workoutSummaries: const [],
        now: refNow,
      );

      expect(overview.currentPaceKgPerWeek, equals(-0.35));
      expect(overview.totalGainKg, equals(-0.35));
      expect(overview.calendarWeeks.last.paceKgPerWeek, equals(-0.35));
    });

    test(
      'total gain and first-visible-slot pace use full history older than 12 calendar weeks',
      () {
        // Current week: 2026-10-12 (index 11)
        // Window slot 0: 2026-07-27 (11 weeks before current week)
        // Entry 16 weeks ago: 2026-06-22 (avg: 75.00 kg)
        // Entry at slot 0: 2026-07-27 (5 weeks after 2026-06-22, avg: 76.50 kg)
        // Entry at current week: 2026-10-12 (avg: 78.50 kg)
        final wOldest = _createWeightSummary(
          weekStartIso: '2026-06-22',
          averageWeightKg: 75.00,
        );
        final wSlot0 = _createWeightSummary(
          weekStartIso: '2026-07-27',
          averageWeightKg: 76.50,
        );
        final wCurrent = _createWeightSummary(
          weekStartIso: '2026-10-12',
          averageWeightKg: 78.50,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: [wOldest, wSlot0, wCurrent],
          workoutSummaries: const [],
          now: refNow,
        );

        // Total gain: 78.50 - 75.00 = +3.50 kg (spans outside the 12-week window)
        expect(overview.totalGainKg, equals(3.50));
        expect(overview.loggedWeightWeeksCount, equals(3));

        // Slot 0 (2026-07-27) pace computed against 2026-06-22 (5 weeks between):
        // (76.50 - 75.00) / 5 = 1.50 / 5 = 0.30 kg/week
        final slot0 = overview.calendarWeeks[0];
        expect(slot0.weekStartIso, equals('2026-07-27'));
        expect(slot0.averageWeightKg, equals(76.50));
        expect(slot0.paceKgPerWeek, equals(0.30));

        // Slot 11 (2026-10-12) pace computed against 2026-07-27 (11 weeks between):
        // (78.50 - 76.50) / 11 = 2.00 / 11 = 0.1818... -> 0.18
        final slot11 = overview.calendarWeeks[11];
        expect(slot11.paceKgPerWeek, equals(0.18));
        expect(overview.currentPaceKgPerWeek, equals(0.18));
      },
    );

    test(
      'workout counts map onto matching calendar weeks and default to 0',
      () {
        final wo1 = _createWorkoutSummary(
          weekStartIso: '2026-10-05',
          workoutCount: 4,
        );
        final wo2 = _createWorkoutSummary(
          weekStartIso: '2026-10-12',
          workoutCount: 3,
        );

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: const [],
          workoutSummaries: [wo1, wo2],
          now: refNow,
        );

        expect(overview.currentWeekWorkoutCount, equals(3));
        expect(overview.calendarWeeks[10].workoutCount, equals(4));
        expect(overview.calendarWeeks[11].workoutCount, equals(3));
        // Unmatched weeks have workoutCount == 0
        for (int i = 0; i < 10; i++) {
          expect(overview.calendarWeeks[i].workoutCount, equals(0));
        }
      },
    );

    test('entities support value equality, constructors and toString', () {
      final explicitSlot = CalendarWeekProgressSlotEntity(
        weekStartIso: '2026-10-12',
        weekStartMonday: DateTime.utc(2026, 10, 12),
        weekEndSunday: DateTime.utc(2026, 10, 18),
        averageWeightKg: 82.0,
        loggedWeightDaysCount: 4,
        paceKgPerWeek: 0.15,
        workoutCount: 3,
        isCurrentWeek: true,
      );

      expect(explicitSlot.weekStartIso, equals('2026-10-12'));
      expect(explicitSlot.averageWeightKg, equals(82.0));
      expect(explicitSlot.loggedWeightDaysCount, equals(4));
      expect(explicitSlot.paceKgPerWeek, equals(0.15));
      expect(explicitSlot.workoutCount, equals(3));
      expect(explicitSlot.isCurrentWeek, isTrue);

      final explicitOverview = WeeklyProgressOverviewEntity(
        calendarWeeks: [explicitSlot],
        currentPaceKgPerWeek: 0.15,
        latestAverageWeightKg: 82.0,
        latestWeekStartIso: '2026-10-12',
        latestWeekStartMonday: DateTime.utc(2026, 10, 12),
        latestWeekEndSunday: DateTime.utc(2026, 10, 18),
        latestWeekLoggedDays: 4,
        isLatestWeekCurrentWeek: true,
        isLatestWeekIncomplete: true,
        totalGainKg: 1.5,
        currentWeekWorkoutCount: 3,
        loggedWeightWeeksCount: 1,
      );

      expect(explicitOverview.calendarWeeks, equals([explicitSlot]));
      expect(explicitOverview.currentPaceKgPerWeek, equals(0.15));
      expect(explicitOverview.latestAverageWeightKg, equals(82.0));
      expect(explicitOverview.isLatestWeekIncomplete, isTrue);

      final overview1 = WeeklyProgressCalculator.calculate(
        allWeightSummaries: const [],
        workoutSummaries: const [],
        now: refNow,
      );
      final overview2 = WeeklyProgressCalculator.calculate(
        allWeightSummaries: const [],
        workoutSummaries: const [],
        now: refNow,
      );

      expect(overview1, equals(overview2));
      expect(overview1.hashCode, equals(overview2.hashCode));
      expect(overview1.toString(), contains('WeeklyProgressOverviewEntity'));

      final slot1 = overview1.calendarWeeks.first;
      final slot2 = overview2.calendarWeeks.first;
      expect(slot1, equals(slot2));
      expect(slot1.hashCode, equals(slot2.hashCode));
      expect(slot1.toString(), contains('CalendarWeekProgressSlotEntity'));
    });

    group('pace consistency with PaceAssessmentCalculator (risk #1)', () {
      // Per-test record
      // - Behaviour asserted: the KPI pace (WeeklyProgressCalculator) and the
      //   status pace (PaceAssessmentCalculator) both equal the same
      //   hand-computed literal for the same raw weigh-ins.
      // - Regression caught: the two calculators' pace formulas (gap
      //   division, rounding order) drifting apart, so the KPI tile and the
      //   status card disagree.
      // - Research source: research §1; §4 audit row "Weekly-progress vs
      //   assessment pace consistency".
      // - Edge/boundary: a 3-day partial current week; a gap week whose pace
      //   rounds onto the min boundary.
      // - Anti-pattern avoided: one calculator's output fed to the other as
      //   the oracle; fixtures that pass the weekly average in directly.
      const defaultTarget = GainTargetEntity(
        minWeeklyGainKg: 0.15,
        maxWeeklyGainKg: 0.25,
      );

      void expectBothPaces(List<WeightEntryEntity> entries, double pace) {
        final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek(
          entries,
        );
        final workouts = [
          _createWorkoutSummary(weekStartIso: '2026-10-12', workoutCount: 2),
        ];

        final overview = WeeklyProgressCalculator.calculate(
          allWeightSummaries: summaries,
          workoutSummaries: workouts,
          now: refNow,
        );
        expect(overview.currentPaceKgPerWeek, equals(pace));

        final eligibility = PaceAssessmentCalculator.evaluateEligibility(
          weightSummaries: summaries,
          workoutSummaries: workouts,
          isWorkoutConfigured: true,
          gainTarget: defaultTarget,
          localeCode: 'en',
          now: refNow,
        );
        expect(eligibility, isA<PaceAssessmentEligible>());
        expect(
          (eligibility as PaceAssessmentEligible).input.currentPaceKgPerWeek,
          equals(pace),
        );
      }

      test('3-day current week → both report 0.20', () {
        // priors 2026-09-28 = 7×79.80, 2026-10-05 = 7×80.00.
        // (80.10 + 80.30 + 80.20) / 3 = 240.60 / 3 = 80.20;
        // (80.20 − 80.00) / 1 = 0.20
        expectBothPaces([
          ..._raw0928(79.80),
          ..._raw1005At8000(),
          _rawEntry('2026-10-12', DateTime.utc(2026, 10, 12), 80.10),
          _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.30),
          _rawEntry('2026-10-14', DateTime.utc(2026, 10, 14), 80.20),
        ], 0.20);
      });

      test('gap week (no 2026-10-05) → both report 0.15', () {
        // priors 2026-09-21 = 7×79.80, 2026-09-28 = 7×80.00, nothing on
        // 2026-10-05 → weeksBetween = 2.
        // (80.29 − 80.00) / 2 = 0.145 → 0.15 half-up
        expectBothPaces([
          ..._raw0921At7980(),
          ..._raw0928(80.00),
          _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.29),
        ], 0.15);
      });
    });
    group('weight and workout ISO-week agreement near midnight (risk #3)', () {
      // Per-test record
      // - Behaviour asserted: which ISO week a near-midnight entry belongs to
      //   under both offsets on both paths (weight by stored local date,
      //   workout by DTO localDate), and that both land in the same slot.
      // - Regression caught: someone switching to toUtc() grouping, dropping
      //   toLocal(), or computing the week from the instant.
      // - Research source: research §2 (predicted outcomes table,
      //   testability options), open question 5.
      // - Edge/boundary: Sun 23:30 / Mon 00:30, ±offsets, ISO week 53 → year
      //   boundary, device TZ change.
      // - Anti-pattern avoided: tests passing only in the CI TZ; noon
      //   timestamps that never hit a boundary.

      // Week-53 rows use now = Wed 2027-01-06 12:00Z (current week 2027-01-04,
      // previous 2026-12-28) so both Mondays sit inside the 12-week window.
      final week53Now = DateTime.utc(2027, 1, 6, 12);

      final rows =
          <
            ({
              String label,
              String startTime,
              DateTime Function(DateTime) toLocal,
              String dateIso,
              DateTime date,
              String weekStartIso,
              DateTime now,
            })
          >[
            (
              label: 'Sun 2026-10-11 23:30 at +2',
              startTime: '2026-10-11T21:30:00Z',
              toLocal: _plus2,
              dateIso: '2026-10-11',
              date: DateTime.utc(2026, 10, 11),
              weekStartIso: '2026-10-05',
              now: refNow,
            ),
            (
              label: 'Mon 2026-10-12 00:30 at +2',
              startTime: '2026-10-11T22:30:00Z',
              toLocal: _plus2,
              dateIso: '2026-10-12',
              date: DateTime.utc(2026, 10, 12),
              weekStartIso: '2026-10-12',
              now: refNow,
            ),
            (
              label: 'Sun 2026-10-11 23:30 at -5',
              startTime: '2026-10-12T04:30:00Z',
              toLocal: _minus5,
              dateIso: '2026-10-11',
              date: DateTime.utc(2026, 10, 11),
              weekStartIso: '2026-10-05',
              now: refNow,
            ),
            (
              label: 'Mon 2026-10-12 00:30 at -5',
              startTime: '2026-10-12T05:30:00Z',
              toLocal: _minus5,
              dateIso: '2026-10-12',
              date: DateTime.utc(2026, 10, 12),
              weekStartIso: '2026-10-12',
              now: refNow,
            ),
            (
              label: 'Sun 2027-01-03 23:30 (ISO week 53) at -5',
              startTime: '2027-01-04T04:30:00Z',
              toLocal: _minus5,
              dateIso: '2027-01-03',
              date: DateTime.utc(2027, 1, 3),
              weekStartIso: '2026-12-28',
              now: week53Now,
            ),
            (
              label: 'Mon 2027-01-04 00:30 at +2',
              startTime: '2027-01-03T22:30:00Z',
              toLocal: _plus2,
              dateIso: '2027-01-04',
              date: DateTime.utc(2027, 1, 4),
              weekStartIso: '2027-01-04',
              now: week53Now,
            ),
          ];

      for (final row in rows) {
        test('${row.label} → both paths in week ${row.weekStartIso}', () {
          final overview = WeeklyProgressCalculator.calculate(
            allWeightSummaries: WeeklyWeightSummaryEntity.groupEntriesByIsoWeek(
              [_rawEntry(row.dateIso, row.date, 80.00)],
            ),
            workoutSummaries: [_rawWorkoutWeek(row.startTime, row.toLocal)],
            now: row.now,
          );

          final weightSlots = overview.calendarWeeks
              .where((s) => s.averageWeightKg != null)
              .toList();
          final workoutSlots = overview.calendarWeeks
              .where((s) => s.workoutCount > 0)
              .toList();

          expect(weightSlots, hasLength(1));
          expect(weightSlots.single.weekStartIso, equals(row.weekStartIso));
          expect(weightSlots.single.averageWeightKg, equals(80.00));
          expect(workoutSlots, hasLength(1));
          expect(workoutSlots.single.weekStartIso, equals(row.weekStartIso));
          expect(workoutSlots.single.workoutCount, equals(1));
        });
      }

      test('documents divergence after device timezone change', () {
        // Accepted behaviour (research §2 divergence case (a)): the weight
        // date is stored as a calendar date and stays frozen; the workout
        // localDate is re-derived from the Hevy instant on every fetch.
        // Weight logged Mon 2026-10-12 00:30 at +2 → stored 2026-10-12.
        final weights = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
          _rawEntry('2026-10-12', DateTime.utc(2026, 10, 12), 80.00),
        ]);
        // Same session in Hevy: 2026-10-11T22:30:00Z.
        const hevyInstant = '2026-10-11T22:30:00Z';

        // Before the move (+2): both in week 2026-10-12.
        final before = WeeklyProgressCalculator.calculate(
          allWeightSummaries: weights,
          workoutSummaries: [_rawWorkoutWeek(hevyInstant, _plus2)],
          now: refNow,
        );
        expect(before.calendarWeeks[11].weekStartIso, equals('2026-10-12'));
        expect(before.calendarWeeks[11].averageWeightKg, equals(80.00));
        expect(before.calendarWeeks[11].workoutCount, equals(1));

        // After the device moves to -5: 22:30Z → Sun 2026-10-11 17:30 local,
        // so the workout moves to week 2026-10-05 while the weight stays.
        final after = WeeklyProgressCalculator.calculate(
          allWeightSummaries: weights,
          workoutSummaries: [_rawWorkoutWeek(hevyInstant, _minus5)],
          now: refNow,
        );
        expect(after.calendarWeeks[10].weekStartIso, equals('2026-10-05'));
        expect(after.calendarWeeks[10].averageWeightKg, isNull);
        expect(after.calendarWeeks[10].workoutCount, equals(1));
        expect(after.calendarWeeks[11].weekStartIso, equals('2026-10-12'));
        expect(after.calendarWeeks[11].averageWeightKg, equals(80.00));
        expect(after.calendarWeeks[11].workoutCount, equals(0));
      });
    });
  });
}
