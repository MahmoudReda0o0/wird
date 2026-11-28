import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:my_guide/core/notifications/notification_ids.dart';
import 'package:my_guide/core/notifications/notification_scheduler.dart';
import 'package:my_guide/core/time/app_clock.dart';
import 'package:my_guide/features/adhan/cubit/adhan_cubit.dart';
import 'package:my_guide/features/calendar/data/hijri_calendar.dart';
import 'package:my_guide/features/prayer_times/cubit/city_cubit.dart';
import 'package:my_guide/features/prayer_times/data/prayer_city.dart';
import 'package:my_guide/features/prayer_times/data/prayer_timing_data.dart';
import 'package:my_guide/features/seasons/data/season_store.dart';
import 'package:my_guide/features/settings/cubit/settings_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Reminders the night before (half an hour after Isha), for the next
/// [days] days, with two switches:
/// * [AppPreferences.fastReminders]: «بكرة صيام الأيام البيض / الإتنين /
///   الخميس».
/// * [AppPreferences.occasionReminders]: «بكرة يوم عرفة» and every other
///   occasion in [HijriCalendarData.fixed].
/// One notification per day at most (an occasion wins over a plain fast),
/// and nothing at all while «إشعارات التطبيق» is off.
class FastingReminders {
  FastingReminders._();

  static const days = 60;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'fasting_v1',
      'تذكير الصيام والمناسبات',
      channelDescription: 'الليلة اللي قبل الصيام المستحب والمناسبات',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Reschedules from what's saved (the background task and app start).
  static Future<void> rescheduleFrom(SharedPreferences prefs) => reschedule(
    city: CityCubit.readSaved(prefs),
    prefs: SettingsCubit.readSaved(prefs),
    allowed: AdhanCubit.readSaved(prefs).appNotifications,
    offset: SeasonStore.hijriOffset(prefs),
  );

  static Future<void> reschedule({
    required PrayerCity city,
    required AppPreferences prefs,
    required bool allowed,
    required int offset,
  }) async {
    await NotificationScheduler.cancelRanges(const [NotificationIds.fasting]);
    if (!allowed || (!prefs.fastReminders && !prefs.occasionReminders)) {
      return;
    }

    final now = AppClock.now();
    final exact = await NotificationScheduler.canScheduleExact();
    for (var i = 1; i <= days; i++) {
      final day = HijriCalendarData.dayOf(
        DateTime(now.year, now.month, now.day + i),
        offset: offset,
      );
      final text = textFor(day, prefs);
      if (text == null) continue;
      final eve = PrayerTimingData.forDay(
        city,
        DateTime(now.year, now.month, now.day + i - 1),
      );
      final isha = eve.firstWhere((p) => p.key == 'isha');
      final at = isha.time.add(const Duration(minutes: 30));
      if (!at.isAfter(now)) continue;
      await NotificationScheduler.schedule(
        id: NotificationIds.fasting.id(i),
        title: text.$1,
        body: text.$2,
        at: at,
        details: _details,
        exact: exact,
      );
    }
  }

  /// (title, body) for the night before [day], or null when the user
  /// wants nothing for it.
  @visibleForTesting
  static (String, String)? textFor(CalendarDay day, AppPreferences prefs) {
    final date = 'بكرة ${day.hijri.label}.';
    final named = day.named;
    if (prefs.occasionReminders && named != null) {
      final note = named.fast
          ? ' صيامه مستحب، متنساش السحور.'
          : (named.note == null ? '' : ' ${named.note}');
      return ('بكرة ${named.name}', '$date$note');
    }
    if (prefs.fastReminders && day.isWhiteDay) {
      return ('بكرة صيام الأيام البيض', '$date نوِّ الصيام ومتنساش السحور.');
    }
    if (prefs.fastReminders && day.isSunnahWeekday) {
      final name = day.date.weekday == DateTime.monday ? 'الإتنين' : 'الخميس';
      return ('بكرة صيام $name', '$date نوِّ الصيام ومتنساش السحور.');
    }
    return null;
  }
}
