import 'package:bulk_tempo/core/constants/locale_constants.dart';
import 'package:bulk_tempo/core/utils/week_date_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting(LocaleConstants.english, null);
    await initializeDateFormatting(LocaleConstants.polish, null);
  });

  group('WeekDateUtils.normalizeDateUtc', () {
    test('strips time components and returns UTC midnight', () {
      final date = DateTime(2026, 10, 5, 14, 30, 45, 123);
      final normalized = WeekDateUtils.normalizeDateUtc(date);

      expect(normalized.isUtc, isTrue);
      expect(normalized.year, equals(2026));
      expect(normalized.month, equals(10));
      expect(normalized.day, equals(5));
      expect(normalized.hour, equals(0));
      expect(normalized.minute, equals(0));
      expect(normalized.second, equals(0));
      expect(normalized.millisecond, equals(0));
    });
  });

  group('WeekDateUtils.toIsoDateString', () {
    test('formats dates as YYYY-MM-DD with zero-padding', () {
      expect(
        WeekDateUtils.toIsoDateString(DateTime.utc(2026, 10, 5)),
        equals('2026-10-05'),
      );
      expect(
        WeekDateUtils.toIsoDateString(DateTime.utc(2026, 1, 9)),
        equals('2026-01-09'),
      );
      expect(
        WeekDateUtils.toIsoDateString(DateTime.utc(2026, 12, 31)),
        equals('2026-12-31'),
      );
    });
  });

  group('WeekDateUtils.tryParseIsoDate', () {
    test('strictly parses valid YYYY-MM-DD into UTC DateTime', () {
      final parsed = WeekDateUtils.tryParseIsoDate('2026-10-05');
      expect(parsed, equals(DateTime.utc(2026, 10, 5)));
      expect(parsed?.isUtc, isTrue);
    });

    test('accepts valid leap year Feb 29', () {
      final leap = WeekDateUtils.tryParseIsoDate('2024-02-29');
      expect(leap, equals(DateTime.utc(2024, 2, 29)));
    });

    test('rejects non-leap year Feb 29', () {
      expect(WeekDateUtils.tryParseIsoDate('2025-02-29'), isNull);
    });

    test('rejects non-existent calendar dates', () {
      expect(WeekDateUtils.tryParseIsoDate('2026-02-30'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-04-31'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-00-10'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-13-01'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-01-00'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-01-32'), isNull);
    });

    test('rejects non-conforming or malformed date strings', () {
      expect(WeekDateUtils.tryParseIsoDate(''), isNull);
      expect(WeekDateUtils.tryParseIsoDate('   '), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026/10/05'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-1-5'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('2026-10-05T00:00:00Z'), isNull);
      expect(WeekDateUtils.tryParseIsoDate('not-a-date'), isNull);
    });
  });

  group('WeekDateUtils.startOfIsoWeekUtc & endOfIsoWeekUtc', () {
    test('resolves Monday and Sunday for every day within a week', () {
      // 2026-10-05 is Monday, 2026-10-11 is Sunday
      final expectedMonday = DateTime.utc(2026, 10, 5);
      final expectedSunday = DateTime.utc(2026, 10, 11);

      for (var day = 5; day <= 11; day++) {
        final date = DateTime.utc(2026, 10, day);
        expect(
          WeekDateUtils.startOfIsoWeekUtc(date),
          equals(expectedMonday),
          reason: 'Failed for day $day',
        );
        expect(
          WeekDateUtils.endOfIsoWeekUtc(date),
          equals(expectedSunday),
          reason: 'Failed for day $day',
        );
      }
    });

    test('handles month boundaries properly', () {
      // 2026-09-28 (Mon) to 2026-10-04 (Sun)
      final expectedMonday = DateTime.utc(2026, 9, 28);
      final expectedSunday = DateTime.utc(2026, 10, 4);

      final oct1 = DateTime.utc(2026, 10, 1); // Thursday
      final sep30 = DateTime.utc(2026, 9, 30); // Wednesday

      expect(WeekDateUtils.startOfIsoWeekUtc(oct1), equals(expectedMonday));
      expect(WeekDateUtils.endOfIsoWeekUtc(oct1), equals(expectedSunday));
      expect(WeekDateUtils.startOfIsoWeekUtc(sep30), equals(expectedMonday));
      expect(WeekDateUtils.endOfIsoWeekUtc(sep30), equals(expectedSunday));
    });

    test('handles year boundaries properly', () {
      // 2026-12-28 (Mon) to 2027-01-03 (Sun)
      final expectedMonday = DateTime.utc(2026, 12, 28);
      final expectedSunday = DateTime.utc(2027, 1, 3);

      final dec31 = DateTime.utc(2026, 12, 31); // Thursday
      final jan1 = DateTime.utc(2027, 1, 1); // Friday
      final jan3 = DateTime.utc(2027, 1, 3); // Sunday

      expect(WeekDateUtils.startOfIsoWeekUtc(dec31), equals(expectedMonday));
      expect(WeekDateUtils.endOfIsoWeekUtc(dec31), equals(expectedSunday));
      expect(WeekDateUtils.startOfIsoWeekUtc(jan1), equals(expectedMonday));
      expect(WeekDateUtils.endOfIsoWeekUtc(jan1), equals(expectedSunday));
      expect(WeekDateUtils.startOfIsoWeekUtc(jan3), equals(expectedMonday));
      expect(WeekDateUtils.endOfIsoWeekUtc(jan3), equals(expectedSunday));
    });

    group('near-midnight and ISO week 53 boundaries (risk #3)', () {
      // Per-test record
      // - Behaviour asserted: which ISO week a near-midnight entry belongs to;
      //   the Monday comes from the calendar fields the caller passes in.
      // - Regression caught: someone switching to toUtc() grouping, dropping
      //   toLocal(), or computing the week from the instant.
      // - Research source: research §2 (predicted outcomes table,
      //   testability options), open question 5.
      // - Edge/boundary: Sun 23:30 / Mon 00:30, ISO week 53 → year boundary.
      // - Anti-pattern avoided: tests passing only in the CI TZ; noon
      //   timestamps that never hit a boundary.
      test('Sun 2027-01-03 stays in ISO week 53 starting 2026-12-28', () {
        expect(
          WeekDateUtils.startOfIsoWeekUtc(DateTime.utc(2027, 1, 3)),
          equals(DateTime.utc(2026, 12, 28)),
        );
      });

      test('Mon 2027-01-04 exits week 53 into week starting 2027-01-04', () {
        expect(
          WeekDateUtils.startOfIsoWeekUtc(DateTime.utc(2027, 1, 4)),
          equals(DateTime.utc(2027, 1, 4)),
        );
      });

      test('UTC Sun 23:30 ignores time of day → 2026-10-05', () {
        expect(
          WeekDateUtils.startOfIsoWeekUtc(DateTime.utc(2026, 10, 11, 23, 30)),
          equals(DateTime.utc(2026, 10, 5)),
        );
      });

      test(
        'local DateTime Sun 23:30 uses its calendar fields as-is in any machine TZ → 2026-10-05',
        () {
          // A local DateTime built from fields keeps those fields regardless
          // of the process timezone; the util must not convert it to UTC
          // (which would move it to Monday under any UTC− offset).
          final localSunday = DateTime(2026, 10, 11, 23, 30);
          expect(localSunday.isUtc, isFalse);
          expect(
            WeekDateUtils.startOfIsoWeekUtc(localSunday),
            equals(DateTime.utc(2026, 10, 5)),
          );
        },
      );
    });
  });

  group('WeekDateUtils formatting', () {
    test('formatWeekRange formats same-year weeks with en-dash', () {
      final monSameMonth = DateTime.utc(2026, 10, 5);
      final sunSameMonth = DateTime.utc(2026, 10, 11);
      expect(
        WeekDateUtils.formatWeekRange(monSameMonth, sunSameMonth),
        equals('Oct 5 – Oct 11, 2026'),
      );

      final monCrossMonth = DateTime.utc(2026, 9, 28);
      final sunCrossMonth = DateTime.utc(2026, 10, 4);
      expect(
        WeekDateUtils.formatWeekRange(monCrossMonth, sunCrossMonth),
        equals('Sep 28 – Oct 4, 2026'),
      );
    });

    test('formatWeekRange formats cross-year weeks with both years', () {
      final monCrossYear = DateTime.utc(2026, 12, 28);
      final sunCrossYear = DateTime.utc(2027, 1, 3);
      expect(
        WeekDateUtils.formatWeekRange(monCrossYear, sunCrossYear),
        equals('Dec 28, 2026 – Jan 3, 2027'),
      );
    });

    test('formatWeekRange supports explicit en and pl locales', () {
      final monSameMonth = DateTime.utc(2026, 10, 5);
      final sunSameMonth = DateTime.utc(2026, 10, 11);
      final monCrossMonth = DateTime.utc(2026, 9, 28);
      final sunCrossMonth = DateTime.utc(2026, 10, 4);
      final monCrossYear = DateTime.utc(2026, 12, 28);
      final sunCrossYear = DateTime.utc(2027, 1, 3);

      expect(
        WeekDateUtils.formatWeekRange(monSameMonth, sunSameMonth, 'en'),
        equals('Oct 5 – Oct 11, 2026'),
      );
      expect(
        WeekDateUtils.formatWeekRange(monSameMonth, sunSameMonth, 'pl'),
        equals('5 paź – 11 paź 2026'),
      );
      expect(
        WeekDateUtils.formatWeekRange(monCrossMonth, sunCrossMonth, 'pl'),
        equals('28 wrz – 4 paź 2026'),
      );
      expect(
        WeekDateUtils.formatWeekRange(monCrossYear, sunCrossYear, 'pl'),
        equals('28 gru 2026 – 3 sty 2027'),
      );
    });

    test('formatShortWeekLabel formats month and day', () {
      expect(
        WeekDateUtils.formatShortWeekLabel(DateTime.utc(2026, 10, 5)),
        equals('Oct 5'),
      );
      expect(
        WeekDateUtils.formatShortWeekLabel(DateTime.utc(2026, 9, 28)),
        equals('Sep 28'),
      );
    });

    test('formatShortWeekLabel supports explicit en and pl locales', () {
      expect(
        WeekDateUtils.formatShortWeekLabel(DateTime.utc(2026, 10, 5), 'en'),
        equals('Oct 5'),
      );
      expect(
        WeekDateUtils.formatShortWeekLabel(DateTime.utc(2026, 10, 5), 'pl'),
        equals('5 paź'),
      );
      expect(
        WeekDateUtils.formatShortWeekLabel(DateTime.utc(2026, 9, 28), 'pl'),
        equals('28 wrz'),
      );
    });

    test(
      'formatDayWithWeekday formats abbreviated weekday, month, day, year',
      () {
        expect(
          WeekDateUtils.formatDayWithWeekday(DateTime.utc(2026, 10, 5)),
          equals('Mon, Oct 5, 2026'),
        );
        expect(
          WeekDateUtils.formatDayWithWeekday(DateTime.utc(2026, 10, 11)),
          equals('Sun, Oct 11, 2026'),
        );
        expect(
          WeekDateUtils.formatDayWithWeekday(DateTime.utc(2027, 1, 1)),
          equals('Fri, Jan 1, 2027'),
        );
      },
    );

    test('formatDayWithWeekday supports explicit en and pl locales', () {
      expect(
        WeekDateUtils.formatDayWithWeekday(DateTime.utc(2026, 10, 5), 'en'),
        equals('Mon, Oct 5, 2026'),
      );
      expect(
        WeekDateUtils.formatDayWithWeekday(DateTime.utc(2026, 10, 5), 'pl'),
        equals('pon., 5 paź 2026'),
      );
      expect(
        WeekDateUtils.formatDayWithWeekday(DateTime.utc(2026, 10, 11), 'pl'),
        equals('niedz., 11 paź 2026'),
      );
      expect(
        WeekDateUtils.formatDayWithWeekday(DateTime.utc(2027, 1, 1), 'pl'),
        equals('pt., 1 sty 2027'),
      );
    });

    test('roundToTwoDecimals correctly rounds doubles', () {
      expect(WeekDateUtils.roundToTwoDecimals(82.456), equals(82.46));
      expect(WeekDateUtils.roundToTwoDecimals(82.454), equals(82.45));
      expect(WeekDateUtils.roundToTwoDecimals(82.455), equals(82.46));
      expect(WeekDateUtils.roundToTwoDecimals(82.0), equals(82.0));
      expect(WeekDateUtils.roundToTwoDecimals(82.4), equals(82.4));
      expect(WeekDateUtils.roundToTwoDecimals(20.0), equals(20.0));
    });
  });
}
