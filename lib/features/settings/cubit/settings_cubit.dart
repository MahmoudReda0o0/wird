import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reading and counting preferences from Settings.
@immutable
class AppPreferences {
  const AppPreferences({
    this.zikrScale = 1.0,
    this.sabhaHaptics = true,
    this.fastReminders = false,
    this.occasionReminders = false,
    this.hijriFirst = false,
  });

  /// The zikr text sizes: small, normal, large.
  static const zikrScales = [0.85, 1.0, 1.2];

  /// Multiplies the zikr font size (one of [zikrScales]).
  final double zikrScale;

  /// A short vibration with each count, and a stronger one when a zikr is
  /// done (the sabha and the azkar cards).
  final bool sabhaHaptics;

  /// «بكرة صيام» the night before the white days and every Monday and
  /// Thursday.
  final bool fastReminders;

  /// «بكرة …» the night before every occasion (Ramadan, the Eids, Arafah,
  /// Ashura…).
  final bool occasionReminders;

  /// The calendar shows Hijri months with the Gregorian day small under
  /// each day. False (the default): Gregorian months, Hijri small.
  final bool hijriFirst;

  AppPreferences copyWith({
    double? zikrScale,
    bool? sabhaHaptics,
    bool? fastReminders,
    bool? occasionReminders,
    bool? hijriFirst,
  }) => AppPreferences(
    zikrScale: zikrScale ?? this.zikrScale,
    sabhaHaptics: sabhaHaptics ?? this.sabhaHaptics,
    fastReminders: fastReminders ?? this.fastReminders,
    occasionReminders: occasionReminders ?? this.occasionReminders,
    hijriFirst: hijriFirst ?? this.hijriFirst,
  );
}

/// [AppPreferences], saved on every change.
class SettingsCubit extends Cubit<AppPreferences> {
  SettingsCubit(this._prefs) : super(readSaved(_prefs));

  final SharedPreferences _prefs;
  static const _zikrScaleKey = 'zikr_scale';
  static const _hapticsKey = 'sabha_haptics';
  static const _fastKey = 'fast_reminders';
  static const _occasionsKey = 'occasion_reminders';
  static const _hijriFirstKey = 'calendar_hijri_first';

  /// What's saved (also used by the background task).
  static AppPreferences readSaved(SharedPreferences prefs) {
    final scale = prefs.getDouble(_zikrScaleKey);
    return AppPreferences(
      zikrScale: AppPreferences.zikrScales.contains(scale) ? scale! : 1.0,
      sabhaHaptics: prefs.getBool(_hapticsKey) ?? true,
      fastReminders: prefs.getBool(_fastKey) ?? false,
      occasionReminders: prefs.getBool(_occasionsKey) ?? false,
      hijriFirst: prefs.getBool(_hijriFirstKey) ?? false,
    );
  }

  Future<void> setZikrScale(double scale) async {
    if (!AppPreferences.zikrScales.contains(scale)) return;
    emit(state.copyWith(zikrScale: scale));
    await _prefs.setDouble(_zikrScaleKey, scale);
  }

  Future<void> setSabhaHaptics(bool on) async {
    emit(state.copyWith(sabhaHaptics: on));
    await _prefs.setBool(_hapticsKey, on);
  }

  Future<void> setFastReminders(bool on) async {
    await _prefs.setBool(_fastKey, on);
    emit(state.copyWith(fastReminders: on));
  }

  Future<void> setOccasionReminders(bool on) async {
    await _prefs.setBool(_occasionsKey, on);
    emit(state.copyWith(occasionReminders: on));
  }

  Future<void> setHijriFirst(bool on) async {
    emit(state.copyWith(hijriFirst: on));
    await _prefs.setBool(_hijriFirstKey, on);
  }
}
