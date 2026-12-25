import 'package:flutter/material.dart';
import 'package:kottab/models/memorization_order.dart';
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

  /// أيام الحفظ الجديد — weekdays ([DateTime.weekday] values) on which the
  /// new lane plans material. Reviews run every day. Empty = review only.
  final Set<int> memorizationDays;

  /// حجم مجموعة المراجعة — size of the rolling review window in ayat (5–50)
  /// when [paceUnit] is [PaceUnit.ayat]. Every set inside the window is
  /// reviewed every day.
  final int reviewWindowVerses;

  /// مجموعة المراجعة بالأرباع — the window in rubʿ al-ḥizb (1–4) when
  /// [paceUnit] is [PaceUnit.rub]: the N most recently started quarters.
  final int reviewWindowRubs;

  /// دورة المجموعة القديمة — base interval in days for old-lane reviews (1–30).
  final int oldReviewCycleDays;

  /// ترتيب الحفظ — where new material starts and how it goes on.
  final MemorizationOrder newOrder;

  /// الحفظ الجديد متوقف — the new lane waits until the user resumes it;
  /// reviews go on.
  final bool newPaused;

  /// عند إتمام سورة — ask what comes next, or just go on.
  final bool askAfterSurah;

  /// The surah whose completion is still to be announced (kept until it is
  /// shown, so that closing the app does not lose it), and the last day one
  /// was announced: at most one a day.
  final int? stationSurah;
  final DateTime? stationShownOn;

  final ThemeMode themeMode;
  final bool notificationsEnabled;
  final bool reminderEnabled;
  final bool achievementNotificationsEnabled;
  final TimeOfDay reminderTime;

  /// الاهتزاز عند التفاعل — short vibrations on saves, selections, milestones.
  final bool hapticsEnabled;

  /// أخفِ النص — the ayat open covered, for reciting alone from memory.
  final bool ayatHidden;

  const AppSettings({
    this.dailyVerseTarget = 10,
    this.paceUnit = PaceUnit.ayat,
    this.rubPerDay = 1,
    this.memorizationDays = allWeekdays,
    this.reviewWindowVerses = 20,
    this.reviewWindowRubs = 1,
    this.oldReviewCycleDays = 5,
    this.newOrder = MemorizationOrder.mushaf,
    this.newPaused = false,
    this.askAfterSurah = true,
    this.stationSurah,
    this.stationShownOn,
    this.themeMode = ThemeMode.light,
    this.notificationsEnabled = true,
    this.reminderEnabled = true,
    this.achievementNotificationsEnabled = true,
    this.reminderTime = const TimeOfDay(hour: 20, minute: 0),
    this.hapticsEnabled = true,
    this.ayatHidden = false,
  });

  static const int minDailyVerseTarget = 1;
  static const int maxDailyVerseTarget = 30;
  static const int minRubPerDay = 1;
  static const int maxRubPerDay = 4;
  static const int minReviewWindowRubs = 1;
  static const int maxReviewWindowRubs = 4;

  /// Every weekday, Saturday first: the order the week is shown in.
  static const List<int> weekOrder = [
    DateTime.saturday,
    DateTime.sunday,
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  ];
  static const Set<int> allWeekdays = {1, 2, 3, 4, 5, 6, 7};

  /// Whether the new lane plans material on [day].
  bool memorizesOn(DateTime day) => memorizationDays.contains(day.weekday);

  bool get memorizesEveryDay => memorizationDays.length == allWeekdays.length;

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

  /// The day's new amount in words: «١٠ آيات» or «ربع حزب».
  String get amountLabel => paceUnit == PaceUnit.ayat
      ? ArabicNumbers.formatVerseCount(dailyVerseTarget)
      : rubLabel(rubPerDay);

  /// The pace in words: «١٠ آيات يوميًا», «ربع حزب في ٥ أيام أسبوعيًا» or
  /// «مراجعة فقط، بلا حفظ جديد».
  String get paceLabel {
    if (memorizationDays.isEmpty) return 'مراجعة فقط، بلا حفظ جديد';
    if (memorizesEveryDay) return '$amountLabel يوميًا';
    return '$amountLabel في ${ArabicNumbers.formatDayCount(memorizationDays.length)} أسبوعيًا';
  }

  /// The review group in words: «٢٠ آية» or «ربع حزب».
  String get reviewWindowLabel => paceUnit == PaceUnit.ayat
      ? ArabicNumbers.formatVerseCount(reviewWindowVerses)
      : rubLabel(reviewWindowRubs);
  static const int minReviewWindowVerses = 5;
  static const int maxReviewWindowVerses = 50;
  static const int minOldReviewCycleDays = 1;
  static const int maxOldReviewCycleDays = 30;

  AppSettings copyWith({
    int? dailyVerseTarget,
    PaceUnit? paceUnit,
    int? rubPerDay,
    Set<int>? memorizationDays,
    int? reviewWindowVerses,
    int? reviewWindowRubs,
    int? oldReviewCycleDays,
    MemorizationOrder? newOrder,
    bool? newPaused,
    bool? askAfterSurah,
    int? stationSurah,
    bool clearStation = false,
    DateTime? stationShownOn,
    ThemeMode? themeMode,
    bool? notificationsEnabled,
    bool? reminderEnabled,
    bool? achievementNotificationsEnabled,
    TimeOfDay? reminderTime,
    bool? hapticsEnabled,
    bool? ayatHidden,
  }) {
    return AppSettings(
      dailyVerseTarget: (dailyVerseTarget ?? this.dailyVerseTarget)
          .clamp(minDailyVerseTarget, maxDailyVerseTarget),
      paceUnit: paceUnit ?? this.paceUnit,
      rubPerDay: (rubPerDay ?? this.rubPerDay).clamp(minRubPerDay, maxRubPerDay),
      memorizationDays: memorizationDays == null
          ? this.memorizationDays
          : Set.unmodifiable(memorizationDays.where(allWeekdays.contains)),
      reviewWindowVerses: (reviewWindowVerses ?? this.reviewWindowVerses)
          .clamp(minReviewWindowVerses, maxReviewWindowVerses),
      reviewWindowRubs: (reviewWindowRubs ?? this.reviewWindowRubs)
          .clamp(minReviewWindowRubs, maxReviewWindowRubs),
      oldReviewCycleDays: (oldReviewCycleDays ?? this.oldReviewCycleDays)
          .clamp(minOldReviewCycleDays, maxOldReviewCycleDays),
      newOrder: newOrder ?? this.newOrder,
      newPaused: newPaused ?? this.newPaused,
      askAfterSurah: askAfterSurah ?? this.askAfterSurah,
      stationSurah: clearStation ? null : (stationSurah ?? this.stationSurah),
      stationShownOn: stationShownOn ?? this.stationShownOn,
      themeMode: themeMode ?? this.themeMode,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      achievementNotificationsEnabled: achievementNotificationsEnabled ??
          this.achievementNotificationsEnabled,
      reminderTime: reminderTime ?? this.reminderTime,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      ayatHidden: ayatHidden ?? this.ayatHidden,
    );
  }

  Map<String, dynamic> toJson() => {
        'dailyVerseTarget': dailyVerseTarget,
        'paceUnit': paceUnit.name,
        'rubPerDay': rubPerDay,
        'memorizationDays': (memorizationDays.toList()..sort()),
        'reviewWindowVerses': reviewWindowVerses,
        'reviewWindowRubs': reviewWindowRubs,
        'oldReviewCycleDays': oldReviewCycleDays,
        if (newOrder != MemorizationOrder.mushaf) 'newOrder': newOrder.toJson(),
        if (newPaused) 'newPaused': true,
        'askAfterSurah': askAfterSurah,
        if (stationSurah != null) 'stationSurah': stationSurah,
        if (stationShownOn != null) 'stationShownOn': stationShownOn!.toIso8601String(),
        'themeMode': themeMode.name,
        'notificationsEnabled': notificationsEnabled,
        'reminderEnabled': reminderEnabled,
        'achievementNotificationsEnabled': achievementNotificationsEnabled,
        'reminderHour': reminderTime.hour,
        'reminderMinute': reminderTime.minute,
        'hapticsEnabled': hapticsEnabled,
        'ayatHidden': ayatHidden,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    const defaults = AppSettings();
    return defaults.copyWith(
      dailyVerseTarget: json['dailyVerseTarget'] as int?,
      paceUnit: json['paceUnit'] == null ? null : PaceUnit.fromName(json['paceUnit'] as String?),
      rubPerDay: json['rubPerDay'] as int?,
      memorizationDays: json['memorizationDays'] is List
          ? {for (final d in json['memorizationDays'] as List) if (d is int) d}
          : null,
      reviewWindowVerses: json['reviewWindowVerses'] as int?,
      reviewWindowRubs: json['reviewWindowRubs'] as int?,
      oldReviewCycleDays: json['oldReviewCycleDays'] as int?,
      newOrder: MemorizationOrder.fromJson(json['newOrder']),
      newPaused: json['newPaused'] == true,
      askAfterSurah: json['askAfterSurah'] != false,
      stationSurah: switch (json['stationSurah']) { final int id when id >= 1 && id <= 114 => id, _ => null },
      stationShownOn: switch (json['stationShownOn']) { final String d => DateTime.tryParse(d), _ => null },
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
      ayatHidden: json['ayatHidden'] as bool?,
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
