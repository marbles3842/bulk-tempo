import 'package:bulk_tempo/features/workout/data/models/workout_dto.dart';
import 'package:bulk_tempo/features/workout/domain/models/weekly_workout_summary_entity.dart';
import 'package:flutter_test/flutter_test.dart';

// Fixed-offset converters: the result is a UTC DateTime whose calendar fields
// are the wall-clock fields at that offset, so the test never depends on the
// machine timezone.
DateTime _plus2(DateTime instant) =>
    instant.toUtc().add(const Duration(hours: 2));
DateTime _minus5(DateTime instant) =>
    instant.toUtc().subtract(const Duration(hours: 5));

WorkoutDto _dto(String startTime) => WorkoutDto.fromJson(<String, dynamic>{
  'id': 'w-$startTime',
  'title': 'Session',
  'start_time': startTime,
  'end_time': startTime,
  'exercises': const <Object?>[],
});

void main() {
  group('WorkoutDto.toEntity local-date seam (risk #3)', () {
    // Per-test record
    // - Behaviour asserted: which ISO week a near-midnight entry belongs to
    //   under both offsets on the workout path (DTO → localDateIso →
    //   groupWorkoutsByIsoWeek).
    // - Regression caught: someone switching to toUtc() grouping, dropping
    //   toLocal(), or computing the week from the instant.
    // - Research source: research §2 (predicted outcomes table, testability
    //   options), open question 5.
    // - Edge/boundary: Sun 23:30 / Mon 00:30, ±offsets, ISO week 53 → year
    //   boundary.
    // - Anti-pattern avoided: tests passing only in the CI TZ; noon
    //   timestamps that never hit a boundary.
    final rows =
        <
          ({
            String label,
            String startTime,
            DateTime Function(DateTime) toLocal,
            DateTime expectedInstant,
            String localDateIso,
            DateTime localDate,
            String weekStartIso,
          })
        >[
          (
            label: 'Sun 2026-10-11 23:30 at +2',
            startTime: '2026-10-11T21:30:00Z',
            toLocal: _plus2,
            expectedInstant: DateTime.utc(2026, 10, 11, 21, 30),
            localDateIso: '2026-10-11',
            localDate: DateTime.utc(2026, 10, 11),
            weekStartIso: '2026-10-05',
          ),
          (
            label: 'Mon 2026-10-12 00:30 at +2',
            startTime: '2026-10-11T22:30:00Z',
            toLocal: _plus2,
            expectedInstant: DateTime.utc(2026, 10, 11, 22, 30),
            localDateIso: '2026-10-12',
            localDate: DateTime.utc(2026, 10, 12),
            weekStartIso: '2026-10-12',
          ),
          (
            label: 'Sun 2026-10-11 23:30 at -5',
            startTime: '2026-10-12T04:30:00Z',
            toLocal: _minus5,
            expectedInstant: DateTime.utc(2026, 10, 12, 4, 30),
            localDateIso: '2026-10-11',
            localDate: DateTime.utc(2026, 10, 11),
            weekStartIso: '2026-10-05',
          ),
          (
            label: 'Mon 2026-10-12 00:30 at -5',
            startTime: '2026-10-12T05:30:00Z',
            toLocal: _minus5,
            expectedInstant: DateTime.utc(2026, 10, 12, 5, 30),
            localDateIso: '2026-10-12',
            localDate: DateTime.utc(2026, 10, 12),
            weekStartIso: '2026-10-12',
          ),
          (
            label: 'Sun 2027-01-03 23:30 (ISO week 53) at -5',
            startTime: '2027-01-04T04:30:00Z',
            toLocal: _minus5,
            expectedInstant: DateTime.utc(2027, 1, 4, 4, 30),
            localDateIso: '2027-01-03',
            localDate: DateTime.utc(2027, 1, 3),
            weekStartIso: '2026-12-28',
          ),
          (
            label: 'Mon 2027-01-04 00:30 at +2',
            startTime: '2027-01-03T22:30:00Z',
            toLocal: _plus2,
            expectedInstant: DateTime.utc(2027, 1, 3, 22, 30),
            localDateIso: '2027-01-04',
            localDate: DateTime.utc(2027, 1, 4),
            weekStartIso: '2027-01-04',
          ),
          (
            label: 'explicit-offset string 2026-10-12T00:30:00+02:00 at +2',
            startTime: '2026-10-12T00:30:00+02:00',
            toLocal: _plus2,
            // 00:30 at +02:00 = 2026-10-11 22:30Z
            expectedInstant: DateTime.utc(2026, 10, 11, 22, 30),
            localDateIso: '2026-10-12',
            localDate: DateTime.utc(2026, 10, 12),
            weekStartIso: '2026-10-12',
          ),
        ];

    for (final row in rows) {
      test('${row.label} → ${row.localDateIso}, week ${row.weekStartIso}', () {
        final entity = _dto(row.startTime).toEntity(toLocalTime: row.toLocal);

        expect(entity.localDateIso, equals(row.localDateIso));
        expect(entity.localDate, equals(row.localDate));
        // The seam must not leak into the instants.
        expect(entity.startTime, equals(row.expectedInstant));
        expect(entity.endTime, equals(row.expectedInstant));

        final weeks = WeeklyWorkoutSummaryEntity.groupWorkoutsByIsoWeek([
          entity,
        ]);
        expect(weeks, hasLength(1));
        expect(weeks.single.weekStartIso, equals(row.weekStartIso));
        expect(weeks.single.workoutCount, equals(1));
      });
    }
  });
}
