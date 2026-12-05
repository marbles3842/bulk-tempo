import 'package:bulk_tempo/core/utils/week_date_utils.dart';
import 'package:bulk_tempo/features/dashboard/domain/calculators/pace_assessment_calculator.dart';
import 'package:bulk_tempo/features/dashboard/domain/models/pace_assessment_entity.dart';
import 'package:bulk_tempo/features/gain_target/domain/models/gain_target_entity.dart';
import 'package:bulk_tempo/features/weight/domain/models/weekly_weight_summary_entity.dart';
import 'package:bulk_tempo/features/weight/domain/models/weight_entry_entity.dart';
import 'package:bulk_tempo/features/workout/domain/models/weekly_workout_summary_entity.dart';
import 'package:bulk_tempo/features/workout/domain/models/workout_entity.dart';
import 'package:bulk_tempo/features/workout/domain/models/workout_exercise_entity.dart';
import 'package:bulk_tempo/features/workout/domain/models/workout_set_entity.dart';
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

WorkoutEntity _createWorkout({
  required String id,
  required String localDateIso,
  required DateTime startTime,
  required List<WorkoutExerciseEntity> exercises,
}) {
  final date = WeekDateUtils.tryParseIsoDate(localDateIso)!;
  return WorkoutEntity(
    id: id,
    title: 'Workout $id',
    startTime: startTime,
    endTime: startTime.add(const Duration(hours: 1)),
    localDate: date,
    localDateIso: localDateIso,
    exercises: exercises,
  );
}

WeeklyWorkoutSummaryEntity _createWorkoutSummary({
  required String weekStartIso,
  List<WorkoutEntity>? workouts,
  int workoutCount = 2,
}) {
  final monday = WeekDateUtils.tryParseIsoDate(weekStartIso)!;
  final sunday = WeekDateUtils.endOfIsoWeekUtc(monday);
  if (workouts != null) {
    final totalSets = workouts.fold<int>(
      0,
      (sum, w) => sum + w.workingSetsCount,
    );
    final totalVol = WeekDateUtils.roundToTwoDecimals(
      workouts.fold<double>(0.0, (sum, w) => sum + w.totalVolumeKg),
    );
    return WeeklyWorkoutSummaryEntity(
      weekStartIso: weekStartIso,
      weekStartMonday: monday,
      weekEndSunday: sunday,
      workouts: workouts,
      workoutCount: workouts.length,
      totalWorkingSets: totalSets,
      totalVolumeKg: totalVol,
    );
  }

  if (workoutCount <= 0) {
    return WeeklyWorkoutSummaryEntity(
      weekStartIso: weekStartIso,
      weekStartMonday: monday,
      weekEndSunday: sunday,
      workouts: const [],
      workoutCount: 0,
      totalWorkingSets: 0,
      totalVolumeKg: 0.0,
    );
  }

  final defaultWorkouts = List.generate(
    workoutCount,
    (index) => _createWorkout(
      id: 'w_${weekStartIso}_$index',
      localDateIso: weekStartIso,
      startTime: monday.add(Duration(hours: 10 + index)),
      exercises: [
        const WorkoutExerciseEntity(
          index: 0,
          title: 'Bench Press',
          exerciseTemplateId: 'bench_press',
          sets: [
            WorkoutSetEntity(index: 0, type: 'normal', weightKg: 80.0, reps: 8),
          ],
        ),
      ],
    ),
  );

  return _createWorkoutSummary(
    weekStartIso: weekStartIso,
    workouts: defaultWorkouts,
  );
}

// ---------------------------------------------------------------------------
// Raw-entry fixture helpers (risk #1 hand-computed table).
//
// These build weeks from explicit daily weigh-ins and run them through the real
// `WeeklyWeightSummaryEntity.groupEntriesByIsoWeek`, so the weekly mean is
// computed by production code rather than supplied by the fixture. Dates are
// literal strings + literal `DateTime.utc(y, m, d)`; nothing is derived through
// `WeekDateUtils`.
// ---------------------------------------------------------------------------

/// Fixed `updatedAt` instant shared by every raw fixture entry.
final DateTime _rawFixtureUpdatedAt = DateTime.utc(2026, 10, 14, 12);

typedef _RawDay = (String dateIso, DateTime date);

/// Mon 2026-09-21 .. Sun 2026-09-27.
final List<_RawDay> _week0921Days = [
  ('2026-09-21', DateTime.utc(2026, 9, 21)),
  ('2026-09-22', DateTime.utc(2026, 9, 22)),
  ('2026-09-23', DateTime.utc(2026, 9, 23)),
  ('2026-09-24', DateTime.utc(2026, 9, 24)),
  ('2026-09-25', DateTime.utc(2026, 9, 25)),
  ('2026-09-26', DateTime.utc(2026, 9, 26)),
  ('2026-09-27', DateTime.utc(2026, 9, 27)),
];

/// Mon 2026-09-28 .. Sun 2026-10-04.
final List<_RawDay> _week0928Days = [
  ('2026-09-28', DateTime.utc(2026, 9, 28)),
  ('2026-09-29', DateTime.utc(2026, 9, 29)),
  ('2026-09-30', DateTime.utc(2026, 9, 30)),
  ('2026-10-01', DateTime.utc(2026, 10, 1)),
  ('2026-10-02', DateTime.utc(2026, 10, 2)),
  ('2026-10-03', DateTime.utc(2026, 10, 3)),
  ('2026-10-04', DateTime.utc(2026, 10, 4)),
];

/// Mon 2026-10-05 .. Sun 2026-10-11.
final List<_RawDay> _week1005Days = [
  ('2026-10-05', DateTime.utc(2026, 10, 5)),
  ('2026-10-06', DateTime.utc(2026, 10, 6)),
  ('2026-10-07', DateTime.utc(2026, 10, 7)),
  ('2026-10-08', DateTime.utc(2026, 10, 8)),
  ('2026-10-09', DateTime.utc(2026, 10, 9)),
  ('2026-10-10', DateTime.utc(2026, 10, 10)),
  ('2026-10-11', DateTime.utc(2026, 10, 11)),
];

