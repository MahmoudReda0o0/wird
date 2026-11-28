import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/core/time/hijri_date.dart';
import 'package:my_guide/features/calendar/data/fasting_reminders.dart';
import 'package:my_guide/features/calendar/data/hijri_calendar.dart';
import 'package:my_guide/features/settings/cubit/settings_cubit.dart';

/// The first day from [from] (within a year) that matches [test].
CalendarDay firstDay(DateTime from, bool Function(CalendarDay) test) {
  for (var i = 0; i < 400; i++) {
    final d = HijriCalendarData.dayOf(
      DateTime(from.year, from.month, from.day + i),
    );
    if (test(d)) return d;
  }
  throw StateError('no matching day');
}

void main() {
  group('HijriDate', () {
    test('1 Ramadan 1448 is 8 February 2027 (Umm al-Qura)', () {
      final h = HijriDate.of(DateTime(2027, 2, 8));
      expect((h.day, h.month, h.year), (1, 9, 1448));
      expect(h.label, '1 رمضان 1448 هـ');
    });

    test('the offset moves the date by whole days', () {
      final date = DateTime(2027, 2, 8);
      final moved = HijriDate.of(date, offset: 1);
      final next = HijriDate.of(DateTime(2027, 2, 9));
      expect((moved.day, moved.month), (next.day, next.month));
      final back = HijriDate.of(date, offset: -1);
      expect(back.month, 8); // Still Sha'ban.
    });

    test('the time of day does not change the date', () {
      final morning = HijriDate.of(DateTime(2027, 2, 8, 0, 5));
      final night = HijriDate.of(DateTime(2027, 2, 8, 23, 55));
      expect((morning.day, morning.month), (night.day, night.month));
    });

    test('Egyptian month names', () {
      expect(HijriDate.months[3], 'ربيع الآخر');
      expect(HijriDate.months[5], 'جمادى الآخرة');
      expect(HijriDate.months.length, 12);
    });

    test('outside the table there is no date and no label', () {
      final h = HijriDate.of(DateTime(1800, 1, 1));
      expect(h.isValid, isFalse);
      expect(h.label, '');
    });
  });

  group('HijriCalendarData', () {
    test('1 Ramadan is an occasion and has no Monday fast', () {
      final day = HijriCalendarData.dayOf(DateTime(2027, 2, 8)); // Monday.
      expect(day.date.weekday, DateTime.monday);
      expect(day.named?.name, 'أول رمضان');
      expect(day.isSunnahWeekday, isFalse);
      expect(day.isWhiteDay, isFalse);
    });

    test('Eid al-Fitr: no voluntary fast at all', () {
      final eid = firstDay(
        DateTime(2027, 2, 8),
        (d) => d.hijri.month == 10 && d.hijri.day == 1,
      );
      expect(eid.named?.name, 'عيد الفطر');
      expect(eid.isSunnahWeekday, isFalse);
      expect(eid.isFast, isFalse);
    });

    test('Eid al-Adha and the days of Tashreeq: no fasting', () {
      for (var day = 10; day <= 13; day++) {
        final d = firstDay(
          DateTime(2026, 11, 28),
          (c) => c.hijri.month == 12 && c.hijri.day == day,
        );
        expect(d.isWhiteDay, isFalse, reason: '$day Dhul-Hijjah');
        expect(d.isSunnahWeekday, isFalse, reason: '$day Dhul-Hijjah');
      }
    });

    test('Arafa and Ashura are fasts', () {
      final arafa = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.hijri.month == 12 && d.hijri.day == 9,
      );
      expect(arafa.named?.name, 'يوم عرفة');
      expect(arafa.isFast, isTrue);
      final ashura = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.hijri.month == 1 && d.hijri.day == 10,
      );
      expect(ashura.named?.name, 'عاشوراء');
      expect(ashura.isFast, isTrue);
    });

    test('13, 14 and 15 are the white days outside Ramadan', () {
      for (final n in [13, 14, 15]) {
        final d = firstDay(
          DateTime(2026, 11, 28),
          (c) => c.hijri.day == n && c.hijri.month != 9,
        );
        expect(d.isWhiteDay, isTrue, reason: '$n');
      }
      final ramadan13 = firstDay(
        DateTime(2027, 2, 8),
        (c) => c.hijri.month == 9 && c.hijri.day == 13,
      );
      expect(ramadan13.isWhiteDay, isFalse);
    });

    test('Mondays and Thursdays are marked, other days are not', () {
      final shaban = DateTime(2027, 1, 4); // A Monday in Rajab/Sha'ban.
      for (var i = 0; i < 7; i++) {
        final d = HijriCalendarData.dayOf(
          DateTime(shaban.year, shaban.month, shaban.day + i),
        );
        final expected =
            d.date.weekday == DateTime.monday ||
            d.date.weekday == DateTime.thursday;
        expect(d.isSunnahWeekday, expected, reason: '${d.date}');
      }
    });

    test('a month runs from day 1 to its last day, one day each', () {
      final days = HijriCalendarData.monthOf(DateTime(2027, 2, 20));
      expect(days.first.hijri.day, 1);
      expect(days.first.hijri.month, 9);
      expect(days.length, inInclusiveRange(29, 30));
      for (var i = 0; i < days.length; i++) {
        expect(days[i].hijri.day, i + 1);
        expect(days[i].hijri.month, 9);
      }
      final next = HijriCalendarData.dayOf(
        HijriCalendarData.nextMonth(days),
      );
      expect((next.hijri.day, next.hijri.month), (1, 10));
      final prev = HijriCalendarData.dayOf(
        HijriCalendarData.previousMonth(days),
      );
      expect(prev.hijri.month, 8);
    });

    test('the month is right across the October clock change', () {
      // Egypt's DST ends on the last Friday of October.
      final days = HijriCalendarData.monthOf(DateTime(2026, 10, 30));
      for (var i = 1; i < days.length; i++) {
        expect(
          days[i].date.difference(days[i - 1].date).inHours,
          inInclusiveRange(23, 25),
        );
        expect(days[i].date.day == days[i - 1].date.day, isFalse);
      }
    });

    test('upcoming: one named occasion, never white days or weekdays', () {
      final list = HijriCalendarData.upcoming(DateTime(2026, 11, 28));
      expect(list, hasLength(1));
      final next = list.single;
      expect(next.occasion, isNot(same(HijriCalendarData.whiteDays)));
      expect(next.occasion, isNot(same(HijriCalendarData.weekday)));
      expect(HijriCalendarData.fixed.values, contains(next.occasion));
      expect(next.daysLeft, greaterThan(0));
    });

    test('upcoming includes today when today is an occasion', () {
      final list = HijriCalendarData.upcoming(DateTime(2027, 2, 8));
      expect(list.single.occasion.name, 'أول رمضان');
      expect(list.single.daysLeft, 0);
    });

    test('upcoming in order when asking for more', () {
      final list = HijriCalendarData.upcoming(
        DateTime(2026, 11, 28),
        count: 5,
      );
      expect(list, hasLength(5));
      for (var i = 1; i < list.length; i++) {
        expect(list[i].daysLeft, greaterThan(list[i - 1].daysLeft));
      }
    });

    test('days-left labels', () {
      expect(HijriCalendarData.daysLeftLabel(0), 'النهارده');
      expect(HijriCalendarData.daysLeftLabel(1), 'بكرة');
      expect(HijriCalendarData.daysLeftLabel(2), 'بعد يومين');
      expect(HijriCalendarData.daysLeftLabel(5), 'بعد 5 أيام');
      expect(HijriCalendarData.daysLeftLabel(12), 'بعد 12 يوم');
    });
  });

  group('FastingReminders.textFor', () {
    const both = AppPreferences(fastReminders: true, occasionReminders: true);
    const fastOnly = AppPreferences(fastReminders: true);
    const occasionsOnly = AppPreferences(occasionReminders: true);
    const none = AppPreferences();

    test('nothing when both switches are off', () {
      final arafa = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.hijri.month == 12 && d.hijri.day == 9,
      );
      final white = firstDay(DateTime(2026, 11, 28), (d) => d.isWhiteDay);
      expect(FastingReminders.textFor(arafa, none), isNull);
      expect(FastingReminders.textFor(white, none), isNull);
    });

    test('an occasion with a fast says so', () {
      final arafa = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.hijri.month == 12 && d.hijri.day == 9,
      );
      final (title, body) = FastingReminders.textFor(arafa, occasionsOnly)!;
      expect(title, 'بكرة يوم عرفة');
      expect(body, contains('صيامه مستحب'));
      expect(body, startsWith('بكرة ${arafa.hijri.label}.'));
    });

    test('occasions switch off: the occasion day is not announced', () {
      final ramadan = HijriCalendarData.dayOf(DateTime(2027, 2, 8));
      expect(FastingReminders.textFor(ramadan, fastOnly), isNull);
    });

    test('white days and Monday/Thursday need the fasting switch', () {
      final white = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.isWhiteDay && d.named == null,
      );
      expect(FastingReminders.textFor(white, occasionsOnly), isNull);
      expect(
        FastingReminders.textFor(white, fastOnly)!.$1,
        'بكرة صيام الأيام البيض',
      );

      final thursday = firstDay(
        DateTime(2026, 11, 28),
        (d) =>
            d.date.weekday == DateTime.thursday &&
            d.isSunnahWeekday &&
            !d.isWhiteDay &&
            d.named == null,
      );
      expect(FastingReminders.textFor(thursday, fastOnly)!.$1, 'بكرة صيام الخميس');
    });

    test('one reminder a day: the occasion wins over the weekly fast', () {
      final both1 = firstDay(
        DateTime(2026, 11, 28),
        (d) => d.named != null && (d.isSunnahWeekday || d.isWhiteDay),
      );
      final (title, _) = FastingReminders.textFor(both1, both)!;
      expect(title, 'بكرة ${both1.named!.name}');
    });
  });
}
