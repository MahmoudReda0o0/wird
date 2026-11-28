import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/features/settings/cubit/settings_cubit.dart';
import 'package:my_guide/features/settings/widgets/notifications_lock.dart';

import '../../helpers/test_app.dart';

void main() {
  group('SettingsCubit', () {
    test('defaults', () async {
      final cubit = SettingsCubit(await mockPrefs());
      expect(cubit.state.zikrScale, 1.0);
      expect(cubit.state.sabhaHaptics, isTrue);
      expect(cubit.state.fastReminders, isFalse);
      expect(cubit.state.occasionReminders, isFalse);
      await cubit.close();
    });

    test('everything is saved and read back', () async {
      final prefs = await mockPrefs();
      final cubit = SettingsCubit(prefs);
      await cubit.setZikrScale(1.2);
      await cubit.setSabhaHaptics(false);
      await cubit.setFastReminders(true);
      await cubit.setOccasionReminders(true);
      final saved = SettingsCubit.readSaved(prefs);
      expect(saved.zikrScale, 1.2);
      expect(saved.sabhaHaptics, isFalse);
      expect(saved.fastReminders, isTrue);
      expect(saved.occasionReminders, isTrue);
      await cubit.close();
    });

    test('only the three font sizes are accepted', () async {
      final prefs = await mockPrefs({'zikr_scale': 3.0});
      final cubit = SettingsCubit(prefs);
      expect(cubit.state.zikrScale, 1.0);
      await cubit.setZikrScale(0.5);
      expect(cubit.state.zikrScale, 1.0);
      await cubit.close();
    });
  });

  group('NotificationsLock', () {
    Future<(TestCubits, ValueNotifier<int>)> pump(
      WidgetTester tester, {
      required bool notifications,
    }) async {
      final cubits = TestCubits(
        await mockPrefs({'notifications_on': notifications}),
      );
      final taps = ValueNotifier(0);
      await tester.pumpWidget(
        testApp(
          cubits,
          home: Scaffold(
            body: Column(
              children: [
                NotificationsLock(
                  child: TextButton(
                    onPressed: () => taps.value++,
                    child: const Text('زرار'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      return (cubits, taps);
    }

    testWidgets('on: the control works and there is no note', (tester) async {
      final (_, taps) = await pump(tester, notifications: true);
      await tester.tap(find.text('زرار'));
      expect(taps.value, 1);
      expect(find.byType(NotificationsOffNote), findsNothing);
    });

    testWidgets('off: greyed out, ignores taps, note under it', (
      tester,
    ) async {
      final (_, taps) = await pump(tester, notifications: false);
      await tester.tap(find.text('زرار'), warnIfMissed: false);
      expect(taps.value, 0);
      expect(find.text('الإشعارات مقفولة من الإعدادات'), findsOneWidget);
      expect(
        find.ancestor(of: find.text('زرار'), matching: find.byType(Opacity)),
        findsOneWidget,
      );
    });

    testWidgets('turning notifications back on unlocks it', (tester) async {
      final (cubits, taps) = await pump(tester, notifications: false);
      await cubits.adhan.setAppNotifications(true);
      await tester.pump();
      expect(find.byType(NotificationsOffNote), findsNothing);
      await tester.tap(find.text('زرار'));
      expect(taps.value, 1);
    });

    testWidgets('the note opens Settings', (tester) async {
      usePhoneSize(tester);
      final cubits = TestCubits(
        await mockPrefs({'notifications_on': false}),
      );
      await tester.pumpWidget(testApp(cubits, initialRoute: '/HijriCalendar'));
      await tester.pumpAndSettle();
      final note = find.byType(NotificationsOffNote);
      await tester.scrollUntilVisible(note, 200);
      await tester.pumpAndSettle();
      await tester.tap(note.first);
      await tester.pumpAndSettle();
      expect(find.text('إشعارات التطبيق'), findsOneWidget);
    });
  });
}
