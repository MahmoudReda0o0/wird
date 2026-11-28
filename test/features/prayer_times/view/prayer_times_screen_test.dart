import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/features/adhan/data/adhan_settings.dart';
import 'package:my_guide/features/prayer_times/view/prayer_times_screen.dart';

import '../../../helpers/test_app.dart';

void main() {
  Future<TestCubits> pumpScreen(
    WidgetTester tester, {
    bool permissionGranted = true,
  }) async {
    usePhoneSize(tester);
    final cubits = TestCubits(
      await mockPrefs(),
      permissionGranted: permissionGranted,
    );
    await tester.pumpWidget(testApp(cubits, home: const PrayerTimingScreen()));
    return cubits;
  }

  testWidgets('shows the six times for the saved city', (tester) async {
    await pumpScreen(tester);
    expect(find.text('المنصورة'), findsOneWidget);
    for (final name in [
      'الفجر',
      'الشروق',
      'الظهر',
      'العصر',
      'المغرب',
      'العشاء',
    ]) {
      expect(find.text(name), findsWidgets, reason: name);
    }
  });

  testWidgets('choosing another city updates the screen and is saved', (
    tester,
  ) async {
    final cubits = await pumpScreen(tester);
    await tester.tap(find.text('المنصورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('القاهرة'));
    await tester.pumpAndSettle();

    expect(find.text('القاهرة'), findsOneWidget);
    expect(find.text('المنصورة'), findsNothing);
    expect(cubits.city.state.id, 'cairo');
    expect(cubits.prefs.getString('prayer_city'), 'cairo');
  });

  testWidgets('turning the adhan on shows a sound menu per prayer', (
    tester,
  ) async {
    final cubits = await pumpScreen(tester);
    expect(find.byTooltip('أذان الفجر: الأذان كامل'), findsNothing);

    await tester.tap(find.text('صوت الأذان'));
    await tester.pumpAndSettle();

    expect(cubits.adhan.state.enabled, isTrue);
    expect(find.byTooltip('أذان الفجر: الأذان كامل'), findsOneWidget);

    // One menu sets that prayer to the opening only and keeps the others.
    await tester.tap(find.byTooltip('أذان الفجر: الأذان كامل'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('أول مقطع').last);
    await tester.pumpAndSettle();
    expect(find.byTooltip('أذان الفجر: أول مقطع'), findsOneWidget);
    expect(cubits.adhan.state.soundOf('fajr'), AdhanSound.short);
    expect(cubits.adhan.state.soundOf('dhuhr'), AdhanSound.full);

    await tester.tap(find.byTooltip('أذان الفجر: أول مقطع'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صامت').last);
    await tester.pumpAndSettle();
    expect(cubits.adhan.state.isOn('fajr'), isFalse);
  });

  testWidgets('with the adhan on, it can sound on silent too', (tester) async {
    final cubits = await pumpScreen(tester);
    expect(find.text('الأذان في الوضع الصامت'), findsNothing);

    await tester.tap(find.text('صوت الأذان'));
    await tester.pumpAndSettle();

    final alarm = find.text('الأذان في الوضع الصامت');
    await tester.ensureVisible(alarm);
    await tester.pumpAndSettle();
    await tester.tap(alarm);
    await tester.pumpAndSettle();

    expect(cubits.adhan.state.asAlarm, isTrue);
    expect(cubits.prefs.getBool('adhan_as_alarm'), isTrue);
  });

  testWidgets('the reminder before the adhan: on, then 15 minutes', (
    tester,
  ) async {
    final cubits = await pumpScreen(tester);
    final card = find.text('تنبيه قبل الأذان');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle();
    expect(find.text('15 د'), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(cubits.adhan.state.early, isTrue);
    expect(find.text('إشعار قبل كل صلاة بـ 10 دقايق'), findsOneWidget);

    await tester.ensureVisible(find.text('15 د'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15 د'));
    await tester.pumpAndSettle();
    expect(cubits.adhan.state.earlyMinutes, 15);
    expect(find.text('إشعار قبل كل صلاة بـ 15 دقيقة'), findsOneWidget);
  });

  testWidgets('app notifications off: the switches are locked, one note', (
    tester,
  ) async {
    usePhoneSize(tester);
    final cubits = TestCubits(
      await mockPrefs({'notifications_on': false, 'adhan_enabled': true}),
    );
    await tester.pumpWidget(testApp(cubits, home: const PrayerTimingScreen()));

    expect(find.text('الإشعارات مقفولة من الإعدادات'), findsOneWidget);
    await tester.tap(find.text('صوت الأذان'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(cubits.adhan.state.enabled, isTrue, reason: 'tap ignored');

    final early = find.text('تنبيه قبل الأذان');
    await tester.ensureVisible(early);
    await tester.tap(early, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(cubits.adhan.state.early, isFalse);
  });

  testWidgets('a refused permission keeps the adhan off and explains why', (
    tester,
  ) async {
    final cubits = await pumpScreen(tester, permissionGranted: false);
    await tester.tap(find.text('صوت الأذان'));
    await tester.pumpAndSettle();

    expect(cubits.adhan.state.enabled, isFalse);
    expect(
      find.text(
        'اسمح لوِرْد بالإشعارات من إعدادات الموبايل عشان الأذان يشتغل.',
      ),
      findsOneWidget,
    );
    expect(find.byTooltip('أذان الفجر: الأذان كامل'), findsNothing);
  });
}
