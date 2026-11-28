import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/features/calendar/view/hijri_calendar_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('shows the month, the coming occasion and the two switches', (
    tester,
  ) async {
    usePhoneSize(tester);
    final cubits = TestCubits(await mockPrefs());
    await tester.pumpWidget(
      testApp(cubits, home: const HijriCalendarScreen()),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('المناسبة الجاية'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('تنبيه المناسبات'), 200);
    expect(find.text('تنبيه الصيام'), findsOneWidget);
    expect(find.text('تنبيه المناسبات'), findsOneWidget);
  });

  testWidgets('the switches are saved', (tester) async {
    usePhoneSize(tester);
    final cubits = TestCubits(await mockPrefs());
    await tester.pumpWidget(
      testApp(cubits, home: const HijriCalendarScreen()),
    );
    await tester.pumpAndSettle();

    final fast = find.text('تنبيه الصيام');
    await tester.scrollUntilVisible(find.text('تنبيه المناسبات'), 200);
    await tester.pumpAndSettle();
    await tester.tap(fast);
    await tester.pumpAndSettle();
    expect(cubits.settings.state.fastReminders, isTrue);
    expect(cubits.prefs.getBool('fast_reminders'), isTrue);
    expect(cubits.settings.state.occasionReminders, isFalse);
  });

  testWidgets('moving to the next month and back to today', (tester) async {
    usePhoneSize(tester);
    final cubits = TestCubits(await mockPrefs());
    await tester.pumpWidget(
      testApp(cubits, home: const HijriCalendarScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('النهارده'), findsNothing);

    await tester.tap(find.byTooltip('الشهر الجاي'));
    await tester.pumpAndSettle();
    expect(find.text('النهارده'), findsOneWidget);

    await tester.tap(find.text('النهارده'));
    await tester.pumpAndSettle();
    expect(find.text('النهارده'), findsNothing);
  });
}
