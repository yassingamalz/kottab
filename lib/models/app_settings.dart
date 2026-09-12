import 'package:flutter/material.dart';
import 'package:kottab/utils/arabic_numbers.dart';

/// How the daily amount of new material is measured.
enum PaceUnit {
  /// A number of ayat (1–30).
  ayat,

  /// A number of rubʿ al-ḥizb (quarter-ḥizb, 1–4): the day's portion ends
  /// at the muṣḥaf's marker, so the amount varies with the ayat.
  rub;

  String get label {
    switch (this) {
      case PaceUnit.ayat:
        return 'بعدد الآيات';
      case PaceUnit.rub:
        return 'بأرباع الحزب';
    }
  }

  static PaceUnit fromName(String? name) =>
      PaceUnit.values.firstWhere((u) => u.name == name, orElse: () => PaceUnit.ayat);
}

/// User-adjustable settings. Persisted as one JSON document.
class AppSettings {
  /// آيات جديدة يوميًا — new ayat to memorize per day (1–30) when
  /// [paceUnit] is [PaceUnit.ayat].
  final int dailyVerseTarget;

  /// Whether the daily new portion is counted in ayat or in rubʿ al-ḥizb.
  final PaceUnit paceUnit;

  /// أرباع الحزب يوميًا — quarters of a ḥizb per day (1–4) when [paceUnit]
  /// is [PaceUnit.rub].
  final int rubPerDay;

  /// حجم مجموعة المراجعة — size of the rolling review window in ayat (5–50).
  /// Every set inside the window is reviewed every day.
  final int reviewWindowVerses;

  /// دورة المجموعة القديمة — base interval in days for old-lane reviews (1–30).
  final int oldReviewCycleDays;

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final bool reminderEnabled;
  final bool achievementNotificationsEnabled;
  final TimeOfDay reminderTime;

  /// الاهتزاز عند التفاعل — short vibrations on saves, selections, milestones.
  final bool hapticsEnabled;

  const AppSettings({
    this.dailyVerseTarget = 10,
    this.paceUnit = PaceUnit.ayat,
    this.rubPerDay = 1,
    this.reviewWindowVerses = 20,
    this.oldReviewCycleDays = 5,
    this.themeMode = ThemeMode.light,
    this.notificationsEnabled = true,
    this.reminderEnabled = true,
    this.achievementNotificationsEnabled = true,
    this.reminderTime = const TimeOfDay(hour: 20, minute: 0),
    this.hapticsEnabled = true,
  });

  static const int minDailyVerseTarget = 1;
  static const int maxDailyVerseTarget = 30;
  static const int minRubPerDay = 1;
  static const int maxRubPerDay = 4;

  /// «ربع حزب» … «حزب كامل» for a rubʿ count.
  static String rubLabel(int rubs) {
    switch (rubs.clamp(minRubPerDay, maxRubPerDay)) {
      case 1:
        return 'ربع حزب';
      case 2:
        return 'نصف حزب';
      case 3:
        return 'ثلاثة أرباع حزب';
      default:
        return 'حزب كامل';
    }
  }

  /// The daily pace in words: «١٠ آيات يوميًا» or «ربع حزب يوميًا».
  String get paceLabel => paceUnit == PaceUnit.ayat
      ? '${ArabicNumbers.formatVerseCount(dailyVerseTarget)} يوميًا'
      : '${rubLabel(rubPerDay)} يوميًا';
  static const int minReviewWindowVerses = 5;
  static const int maxReviewWindowVerses = 50;
  static const int minOldReviewCycleDays = 1;
  static const int maxOldReviewCycleDays = 30;

  AppSettings copyWith({
    int? dailyVerseTarget,
    PaceUnit? paceUnit,
    int? rubPerDay,
    int? reviewWindowVerses,
    int? oldReviewCycleDays,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    bool? reminderEnabled,
    bool? achievementNotificationsEnabled,
    TimeOfDay? reminderTime,
    bool? hapticsEnabled,
  }) {
    return AppSettings(
      dailyVerseTarget: (dailyVerseTarget ?? this.dailyVerseTarget)
          .clamp(minDailyVerseTarget, maxDailyVerseTarget),
      paceUnit: paceUnit ?? this.paceUnit,
      rubPerDay: (rubPerDay ?? this.rubPerDay).clamp(minRubPerDay, maxRubPerDay),
      reviewWindowVerses: (reviewWindowVerses ?? this.reviewWindowVerses)
          .clamp(minReviewWindowVerses, maxReviewWindowVerses),
      oldReviewCycleDays: (oldReviewCycleDays ?? this.oldReviewCycleDays)
          .clamp(minOldReviewCycleDays, maxOldReviewCycleDays),
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      achievementNotificationsEnabled: achievementNotificationsEnabled ??
          this.achievementNotificationsEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'dailyVerseTarget': dailyVerseTarget,
        'paceUnit': paceUnit.name,
        'rubPerDay': rubPerDay,
        'reviewWindowVerses': reviewWindowVerses,
        'oldReviewCycleDays': oldReviewCycleDays,
        'themeMode': themeMode.name,
        'notificationsEnabled': notificationsEnabled,
        'reminderEnabled': reminderEnabled,
        'achievementNotificationsEnabled': achievementNotificationsEnabled,
        'reminderHour': reminderTime.hour,
        'reminderMinute': reminderTime.minute,
        'hapticsEnabled': hapticsEnabled,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings();
    return defaults.copyWith(
      dailyVerseTarget: json['dailyVerseTarget'] as int?,
      paceUnit: json['paceUnit'] == null ? null : PaceUnit.fromName(json['paceUnit'] as String?),
      rubPerDay: json['rubPerDay'] as int?,
      reviewWindowVerses: json['reviewWindowVerses'] as int?,
      oldReviewCycleDays: json['oldReviewCycleDays'] as int?,
      themeMode: ThemeMode.values.firstWhere(
        (m) => m.name == json['themeMode'],
        orElse: () => defaults.themeMode,
      ),
      notificationsEnabled: json['notificationsEnabled'] as bool?,
      reminderEnabled: json['reminderEnabled'] as bool?,
      achievementNotificationsEnabled:
          json['achievementNotificationsEnabled'] as bool?,
      reminderTime: TimeOfDay(
        hour: json['reminderHour'] as int? ?? defaults.reminderTime.hour,
        minute: json['reminderMinute'] as int? ?? defaults.reminderTime.minute,
      ),
      hapticsEnabled: json['hapticsEnabled'] as bool?,
    );
  }

  /// Reads the legacy `User.settings` map written by the pre-1.0 builds.
  factory AppSettings.fromLegacyMap(Map<String, dynamic> map) {
    const defaults = AppSettings();
    ThemeMode theme;
    switch (map['theme']) {
      case 'dark':
        theme = ThemeMode.dark;
        break;
      case 'system':
        theme = ThemeMode.system;
        break;
      default:
        theme = ThemeMode.light;
    }
    return defaults.copyWith(
      dailyVerseTarget: map['dailyVerseTarget'] as int?,
      reviewWindowVerses: map['reviewSetSize'] as int?,
      oldReviewCycleDays: map['oldReviewCycle'] as int?,
      themeMode: theme,
      notificationsEnabled: map['notifications'] as bool?,
      reminderEnabled: map['reminderNotifications'] as bool?,
      achievementNotificationsEnabled:
          map['achievementNotifications'] as bool?,
      reminderTime: TimeOfDay(
        hour: map['reminderHour'] as int? ?? defaults.reminderTime.hour,
        minute: map['reminderMinute'] as int? ?? defaults.reminderTime.minute,
      ),
    );
  }
}
