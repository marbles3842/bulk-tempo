import 'package:bulk_tempo/features/weight/domain/models/weekly_weight_summary_entity.dart';
import 'package:bulk_tempo/features/weight/domain/models/weight_entry_entity.dart';
import 'package:flutter_test/flutter_test.dart';

final DateTime _fixedUpdatedAt = DateTime.utc(2026, 10, 14, 12);

WeightEntryEntity _entry(
  String dateIso,
  DateTime date,
  double weightKg, {
  DateTime? updatedAt,
}) {
  return WeightEntryEntity(
    dateIso: dateIso,
    date: date,
    weightKg: weightKg,
    updatedAt: updatedAt ?? _fixedUpdatedAt,
  );
}

void main() {
  group('WeeklyWeightSummaryEntity.groupEntriesByIsoWeek — weekly mean', () {
    // Per-test record
    // - Behaviour asserted: the weekly mean that feeds every pace value is an
    //   unweighted mean of one entry per day, rounded half-up to 2 dp, keyed
    //   by the ISO Monday of the entry's calendar date.
    // - Regression caught: a change to averaging, weighting, rounding,
    //   same-day dedupe, week bucketing or output ordering.
    // - Research source: research §1 "Weekly mean"; §4 audit rows
    //   "Single weigh-in", "3/7-day", "Boundaries".
    // - Edge/boundary: half-up rounding of x.xx5, same-day tie on updatedAt,
    //   Sunday vs next Monday.
    // - Anti-pattern avoided: oracle copied from the calculator (expected
    //   means and week keys are literals, never produced by WeekDateUtils).

    test('empty input yields no weeks', () {
      expect(
        WeeklyWeightSummaryEntity.groupEntriesByIsoWeek(const []),
        isEmpty,
      );
    });

    test('single entry → its week, mean equals the entry', () {
      // 80.20 / 1 = 80.20; Tue 2026-10-13 → ISO week Mon 2026-10-12
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20),
      ]);

      expect(summaries, hasLength(1));
      final week = summaries.single;
      expect(week.weekStartIso, equals('2026-10-12'));
      expect(week.weekStartMonday, equals(DateTime.utc(2026, 10, 12)));
      expect(week.weekEndSunday, equals(DateTime.utc(2026, 10, 18)));
      expect(week.averageWeightKg, equals(80.20));
      expect(week.loggedDaysCount, equals(1));
    });

    test('unweighted mean of 3 days', () {
      // (80.10 + 80.30 + 80.20) / 3 = 240.60 / 3 = 80.20
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-10-12', DateTime.utc(2026, 10, 12), 80.10),
        _entry('2026-10-13', DateTime.utc(2026, 10, 13), 80.30),
        _entry('2026-10-14', DateTime.utc(2026, 10, 14), 80.20),
      ]);

      expect(summaries, hasLength(1));
      expect(summaries.single.weekStartIso, equals('2026-10-12'));
      expect(summaries.single.averageWeightKg, equals(80.20));
      expect(summaries.single.loggedDaysCount, equals(3));
    });

    test('2-entry mean rounds half-up to 2 dp (80.145 → 80.15)', () {
      // (80.14 + 80.15) / 2 = 160.29 / 2 = 80.145 → 80.15 half-up
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-10-12', DateTime.utc(2026, 10, 12), 80.14),
        _entry('2026-10-13', DateTime.utc(2026, 10, 13), 80.15),
      ]);

      expect(summaries.single.averageWeightKg, equals(80.15));
      expect(summaries.single.loggedDaysCount, equals(2));
    });

    test('same-day duplicates keep the entry with the later updatedAt', () {
      // 2026-10-13 logged twice: 81.00 (updated 09:00) and 80.40 (updated
      // 08:00). Later updatedAt wins regardless of input order → 81.00.
      // Week mean: (80.00 + 81.00) / 2 = 161.00 / 2 = 80.50
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-10-12', DateTime.utc(2026, 10, 12), 80.00),
        _entry(
          '2026-10-13',
          DateTime.utc(2026, 10, 13),
          81.00,
          updatedAt: DateTime.utc(2026, 10, 13, 9),
        ),
        _entry(
          '2026-10-13',
          DateTime.utc(2026, 10, 13),
          80.40,
          updatedAt: DateTime.utc(2026, 10, 13, 8),
        ),
      ]);

      final week = summaries.single;
      expect(week.loggedDaysCount, equals(2));
      expect(
        week.entries.where((e) => e.dateIso == '2026-10-13').single.weightKg,
        equals(81.00),
      );
      expect(week.averageWeightKg, equals(80.50));
    });

    test(
      'same-day duplicates with equal updatedAt keep the later input entry',
      () {
        // Both 2026-10-13 entries share updatedAt; the later one in the input
        // (80.60) wins. Week mean: (80.00 + 80.60) / 2 = 160.60 / 2 = 80.30
        final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
          _entry('2026-10-12', DateTime.utc(2026, 10, 12), 80.00),
          _entry('2026-10-13', DateTime.utc(2026, 10, 13), 81.00),
          _entry('2026-10-13', DateTime.utc(2026, 10, 13), 80.60),
        ]);

        final week = summaries.single;
        expect(week.loggedDaysCount, equals(2));
        expect(
          week.entries.where((e) => e.dateIso == '2026-10-13').single.weightKg,
          equals(80.60),
        );
        expect(week.averageWeightKg, equals(80.30));
      },
    );

    test('Sunday and the next Monday land in different ISO weeks', () {
      // Sun 2026-10-11 → week 2026-10-05; Mon 2026-10-12 → week 2026-10-12.
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-10-11', DateTime.utc(2026, 10, 11), 80.00),
        _entry('2026-10-12', DateTime.utc(2026, 10, 12), 80.40),
      ]);

      expect(
        summaries.map((s) => s.weekStartIso).toList(),
        equals(['2026-10-12', '2026-10-05']),
      );
      expect(summaries[0].averageWeightKg, equals(80.40));
      expect(summaries[0].loggedDaysCount, equals(1));
      expect(summaries[1].averageWeightKg, equals(80.00));
      expect(summaries[1].loggedDaysCount, equals(1));
    });

    test('output is sorted newest week first regardless of input order', () {
      final summaries = WeeklyWeightSummaryEntity.groupEntriesByIsoWeek([
        _entry('2026-09-29', DateTime.utc(2026, 9, 29), 79.80),
        _entry('2026-10-13', DateTime.utc(2026, 10, 13), 80.20),
        _entry('2026-10-06', DateTime.utc(2026, 10, 6), 80.00),
      ]);

      expect(
        summaries.map((s) => s.weekStartIso).toList(),
        equals(['2026-10-12', '2026-10-05', '2026-09-28']),
      );
      expect(
        summaries.map((s) => s.averageWeightKg).toList(),
        equals([80.20, 80.00, 79.80]),
      );
    });
  });
}