/// Mon 2026-10-12 .. Wed 2026-10-14 (current week, up to the fixed clock).
final List<_RawDay> _week1012DaysUpToNow = [
  ('2026-10-12', DateTime.utc(2026, 10, 12)),
  ('2026-10-13', DateTime.utc(2026, 10, 13)),
  ('2026-10-14', DateTime.utc(2026, 10, 14)),
];

WeightEntryEntity _rawEntry(String dateIso, DateTime date, double weightKg) {
  return WeightEntryEntity(
    dateIso: dateIso,
    date: date,
    weightKg: weightKg,
    updatedAt: _rawFixtureUpdatedAt,
  );
}

/// One raw entry per listed day, each with [weightKg].
List<WeightEntryEntity> _rawSameWeight(List<_RawDay> days, double weightKg) {
  return [for (final (iso, date) in days) _rawEntry(iso, date, weightKg)];
}

/// One raw entry per listed day, pairing days and [weightsKg] by index.
List<WeightEntryEntity> _rawWeights(
  List<_RawDay> days,
  List<double> weightsKg,
) {
  assert(days.length >= weightsKg.length);
  return [
    for (var i = 0; i < weightsKg.length; i++)
      _rawEntry(days[i].$1, days[i].$2, weightsKg[i]),
  ];
}

/// Builds weekly summaries from raw entries via the production grouping.
List<WeeklyWeightSummaryEntity> _summariesFromRawEntries(
  List<WeightEntryEntity> entries,
) {
  return WeeklyWeightSummaryEntity.groupEntriesByIsoWeek(entries);
}

/// Default priors: 2026-09-28 = 7×79.80, 2026-10-05 = 7×80.00.
List<WeightEntryEntity> _defaultPriors() => [
  ..._rawSameWeight(_week0928Days, 79.80),
  ..._rawSameWeight(_week1005Days, 80.00),
];

/// Gap / previous-week-assessed priors: 2026-09-21 = 7×79.80,
/// 2026-09-28 = 7×80.00 (nothing on 2026-10-05).
List<WeightEntryEntity> _gapPriors() => [
  ..._rawSameWeight(_week0921Days, 79.80),
  ..._rawSameWeight(_week0928Days, 80.00),
];

class _StatusRow {
  final String name;
  final List<WeightEntryEntity> entries;
  final GainTargetEntity? target;
  final String assessedWeekIso;
  final double mean;
  final double pace;
  final PaceAssessmentStatus status;
  final int days;
  final bool partial;

  const _StatusRow({
    required this.name,
    required this.entries,
    this.target,
    this.assessedWeekIso = '2026-10-12',
    required this.mean,
    required this.pace,
    required this.status,
    required this.days,
    required this.partial,
  });
}

