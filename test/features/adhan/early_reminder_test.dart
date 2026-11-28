import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/features/adhan/cubit/adhan_cubit.dart';
import 'package:my_guide/features/adhan/data/adhan_plan.dart';
import 'package:my_guide/features/adhan/data/adhan_settings.dart';
import 'package:my_guide/features/prayer_times/data/prayer_city.dart';
import 'package:my_guide/features/prayer_times/data/prayer_timing_data.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/test_app.dart';

void main() {
  final cairo = PrayerTimingData.cairo;
  final mansoura = PrayerCity.byId('mansoura');

  group('AdhanPlan.planEarly', () {
    test('nothing while the reminder is off', () {
      final now = tz.TZDateTime(cairo, 2026, 11, 18, 0, 30);
      expect(
        AdhanPlan.planEarly(mansoura, now, AdhanSettings.initial),
        isEmpty,
      );
    });

    test('five a day even with the adhan off, never Shurooq', () {
      final now = tz.TZDateTime(cairo, 2026, 11, 18, 0, 30);
      const settings = AdhanSettings(
        enabled: false,
        prayers: [],
        early: true,
      );
      final alerts = AdhanPlan.planEarly(mansoura, now, settings, days: 2);
      expect(alerts.length, 10);
      expect(alerts.any((a) => a.prayer.key == 'sunrise'), isFalse);
      expect(alerts.map((a) => a.id).toSet().length, alerts.length);
    });

    test('skips a prayer whose reminder time already passed', () {
      final today = PrayerTimingData.forDay(
        mansoura,
        tz.TZDateTime(cairo, 2026, 11, 18, 9),
      );
      final asr = today.firstWhere((p) => p.key == 'asr').time;
      // 5 minutes before Asr: a 10-minute reminder is already late.
      final now = asr.subtract(const Duration(minutes: 5));
      const settings = AdhanSettings(
        enabled: true,
        prayers: AdhanSettings.allPrayers,
        early: true,
        earlyMinutes: 10,
      );
      final alerts = AdhanPlan.planEarly(mansoura, now, settings, days: 1);
      expect(alerts.map((a) => a.prayer.key), ['maghrib', 'isha']);

      // A 5-minute reminder at exactly the same moment is not in the future.
      final five = AdhanPlan.planEarly(
        mansoura,
        now,
        settings.copyWith(earlyMinutes: 5),
        days: 1,
      );
      expect(five.map((a) => a.prayer.key), ['maghrib', 'isha']);
    });
  });

  group('AdhanCubit: reminder and app notifications', () {
    test('defaults: reminder off, 10 minutes, notifications on', () async {
      final cubit = AdhanCubit(
        await mockPrefs(),
        requestPermission: () async => true,
      );
      expect(cubit.state.early, isFalse);
      expect(cubit.state.earlyMinutes, 10);
      expect(cubit.state.appNotifications, isTrue);
      await cubit.close();
    });

    test('turning the reminder on asks for permission and saves', () async {
      final prefs = await mockPrefs();
      final cubit = AdhanCubit(prefs, requestPermission: () async => true);
      expect(await cubit.setEarly(true), isTrue);
      await cubit.setEarlyMinutes(15);
      expect(cubit.state.early, isTrue);
      expect(prefs.getBool('adhan_early'), isTrue);
      expect(prefs.getInt('adhan_early_minutes'), 15);
      expect(AdhanCubit.readSaved(prefs).earlyMinutes, 15);
      await cubit.close();
    });

    test('a refused permission keeps the reminder off', () async {
      final prefs = await mockPrefs();
      final cubit = AdhanCubit(prefs, requestPermission: () async => false);
      expect(await cubit.setEarly(true), isFalse);
      expect(cubit.state.early, isFalse);
      await cubit.close();
    });

    test('only 5, 10 or 15 minutes are accepted', () async {
      final prefs = await mockPrefs();
      final cubit = AdhanCubit(prefs, requestPermission: () async => true);
      await cubit.setEarlyMinutes(7);
      expect(cubit.state.earlyMinutes, 10);
      await cubit.close();
    });

    test('a bad saved value falls back to 10 minutes', () async {
      final prefs = await mockPrefs({'adhan_early_minutes': 42});
      expect(AdhanCubit.readSaved(prefs).earlyMinutes, 10);
    });

    test('app notifications off is saved and keeps the other switches', () async {
      final prefs = await mockPrefs({
        'adhan_enabled': true,
        'adhan_early': true,
      });
      final cubit = AdhanCubit(prefs, requestPermission: () async => true);
      await cubit.setAppNotifications(false);
      expect(cubit.state.appNotifications, isFalse);
      expect(cubit.state.enabled, isTrue);
      expect(cubit.state.early, isTrue);
      expect(prefs.getBool('notifications_on'), isFalse);
      await cubit.close();
    });
  });
}
