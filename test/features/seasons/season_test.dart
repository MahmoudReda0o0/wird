import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_guide/features/seasons/cubit/season_cubit.dart';
import 'package:my_guide/features/seasons/data/season_store.dart';
import 'package:my_guide/features/seasons/data/season_theme.dart';

import '../../helpers/test_app.dart';

Map<String, Object?> row(
  String slug,
  String starts,
  String ends, {
  int lead = 0,
  int priority = 1,
  String? countdown,
  String? note,
  String? pattern,
}) => {
  'slug': slug,
  'starts_on': starts,
  'ends_on': ends,
  'lead_days': lead,
  'priority': priority,
  'countdown_label': countdown,
  'note_title': note,
  'pattern_image': pattern,
  'colors_light': {'primary': '#1E5A4A'},
};

SeasonTheme theme(
  String starts,
  String ends, {
  int lead = 0,
  String? countdown = 'باقي',
}) => SeasonTheme.fromJson(
  row('t', starts, ends, lead: lead, countdown: countdown),
)!;

DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

void main() {
  group('SeasonTheme', () {
    test('reads a row and writes it back the same', () {
      final t = SeasonTheme.fromJson(
        row(
          'ramadan_1448',
          '2027-02-08',
          '2027-03-09',
          lead: 10,
          note: 'رمضان كريم',
          pattern: 'ramadan/1448/stars.png',
        )..['pattern_opacity'] = 0.9,
      )!;
      expect(t.slug, 'ramadan_1448');
      expect(t.startsOn, day(2027, 2, 8));
      expect(t.patternOpacity, 0.3, reason: 'clamped to 0.3');
      expect(t.colorsLight['primary'], const Color(0xFF1E5A4A));
      expect(t.images, ['ramadan/1448/stars.png']);
      expect(t.hasNote, isTrue);
      final again = SeasonTheme.fromJson(
        jsonDecode(jsonEncode(t.toJson())),
      )!;
      expect(again.toJson(), t.toJson());
    });

    test('rejects rows without dates or that end before they start', () {
      expect(SeasonTheme.fromJson({'slug': 'x'}), isNull);
      expect(SeasonTheme.fromJson(row('x', '2027-03-09', '2027-02-08')), isNull);
      expect(SeasonTheme.fromJson('nope'), isNull);
    });

    test('on from the first day to the last day, inclusive', () {
      final t = theme('2027-02-08', '2027-03-09');
      expect(t.isOn(day(2027, 2, 7)), isFalse);
      expect(t.isOn(day(2027, 2, 8)), isTrue);
      expect(t.isOn(day(2027, 3, 9)), isTrue);
      expect(t.isOn(day(2027, 3, 10)), isFalse);
    });

    test('counts down for lead_days before the start', () {
      final t = theme('2027-02-08', '2027-03-09', lead: 10);
      expect(t.isCountingDown(day(2027, 1, 28)), isFalse);
      expect(t.isCountingDown(day(2027, 1, 29)), isTrue);
      expect(t.daysUntil(day(2027, 1, 29)), 10);
      expect(t.isCountingDown(day(2027, 2, 7)), isTrue);
      expect(t.daysUntil(day(2027, 2, 7)), 1);
      expect(t.isCountingDown(day(2027, 2, 8)), isFalse);
    });

    test('no countdown without a label', () {
      final t = theme('2027-02-08', '2027-03-09', lead: 10, countdown: null);
      expect(t.isCountingDown(day(2027, 2, 1)), isFalse);
    });

    test('kept when it (or its countdown) starts within 15 days', () {
      final t = theme('2027-02-08', '2027-03-09', lead: 10);
      // Countdown from 29 Jan; 15 days before that is 14 Jan.
      expect(t.isWanted(day(2027, 1, 13)), isFalse);
      expect(t.isWanted(day(2027, 1, 14)), isTrue);
      expect(t.isWanted(day(2027, 3, 9)), isTrue);
      expect(t.isWanted(day(2027, 3, 10)), isFalse);
    });

    test('day() ignores the time and the zone', () {
      expect(SeasonTheme.day(DateTime(2027, 2, 8, 23, 59)), day(2027, 2, 8));
    });
  });

  group('SeasonStore', () {
    test('prune drops themes that are over or too far away', () async {
      final prefs = await mockPrefs({
        'season_themes': jsonEncode([
          row('old', '2026-01-01', '2026-01-10'),
          row('soon', '2026-12-05', '2026-12-10'),
          row('far', '2027-06-01', '2027-06-10'),
        ]),
        'season_images': jsonEncode({}),
      });
      await SeasonStore.prune(prefs, day(2026, 11, 28));
      expect(
        SeasonStore.readThemes(prefs).map((t) => t.slug),
        ['soon'],
      );
    });

    test('prune removes everything when nothing is near', () async {
      final prefs = await mockPrefs({
        'season_themes': jsonEncode([row('far', '2027-06-01', '2027-06-10')]),
        'season_images': jsonEncode({'a.png': base64Encode([1, 2, 3])}),
      });
      await SeasonStore.prune(prefs, day(2026, 11, 28));
      expect(prefs.getString('season_themes'), isNull);
      expect(prefs.getString('season_images'), isNull);
    });

    test('a broken saved value reads as nothing', () async {
      final prefs = await mockPrefs({'season_themes': '{not json'});
      expect(SeasonStore.readThemes(prefs), isEmpty);
    });

    test('the note is marked seen once per slug', () async {
      final prefs = await mockPrefs();
      expect(SeasonStore.noteSeen(prefs, 'ramadan_1448'), isFalse);
      await SeasonStore.markNoteSeen(prefs, 'ramadan_1448');
      await SeasonStore.markNoteSeen(prefs, 'ramadan_1448');
      expect(SeasonStore.noteSeen(prefs, 'ramadan_1448'), isTrue);
      expect(prefs.getStringList('season_notes_seen'), ['ramadan_1448']);
    });
  });

  group('SeasonCubit', () {
    Future<SeasonCubit> cubitOn(DateTime now, List<Map<String, Object?>> rows) async {
      final prefs = await mockPrefs({
        'season_themes': jsonEncode(rows),
        'hijri_offset': 1,
      });
      return SeasonCubit(prefs, now: () => now);
    }

    test('the higher priority theme wins when two are on', () async {
      final cubit = await cubitOn(DateTime(2027, 3, 1, 10), [
        row('ramadan', '2027-02-08', '2027-03-09', note: 'رمضان'),
        row('last_ten', '2027-02-28', '2027-03-09', priority: 2),
      ]);
      expect(cubit.state.active?.slug, 'last_ten');
      expect(cubit.state.hijriOffset, 1);
      await cubit.close();
    });

    test('counts down to the nearest upcoming theme', () async {
      final cubit = await cubitOn(DateTime(2027, 2, 3, 10), [
        row('ramadan', '2027-02-08', '2027-03-09', lead: 10, countdown: 'باقي'),
        row('eid', '2027-03-10', '2027-03-12', lead: 40, countdown: 'العيد'),
      ]);
      expect(cubit.state.active, isNull);
      expect(cubit.state.upcoming?.slug, 'ramadan');
      expect(cubit.state.daysLeft, 5);
      await cubit.close();
    });

    test('the note shows once, then not again', () async {
      final cubit = await cubitOn(DateTime(2027, 2, 8, 10), [
        row('ramadan', '2027-02-08', '2027-03-09', note: 'رمضان كريم'),
      ]);
      expect(cubit.state.showNote, isTrue);
      await cubit.markNoteSeen();
      expect(cubit.state.showNote, isFalse);
      await cubit.close();
    });

    test('nothing saved: no theme, no countdown', () async {
      final cubit = SeasonCubit(
        await mockPrefs(),
        now: () => DateTime(2027, 2, 8),
      );
      expect(cubit.state.active, isNull);
      expect(cubit.state.upcoming, isNull);
      expect(cubit.state.showNote, isFalse);
      await cubit.close();
    });
  });
}