void main() {
  group('PaceAssessmentCalculator', () {
    // Reference date: Wednesday 2026-10-14.
    // Current ISO week Monday: 2026-10-12 (Sunday 2026-10-18).
    // Previous ISO week Monday: 2026-10-05.
    // 12-week window starts at: 2026-07-27.
    final refNow = DateTime.utc(2026, 10, 14, 15, 30);
    const defaultTarget = GainTargetEntity(
      minWeeklyGainKg: 0.15,
      maxWeeklyGainKg: 0.25,
    );

    group('computeBaselineStatus', () {
      test('returns stagnant when paceKgPerWeek <= 0.0', () {
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: 0.0,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.stagnant),
        );
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: -0.20,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.stagnant),
        );
      });

      test('returns tooSlow when 0.0 < paceKgPerWeek < minWeeklyGainKg', () {
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: 0.01,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.tooSlow),
        );
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: 0.14,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.tooSlow),
        );
      });

      test(
        'returns onTarget when minWeeklyGainKg <= paceKgPerWeek <= maxWeeklyGainKg',
        () {
          expect(
            PaceAssessmentCalculator.computeBaselineStatus(
              paceKgPerWeek: 0.15,
              target: defaultTarget,
            ),
            equals(PaceAssessmentStatus.onTarget),
          );
          expect(
            PaceAssessmentCalculator.computeBaselineStatus(
              paceKgPerWeek: 0.20,
              target: defaultTarget,
            ),
            equals(PaceAssessmentStatus.onTarget),
          );
          expect(
            PaceAssessmentCalculator.computeBaselineStatus(
              paceKgPerWeek: 0.25,
              target: defaultTarget,
            ),
            equals(PaceAssessmentStatus.onTarget),
          );
        },
      );

      test('returns tooFast when paceKgPerWeek > maxWeeklyGainKg', () {
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: 0.26,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.tooFast),
        );
        expect(
          PaceAssessmentCalculator.computeBaselineStatus(
            paceKgPerWeek: 0.50,
            target: defaultTarget,
          ),
          equals(PaceAssessmentStatus.tooFast),
        );
      });
    });

    group('evaluateEligibility - ineligibility checks', () {
      final eligibleWeights = [
        _createWeightSummary(
          weekStartIso: '2026-09-21',
          averageWeightKg: 80.00,
        ),
        _createWeightSummary(
          weekStartIso: '2026-09-28',
          averageWeightKg: 80.20,
        ),
        _createWeightSummary(
          weekStartIso: '2026-10-12',
          averageWeightKg: 80.60,
        ),
      ];
      final eligibleWorkouts = [
        _createWorkoutSummary(weekStartIso: '2026-10-12', workoutCount: 3),
      ];

      test('returns missingGainTarget when gainTarget is null or invalid', () {
        final nullResult = PaceAssessmentCalculator.evaluateEligibility(
          weightSummaries: eligibleWeights,
          workoutSummaries: eligibleWorkouts,
          isWorkoutConfigured: true,
          gainTarget: null,
          localeCode: 'en',
          now: refNow,
        );

        expect(
          nullResult,
          equals(
            const PaceAssessmentIneligible(
              PaceAssessmentIneligibilityReason.missingGainTarget,
              recordedWeightWeeksCount: 3,
              priorWeightWeeksCount: 2,
            ),
          ),
        );

        final invalidResult = PaceAssessmentCalculator.evaluateEligibility(
          weightSummaries: eligibleWeights,
          workoutSummaries: eligibleWorkouts,
          isWorkoutConfigured: true,
          gainTarget: const GainTargetEntity(
            minWeeklyGainKg: 0.30,
            maxWeeklyGainKg: 0.20,
          ),
          localeCode: 'en',
          now: refNow,
        );

        expect(
          invalidResult,
          equals(
            const PaceAssessmentIneligible(
              PaceAssessmentIneligibilityReason.missingGainTarget,
              recordedWeightWeeksCount: 3,
              priorWeightWeeksCount: 2,
            ),
          ),
        );
      });

      test('returns workoutUnconfigured when isWorkoutConfigured is false', () {
        final result = PaceAssessmentCalculator.evaluateEligibility(
          weightSummaries: eligibleWeights,
          workoutSummaries: eligibleWorkouts,
          isWorkoutConfigured: false,
          gainTarget: defaultTarget,
          localeCode: 'en',
          now: refNow,
        );

        expect(
          result,
          equals(
            const PaceAssessmentIneligible(
              PaceAssessmentIneligibilityReason.workoutUnconfigured,
              recordedWeightWeeksCount: 3,
              priorWeightWeeksCount: 2,
            ),
          ),
        );
      });

      test(
        'returns noWorkoutsInWindow when workoutSummaries in 12-week window has 0 workouts',
        () {
          final emptyResult = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: eligibleWeights,
            workoutSummaries: const [],
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );

          expect(
            emptyResult,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.noWorkoutsInWindow,
                recordedWeightWeeksCount: 3,
                priorWeightWeeksCount: 2,
              ),
            ),
          );

          // Workout outside the 12-week window (before 2026-07-27) + zero-workout week inside window
          final outsideWindowResult =
              PaceAssessmentCalculator.evaluateEligibility(
                weightSummaries: eligibleWeights,
                workoutSummaries: [
                  _createWorkoutSummary(
                    weekStartIso: '2026-07-20',
                    workoutCount: 4,
                  ),
                  _createWorkoutSummary(
                    weekStartIso: '2026-10-12',
                    workoutCount: 0,
                  ),
                ],
                isWorkoutConfigured: true,
                gainTarget: defaultTarget,
                localeCode: 'en',
                now: refNow,
              );

          expect(
            outsideWindowResult,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.noWorkoutsInWindow,
                recordedWeightWeeksCount: 3,
                priorWeightWeeksCount: 2,
              ),
            ),
          );
        },
      );

      test(
        'returns insufficientWeightWeeks when fewer than 2 prior recorded weight weeks exist in 12-week window',
        () {
          // 0 weight weeks
          final zeroWeeks = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: const [],
            workoutSummaries: eligibleWorkouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );
          expect(
            zeroWeeks,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 0,
                priorWeightWeeksCount: 0,
              ),
            ),
          );

          // 1 weight week (current week only -> 0 prior weeks)
          final oneWeek = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: [
              _createWeightSummary(
                weekStartIso: '2026-10-12',
                averageWeightKg: 80.50,
              ),
            ],
            workoutSummaries: eligibleWorkouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );
          expect(
            oneWeek,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 1,
                priorWeightWeeksCount: 0,
              ),
            ),
          );

          // 2 weight weeks in window + 1 outside window (2026-07-20 is before 2026-07-27) -> only 1 prior week in window
          final twoWeeksInWindow = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: [
              _createWeightSummary(
                weekStartIso: '2026-07-20',
                averageWeightKg: 79.50,
              ),
              _createWeightSummary(
                weekStartIso: '2026-10-05',
                averageWeightKg: 80.30,
              ),
              _createWeightSummary(
                weekStartIso: '2026-10-12',
                averageWeightKg: 80.50,
              ),
            ],
            workoutSummaries: eligibleWorkouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );
          expect(
            twoWeeksInWindow,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 2,
                priorWeightWeeksCount: 1,
              ),
            ),
          );
        },
      );

      test(
        'returns insufficientWeightWeeks when latest weight week in window is stale (>1 week old)',
        () {
          // 3 recorded weeks in window, but latest is 2026-09-28 (2 weeks before current week 2026-10-12)
          final staleResult = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: [
              _createWeightSummary(
                weekStartIso: '2026-09-14',
                averageWeightKg: 80.00,
              ),
              _createWeightSummary(
                weekStartIso: '2026-09-21',
                averageWeightKg: 80.20,
              ),
              _createWeightSummary(
                weekStartIso: '2026-09-28',
                averageWeightKg: 80.40,
              ),
            ],
            workoutSummaries: eligibleWorkouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );

          expect(
            staleResult,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 3,
                priorWeightWeeksCount: 2,
              ),
            ),
          );
        },
      );
    });

    group('evaluateEligibility - eligible context & aggregation', () {
      test(
        'eligible current partial week (loggedDaysCount < 7) + 2 non-adjacent prior weight weeks + 0-workout rest week in window',
        () {
          // Current week: 2026-10-12 (3 days logged -> partial week)
          // Prior weight week 2: 2026-09-28 (7 days logged, 0 workouts -> rest week)
          // Prior weight week 1: 2026-09-07 (7 days logged, 2 workouts; non-adjacent to 2026-09-28)
          final weights = [
            _createWeightSummary(
              weekStartIso: '2026-10-12',
              averageWeightKg: 80.60,
              loggedDaysCount: 3,
            ),
            _createWeightSummary(
              weekStartIso: '2026-09-07',
              averageWeightKg: 79.60,
              loggedDaysCount: 7,
            ),
            _createWeightSummary(
              weekStartIso: '2026-09-28',
              averageWeightKg: 80.20,
              loggedDaysCount: 7,
            ),
          ];

          final workouts = [
            _createWorkoutSummary(weekStartIso: '2026-09-07', workoutCount: 2),
            // 2026-09-28 intentionally has 0 workouts (rest/deload week)
            _createWorkoutSummary(weekStartIso: '2026-10-12', workoutCount: 3),
          ];

          final result = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: weights,
            workoutSummaries: workouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'PL',
            now: refNow,
          );

          expect(result, isA<PaceAssessmentEligible>());
          final input = (result as PaceAssessmentEligible).input;

          expect(input.localeCode, equals('pl'));
          expect(input.gainTarget, equals(defaultTarget));
          // Pace from 2026-09-28 (80.20) to 2026-10-12 (80.60) over 2 weeks = +0.20 kg/wk
          expect(input.currentPaceKgPerWeek, equals(0.20));
          expect(input.baselineStatus, equals(PaceAssessmentStatus.onTarget));

          // Assessed week checks
          expect(input.assessedWeek.weekStartIso, equals('2026-10-12'));
          expect(input.assessedWeek.averageWeightKg, equals(80.60));
          expect(input.assessedWeek.loggedWeightDaysCount, equals(3));
          expect(input.assessedWeek.isCurrentWeek, isTrue);
          expect(input.assessedWeek.isPartialWeek, isTrue);
          expect(input.assessedWeek.paceKgPerWeek, equals(0.20));
          expect(input.assessedWeek.workoutCount, equals(3));
          expect(input.assessedWeek.totalWorkingSets, equals(3));
          expect(input.assessedWeek.totalVolumeKg, equals(1920.0));
          expect(input.assessedWeek.exercises, hasLength(1));

          // Prior weeks checks (sorted chronologically: 2026-09-07, then 2026-09-28)
          expect(input.priorWeeks, hasLength(2));
          final prior1 = input.priorWeeks[0];
          expect(prior1.weekStartIso, equals('2026-09-07'));
          expect(prior1.averageWeightKg, equals(79.60));
          expect(prior1.loggedWeightDaysCount, equals(7));
          expect(prior1.isCurrentWeek, isFalse);
          expect(prior1.isPartialWeek, isFalse);
          expect(prior1.paceKgPerWeek, isNull);
          expect(prior1.workoutCount, equals(2));

          final prior2RestWeek = input.priorWeeks[1];
          expect(prior2RestWeek.weekStartIso, equals('2026-09-28'));
          expect(prior2RestWeek.averageWeightKg, equals(80.20));
          expect(prior2RestWeek.loggedWeightDaysCount, equals(7));
          expect(prior2RestWeek.isCurrentWeek, isFalse);
          expect(prior2RestWeek.isPartialWeek, isFalse);
          // Pace from 2026-09-07 (79.60) to 2026-09-28 (80.20) over 3 weeks = +0.20 kg/wk
          expect(prior2RestWeek.paceKgPerWeek, equals(0.20));
          // Rest week has 0 workouts and empty exercises
          expect(prior2RestWeek.workoutCount, equals(0));
          expect(prior2RestWeek.totalWorkingSets, equals(0));
          expect(prior2RestWeek.totalVolumeKg, equals(0.0));
          expect(prior2RestWeek.exercises, isEmpty);
        },
      );

      test(
        'eligible when latest weight week is immediately preceding ISO week',
        () {
          final weights = [
            _createWeightSummary(
              weekStartIso: '2026-09-21',
              averageWeightKg: 80.00,
            ),
            _createWeightSummary(
              weekStartIso: '2026-09-28',
              averageWeightKg: 80.10,
            ),
            _createWeightSummary(
              weekStartIso: '2026-10-05',
              averageWeightKg: 80.15,
              loggedDaysCount: 7,
            ),
          ];
          final workouts = [
            _createWorkoutSummary(weekStartIso: '2026-10-05', workoutCount: 2),
          ];

          final result = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: weights,
            workoutSummaries: workouts,
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );

          expect(result, isA<PaceAssessmentEligible>());
          final input = (result as PaceAssessmentEligible).input;
          expect(input.assessedWeek.weekStartIso, equals('2026-10-05'));
          expect(input.assessedWeek.isCurrentWeek, isFalse);
          expect(input.assessedWeek.isPartialWeek, isFalse);
          expect(input.currentPaceKgPerWeek, equals(0.05));
          expect(input.baselineStatus, equals(PaceAssessmentStatus.tooSlow));
        },
      );

      test(
        'per-exercise bestWorkingSet tie-breaking and volume aggregation across multiple workouts in the same week',
        () {
          final monday = DateTime.utc(2026, 10, 12);
          final workout1 = _createWorkout(
            id: 'w1',
            localDateIso: '2026-10-12',
            startTime: monday.add(const Duration(hours: 9)),
            exercises: [
              const WorkoutExerciseEntity(
                index: 0,
                title: 'Bench Press',
                exerciseTemplateId: 'bench_press',
                sets: [
                  // Warmup set with heavier weight must be ignored
                  WorkoutSetEntity(
                    index: 0,
                    type: 'warmup',
                    weightKg: 100.0,
                    reps: 5,
                  ),
                  WorkoutSetEntity(
                    index: 1,
                    type: 'normal',
                    weightKg: 80.0,
                    reps: 8,
                  ),
                  WorkoutSetEntity(
                    index: 2,
                    type: 'normal',
                    weightKg: 85.0,
                    reps: 5,
                  ),
                ],
              ),
              const WorkoutExerciseEntity(
                index: 1,
                title: ' Pull Up ',
                exerciseTemplateId: '',
                sets: [
                  WorkoutSetEntity(
                    index: 0,
                    type: 'normal',
                    weightKg: 10.0,
                    reps: 6,
                  ),
                ],
              ),
            ],
          );

          final workout2 = _createWorkout(
            id: 'w2',
            localDateIso: '2026-10-15',
            startTime: monday.add(const Duration(days: 3, hours: 9)),
            exercises: [
              const WorkoutExerciseEntity(
                index: 0,
                title: 'Bench Press',
                exerciseTemplateId: 'bench_press',
                sets: [
                  // Same 85.0 kg top weight as workout1, but 6 reps beats 5 reps!
                  WorkoutSetEntity(
                    index: 0,
                    type: 'normal',
                    weightKg: 85.0,
                    reps: 6,
                  ),
                  // More reps (10) at lower weight (82.5) loses to 85.0 kg
                  WorkoutSetEntity(
                    index: 1,
                    type: 'normal',
                    weightKg: 82.5,
                    reps: 10,
                  ),
                ],
              ),
              const WorkoutExerciseEntity(
                index: 1,
                title: 'pull up',
                exerciseTemplateId: '',
                sets: [
                  // Higher weight (12.5 kg x 4) beats 10.0 kg x 6
                  WorkoutSetEntity(
                    index: 0,
                    type: 'normal',
                    weightKg: 12.5,
                    reps: 4,
                  ),
                ],
              ),
            ],
          );

          final workoutSummary = _createWorkoutSummary(
            weekStartIso: '2026-10-12',
            workouts: [workout2, workout1],
          );

          final result = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: [
              _createWeightSummary(
                weekStartIso: '2026-09-28',
                averageWeightKg: 80.00,
              ),
              _createWeightSummary(
                weekStartIso: '2026-10-05',
                averageWeightKg: 80.20,
              ),
              _createWeightSummary(
                weekStartIso: '2026-10-12',
                averageWeightKg: 80.40,
              ),
            ],
            workoutSummaries: [workoutSummary],
            isWorkoutConfigured: true,
            gainTarget: defaultTarget,
            localeCode: 'en',
            now: refNow,
          );

          expect(result, isA<PaceAssessmentEligible>());
          final exercises =
              (result as PaceAssessmentEligible).input.assessedWeek.exercises;
          expect(exercises, hasLength(2));

          final bench = exercises[0];
          expect(bench.exerciseTemplateId, equals('bench_press'));
          expect(bench.title, equals('Bench Press'));
          expect(bench.workingSetsCount, equals(4));
          // Volume: (80*8 + 85*5) + (85*6 + 82.5*10) = 1065 + 1335 = 2400.0
          expect(bench.totalVolumeKg, equals(2400.0));
          expect(bench.bestWeightKg, equals(85.0));
          expect(bench.bestReps, equals(6));

          final pullUp = exercises[1];
          expect(pullUp.exerciseTemplateId, isEmpty);
          expect(pullUp.title, equals('Pull Up'));
          expect(pullUp.workingSetsCount, equals(2));
          // Volume: (10*6) + (12.5*4) = 60 + 50 = 110.0
          expect(pullUp.totalVolumeKg, equals(110.0));
          expect(pullUp.bestWeightKg, equals(12.5));
          expect(pullUp.bestReps, equals(4));
        },
      );

      test(
        'fingerprint is deterministic and sensitive to weight, workout, target, and locale changes',
        () {
          final w1 = _createWeightSummary(
            weekStartIso: '2026-09-28',
            averageWeightKg: 80.00,
          );
          final w2 = _createWeightSummary(
            weekStartIso: '2026-10-05',
            averageWeightKg: 80.20,
          );
          final w3 = _createWeightSummary(
            weekStartIso: '2026-10-12',
            averageWeightKg: 80.40,
          );
          final wo = _createWorkoutSummary(
            weekStartIso: '2026-10-12',
            workoutCount: 3,
          );

          final baseResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [w1, w2, w3],
                    workoutSummaries: [wo],
                    isWorkoutConfigured: true,
                    gainTarget: defaultTarget,
                    localeCode: 'en',
                    now: refNow,
                  )
                  as PaceAssessmentEligible;

          // Reordered input lists and different time on same day produce identical fingerprint
          final reorderedResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [w3, w1, w2],
                    workoutSummaries: [wo],
                    isWorkoutConfigured: true,
                    gainTarget: defaultTarget,
                    localeCode: ' EN ',
                    now: DateTime.utc(2026, 10, 16, 8, 0),
                  )
                  as PaceAssessmentEligible;

          expect(
            reorderedResult.input.fingerprint,
            equals(baseResult.input.fingerprint),
          );

          // 1. Sensitive to weight change
          final weightChangedResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [
                      w1,
                      w2,
                      _createWeightSummary(
                        weekStartIso: '2026-10-12',
                        averageWeightKg: 80.45,
                      ),
                    ],
                    workoutSummaries: [wo],
                    isWorkoutConfigured: true,
                    gainTarget: defaultTarget,
                    localeCode: 'en',
                    now: refNow,
                  )
                  as PaceAssessmentEligible;
          expect(
            weightChangedResult.input.fingerprint,
            isNot(equals(baseResult.input.fingerprint)),
          );

          // 2. Sensitive to workout change
          final workoutChangedResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [w1, w2, w3],
                    workoutSummaries: [
                      _createWorkoutSummary(
                        weekStartIso: '2026-10-12',
                        workoutCount: 4,
                      ),
                    ],
                    isWorkoutConfigured: true,
                    gainTarget: defaultTarget,
                    localeCode: 'en',
                    now: refNow,
                  )
                  as PaceAssessmentEligible;
          expect(
            workoutChangedResult.input.fingerprint,
            isNot(equals(baseResult.input.fingerprint)),
          );

          // 3. Sensitive to target change
          final targetChangedResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [w1, w2, w3],
                    workoutSummaries: [wo],
                    isWorkoutConfigured: true,
                    gainTarget: const GainTargetEntity(
                      minWeeklyGainKg: 0.20,
                      maxWeeklyGainKg: 0.30,
                    ),
                    localeCode: 'en',
                    now: refNow,
                  )
                  as PaceAssessmentEligible;
          expect(
            targetChangedResult.input.fingerprint,
            isNot(equals(baseResult.input.fingerprint)),
          );

          // 4. Sensitive to locale change
          final localeChangedResult =
              PaceAssessmentCalculator.evaluateEligibility(
                    weightSummaries: [w1, w2, w3],
                    workoutSummaries: [wo],
                    isWorkoutConfigured: true,
                    gainTarget: defaultTarget,
                    localeCode: 'pl',
                    now: refNow,
                  )
                  as PaceAssessmentEligible;
          expect(
            localeChangedResult.input.fingerprint,
            isNot(equals(baseResult.input.fingerprint)),
          );
        },
      );
    });

    group('evaluateEligibility — hand-computed status table (risk #1)', () {
      // Per-test record
      // - Behaviour asserted: the user-visible baseline status and pace for
      //   realistic weeks, computed from raw weigh-ins (averaging → pace →
      //   eligibility), not only through computeBaselineStatus.
      // - Regression caught: a change to averaging, weighting, rounding order,
      //   boundary inclusivity or target plumbing.
      // - Research source: research §1, §4 audit rows "Single weigh-in",
      //   "3/7-day", "Outlier", "Boundaries".
      // - Edge/boundary: exact min/max/zero, values that round onto a
      //   boundary, binary drift, a non-default target.
      // - Anti-pattern avoided: oracle copied from the calculator; fixtures
      //   that pass the weekly average in directly.
      //
      // Oracle (plan rule, decimal arithmetic): weekly mean = unweighted mean
      // of one entry per day, rounded half-up to 2 dp; pace = (assessed mean −
      // previous recorded week mean) / weeksBetween, rounded half-up to 2 dp;
      // status: pace <= 0 → stagnant; pace < min → tooSlow; pace <= max →
      // onTarget (min and max inclusive); else tooFast.
      // Unless a row says otherwise: priors 2026-09-28 = 7×79.80 and
      // 2026-10-05 = 7×80.00, assessed = current week 2026-10-12, target
      // 0.15–0.25.
      final rows = <_StatusRow>[
        _StatusRow(
          name: 'single weigh-in → onTarget, 1 day, partial',
          // mean 80.20 / 1 = 80.20; (80.20 − 80.00) / 1 = 0.20 → onTarget
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20),
          ],
          mean: 80.20,
          pace: 0.20,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: '3-day week → onTarget, 3 days, partial',
          // (80.10 + 80.30 + 80.20) / 3 = 240.60 / 3 = 80.20;
          // (80.20 − 80.00) / 1 = 0.20 → onTarget
          entries: [
            ..._defaultPriors(),
            ..._rawWeights(_week1012DaysUpToNow, [80.10, 80.30, 80.20]),
          ],
          mean: 80.20,
          pace: 0.20,
          status: PaceAssessmentStatus.onTarget,
          days: 3,
          partial: true,
        ),
        _StatusRow(
          name:
              '7-day full previous week (assessed 2026-10-05) → tooFast, 7 days, not partial',
          // priors 2026-09-21 = 79.80, 2026-09-28 = 80.00; no current-week
          // entries, so the assessed week is the previous week 2026-10-05.
          // (80.0 + 80.1 + 80.2 + 80.3 + 80.4 + 80.5 + 80.6) / 7
          //   = 562.1 / 7 = 80.30; (80.30 − 80.00) / 1 = 0.30 > 0.25 → tooFast
          entries: [
            ..._gapPriors(),
            ..._rawWeights(_week1005Days, [
              80.0,
              80.1,
              80.2,
              80.3,
              80.4,
              80.5,
              80.6,
            ]),
          ],
          assessedWeekIso: '2026-10-05',
          mean: 80.30,
          pace: 0.30,
          status: PaceAssessmentStatus.tooFast,
          days: 7,
          partial: false,
        ),
        _StatusRow(
          name:
              'outlier day (assessed 2026-10-05) → tooFast, no outlier handling',
          // A full 7-day week cannot sit in the current week without dates
          // after `now`, so this row uses the previous-week layout: priors
          // 2026-09-21 = 79.80, 2026-09-28 = 80.00, assessed 2026-10-05.
          // (6 × 80.10 + 81.50) / 7 = (480.60 + 81.50) / 7 = 562.10 / 7
          //   = 80.30; (80.30 − 80.00) / 1 = 0.30 > 0.25 → tooFast.
          // Without the outlier: 80.10 − 80.00 = 0.10 < 0.15 → tooSlow.
          entries: [
            ..._gapPriors(),
            ..._rawWeights(_week1005Days, [
              80.10,
              80.10,
              80.10,
              81.50,
              80.10,
              80.10,
              80.10,
            ]),
          ],
          assessedWeekIso: '2026-10-05',
          mean: 80.30,
          pace: 0.30,
          status: PaceAssessmentStatus.tooFast,
          days: 7,
          partial: false,
        ),
        _StatusRow(
          name: 'zero pace → stagnant',
          // (80.00 − 80.00) / 1 = 0.00 <= 0 → stagnant
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.00),
          ],
          mean: 80.00,
          pace: 0.00,
          status: PaceAssessmentStatus.stagnant,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'negative pace → stagnant',
          // (79.90 − 80.00) / 1 = −0.10 <= 0 → stagnant
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 79.90),
          ],
          mean: 79.90,
          pace: -0.10,
          status: PaceAssessmentStatus.stagnant,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'below min → tooSlow',
          // (80.14 − 80.00) / 1 = 0.14 < 0.15 → tooSlow
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.14),
          ],
          mean: 80.14,
          pace: 0.14,
          status: PaceAssessmentStatus.tooSlow,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'exact min → onTarget (min inclusive)',
          // (80.15 − 80.00) / 1 = 0.15 = min → onTarget (min inclusive)
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.15),
          ],
          mean: 80.15,
          pace: 0.15,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'exact max → onTarget (max inclusive)',
          // (80.25 − 80.00) / 1 = 0.25 = max → onTarget (max inclusive)
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.25),
          ],
          mean: 80.25,
          pace: 0.25,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'above max → tooFast',
          // (80.26 − 80.00) / 1 = 0.26 > 0.25 → tooFast
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.26),
          ],
          mean: 80.26,
          pace: 0.26,
          status: PaceAssessmentStatus.tooFast,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'mean rounds onto min → onTarget (raw 0.145 < min)',
          // (80.14 + 80.15) / 2 = 160.29 / 2 = 80.145 → 80.15 half-up;
          // (80.15 − 80.00) / 1 = 0.15 → onTarget (min inclusive).
          // Unrounded mean would give 0.145 < 0.15 → tooSlow.
          entries: [
            ..._defaultPriors(),
            ..._rawWeights(_week1012DaysUpToNow, [80.14, 80.15]),
          ],
          mean: 80.15,
          pace: 0.15,
          status: PaceAssessmentStatus.onTarget,
          days: 2,
          partial: true,
        ),
        _StatusRow(
          name: 'mean rounds above max → tooFast',
          // (80.25 + 80.26) / 2 = 160.51 / 2 = 80.255 → 80.26 half-up;
          // (80.26 − 80.00) / 1 = 0.26 > 0.25 → tooFast
          entries: [
            ..._defaultPriors(),
            ..._rawWeights(_week1012DaysUpToNow, [80.25, 80.26]),
          ],
          mean: 80.26,
          pace: 0.26,
          status: PaceAssessmentStatus.tooFast,
          days: 2,
          partial: true,
        ),
        _StatusRow(
          name: 'pace rounds onto min across a gap week → onTarget',
          // priors 2026-09-21 = 79.80, 2026-09-28 = 80.00, nothing on
          // 2026-10-05 → weeksBetween = 2.
          // (80.29 − 80.00) / 2 = 0.145 → 0.15 half-up → onTarget
          // (min inclusive; raw 0.145 < min)
          entries: [
            ..._gapPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.29),
          ],
          mean: 80.29,
          pace: 0.15,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'pace rounds above max across a gap week → tooFast',
          // same gap layout, weeksBetween = 2.
          // (80.51 − 80.00) / 2 = 0.255 → 0.26 half-up > 0.25 → tooFast
          entries: [
            ..._gapPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.51),
          ],
          mean: 80.51,
          pace: 0.26,
          status: PaceAssessmentStatus.tooFast,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name:
              'KNOWN GAP: binary rounding — gap-week pace 0.245 should round '
              'half-up to 0.25 but binary float yields 0.24; status onTarget '
              'either way',
          // same gap layout, weeksBetween = 2.
          // Decimal oracle: (80.49 − 80.00) / 2 = 0.245 → 0.25 half-up →
          // onTarget. Binary float: 80.49 − 80.00 = 0.48999… → 0.2449… →
          // 0.24 (still onTarget). Asserts the current pace value (0.24).
          entries: [
            ..._gapPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.49),
          ],
          mean: 80.49,
          pace: 0.24,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'non-default target 0.30–0.50, pace 0.40 → onTarget',
          // (80.40 − 80.00) / 1 = 0.40; 0.30 <= 0.40 <= 0.50 → onTarget
          // (default 0.15–0.25 would say tooFast)
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.40),
          ],
          target: const GainTargetEntity(
            minWeeklyGainKg: 0.30,
            maxWeeklyGainKg: 0.50,
          ),
          mean: 80.40,
          pace: 0.40,
          status: PaceAssessmentStatus.onTarget,
          days: 1,
          partial: true,
        ),
        _StatusRow(
          name: 'non-default target 0.30–0.50, pace 0.25 → tooSlow',
          // (80.25 − 80.00) / 1 = 0.25 < 0.30 → tooSlow
          // (default 0.15–0.25 would say onTarget)
          entries: [
            ..._defaultPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.25),
          ],
          target: const GainTargetEntity(
            minWeeklyGainKg: 0.30,
            maxWeeklyGainKg: 0.50,
          ),
          mean: 80.25,
          pace: 0.25,
          status: PaceAssessmentStatus.tooSlow,
          days: 1,
          partial: true,
        ),
      ];

      for (final row in rows) {
        test(row.name, () {
          // Workouts are not the subject under test; they only satisfy the
          // workout eligibility checks.
          final result = PaceAssessmentCalculator.evaluateEligibility(
            weightSummaries: _summariesFromRawEntries(row.entries),
            workoutSummaries: [
              _createWorkoutSummary(
                weekStartIso: '2026-10-12',
                workoutCount: 2,
              ),
            ],
            isWorkoutConfigured: true,
            gainTarget: row.target ?? defaultTarget,
            localeCode: 'en',
            now: refNow,
          );

          expect(result, isA<PaceAssessmentEligible>());
          final input = (result as PaceAssessmentEligible).input;
          expect(input.assessedWeek.weekStartIso, equals(row.assessedWeekIso));
          expect(input.assessedWeek.averageWeightKg, equals(row.mean));
          expect(input.currentPaceKgPerWeek, equals(row.pace));
          expect(input.assessedWeek.paceKgPerWeek, equals(row.pace));
          expect(input.baselineStatus, equals(row.status));
          expect(input.assessedWeek.loggedWeightDaysCount, equals(row.days));
          expect(input.assessedWeek.isPartialWeek, equals(row.partial));
        });
      }
    });

    group('evaluateEligibility — thin data sufficiency edges (risk #4)', () {
      // Per-test record
      // - Behaviour asserted: thin/failed/partial data is ineligible/missing/
      //   "Sync error", and the known gaps are explicitly pinned.
      // - Regression caught: an ineligible path becoming a status; error
      //   rendering "0"; reordering error vs eligibility; a gap week shown as 0.
      // - Research source: research §3, §4 rows "<2 prior weeks", "Gap week",
      //   "Zero-entry week", "Interrupted import", "Error vs 0"; open
      //   question 6.
      // - Edge/boundary: 1 vs 2 prior weeks, window edge, stale latest week,
      //   zero-entry week, 15-page cap, 429, failed refresh after success.
      // - Anti-pattern avoided: happy-path-only fixtures; asserting only that
      //   a state exists without the rendered value.
      //
      // Audit of the existing 'ineligibility checks' group: 0 and 1 recorded
      // weeks, an out-of-window week (07-20), a stale latest week (09-28) and
      // a window with no workouts (empty list and 0-count week) are already
      // pinned there, so they are not repeated here.
      //
      // Window (fixed clock): 2026-07-27 .. 2026-10-12 inclusive.

      PaceAssessmentEligibilityResult evaluate(
        List<WeeklyWeightSummaryEntity> weightSummaries,
      ) {
        // Workouts are not the subject under test; they only satisfy the
        // workout eligibility checks.
        return PaceAssessmentCalculator.evaluateEligibility(
          weightSummaries: weightSummaries,
          workoutSummaries: [
            _createWorkoutSummary(weekStartIso: '2026-10-12', workoutCount: 2),
          ],
          isWorkoutConfigured: true,
          gainTarget: defaultTarget,
          localeCode: 'en',
          now: refNow,
        );
      }

      test(
        'exactly 1 prior week (2026-10-05 + current) → insufficientWeightWeeks, recorded 2, prior 1',
        () {
          final result = evaluate(
            _summariesFromRawEntries([
              ..._rawSameWeight(_week1005Days, 80.00),
              _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20),
            ]),
          );

          expect(
            result,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 2,
                priorWeightWeeksCount: 1,
              ),
            ),
          );
        },
      );

      test(
        '2 non-adjacent prior weeks (2026-09-07, 2026-09-21 + current) → eligible',
        () {
          // (80.40 − 79.80) / 3 weeks (09-21 → 10-12) = 0.60 / 3 = 0.20
          //   → onTarget
          final result = evaluate(
            _summariesFromRawEntries([
              _rawEntry('2026-09-07', DateTime.utc(2026, 9, 7), 79.40),
              _rawEntry('2026-09-21', DateTime.utc(2026, 9, 21), 79.80),
              _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.40),
            ]),
          );

          expect(result, isA<PaceAssessmentEligible>());
          final input = (result as PaceAssessmentEligible).input;
          expect(input.assessedWeek.weekStartIso, equals('2026-10-12'));
          expect(
            input.priorWeeks.map((w) => w.weekStartIso).toList(),
            equals(['2026-09-07', '2026-09-21']),
          );
          expect(input.currentPaceKgPerWeek, equals(0.20));
          expect(input.baselineStatus, equals(PaceAssessmentStatus.onTarget));
        },
      );

      test(
        'window edge: 2026-07-20 (outside) + 2026-07-27 + current → insufficientWeightWeeks, recorded 2, prior 1',
        () {
          final result = evaluate(
            _summariesFromRawEntries([
              _rawEntry('2026-07-20', DateTime.utc(2026, 7, 20), 79.00),
              _rawEntry('2026-07-27', DateTime.utc(2026, 7, 27), 79.10),
              _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.00),
            ]),
          );

          expect(
            result,
            equals(
              const PaceAssessmentIneligible(
                PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
                recordedWeightWeeksCount: 2,
                priorWeightWeeksCount: 1,
              ),
            ),
          );
        },
      );

      test(
        'window edge: 2026-07-27 (first window week, inclusive) + 2026-08-03 + current → eligible',
        () {
          // (80.00 − 79.00) / 10 weeks (08-03 → 10-12) = 0.10 → tooSlow
          final result = evaluate(
            _summariesFromRawEntries([
              _rawEntry('2026-07-27', DateTime.utc(2026, 7, 27), 78.90),
              _rawEntry('2026-08-03', DateTime.utc(2026, 8, 3), 79.00),
              _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.00),
            ]),
          );

          expect(result, isA<PaceAssessmentEligible>());
          final input = (result as PaceAssessmentEligible).input;
          expect(
            input.priorWeeks.map((w) => w.weekStartIso).toList(),
            equals(['2026-07-27', '2026-08-03']),
          );
          expect(input.currentPaceKgPerWeek, equals(0.10));
          expect(input.baselineStatus, equals(PaceAssessmentStatus.tooSlow));
        },
      );

      test('zero-entry week summary is ignored by the week counts', () {
        // Built directly (not via groupEntriesByIsoWeek): grouping never
        // emits a week with no entries, but the calculator filters
        // `loggedDaysCount <= 0` defensively and this pins that filter.
        final zeroEntryWeek = WeeklyWeightSummaryEntity(
          weekStartIso: '2026-09-28',
          weekStartMonday: DateTime.utc(2026, 9, 28),
          weekEndSunday: DateTime.utc(2026, 10, 4),
          averageWeightKg: 0.0,
          entries: const [],
        );

        final result = evaluate([
          zeroEntryWeek,
          ..._summariesFromRawEntries([
            ..._rawSameWeight(_week1005Days, 80.00),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20),
          ]),
        ]);

        // Counting the empty week would give recorded 3 / prior 2 → eligible.
        expect(
          result,
          equals(
            const PaceAssessmentIneligible(
              PaceAssessmentIneligibilityReason.insufficientWeightWeeks,
              recordedWeightWeeksCount: 2,
              priorWeightWeeksCount: 1,
            ),
          ),
        );
      });

      test('KNOWN GAP: gap-interpolated pace is presented as confident — '
          'intended: a pace spanning a missing week (2026-10-05) is flagged '
          'as interpolated; current: plain pace with no gap flag (research '
          '§3 "Gap weeks")', () {
        // priors 2026-09-21 = 79.80, 2026-09-28 = 80.00, nothing on 10-05.
        // (80.60 − 80.00) / 2 weeks = 0.30 > 0.25 → tooFast
        final result = evaluate(
          _summariesFromRawEntries([
            ..._gapPriors(),
            _rawEntry('2026-10-13', DateTime.utc(2026, 10, 13), 80.60),
          ]),
        );

        expect(result, isA<PaceAssessmentEligible>());
        final input = (result as PaceAssessmentEligible).input;
        expect(input.currentPaceKgPerWeek, equals(0.30));
        expect(input.assessedWeek.paceKgPerWeek, equals(0.30));
        expect(input.baselineStatus, equals(PaceAssessmentStatus.tooFast));
        // The missing week is simply absent: no placeholder week and no
        // interpolation/gap field exists on the input entity.
        expect(
          input.priorWeeks.map((w) => w.weekStartIso).toList(),
          equals(['2026-09-21', '2026-09-28']),
        );
      });
    });
  });
}
