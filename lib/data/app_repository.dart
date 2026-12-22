import 'dart:convert';

import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/prior_knowledge.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/app_logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Everything the app persists, loaded in one go.
class AppSnapshot {
  final User user;
  final AppSettings settings;

  /// Only sets that have been touched (state != notStarted). Keyed by id.
  final Map<String, VerseSet> sets;
  final List<MemorizationSession> sessions;
  final Map<String, DateTime> achievementsUnlockedAt;
  final PriorKnowledge priorKnowledge;
  final List<Mistake> mistakes;

  const AppSnapshot({
    required this.user,
    required this.settings,
    required this.sets,
    required this.sessions,
    required this.achievementsUnlockedAt,
    this.priorKnowledge = PriorKnowledge.none,
    this.mistakes = const [],
  });

  AppSnapshot copyWith({
    User? user,
    AppSettings? settings,
    Map<String, VerseSet>? sets,
    List<MemorizationSession>? sessions,
    Map<String, DateTime>? achievementsUnlockedAt,
    PriorKnowledge? priorKnowledge,
    List<Mistake>? mistakes,
  }) {
    return AppSnapshot(
      user: user ?? this.user,
      settings: settings ?? this.settings,
      sets: sets ?? this.sets,
      sessions: sessions ?? this.sessions,
      achievementsUnlockedAt: achievementsUnlockedAt ?? this.achievementsUnlockedAt,
      priorKnowledge: priorKnowledge ?? this.priorKnowledge,
      mistakes: mistakes ?? this.mistakes,
    );
  }
}

/// Thrown when an import document cannot be understood.
class ImportFormatException implements Exception {
  final String message;
  const ImportFormatException(this.message);
  @override
  String toString() => message;
}

/// Thrown by [AppRepository.load] when stored documents cannot be read. The
/// originals are untouched and copied aside ([AppRepository.unreadableCopies]).
class UnreadableDataException implements Exception {
  /// Storage keys of the damaged documents.
  final List<String> documents;
  const UnreadableDataException(this.documents);
  @override
  String toString() => 'Unreadable documents: ${documents.join(', ')}';
}

/// SharedPreferences-backed storage with JSON documents per concern.
class AppRepository {
  static const String keyUser = 'kottab.v1.user';
  static const String keySettings = 'kottab.v1.settings';
  static const String keySets = 'kottab.v1.sets';
  static const String keySessions = 'kottab.v1.sessions';
  static const String keyAchievements = 'kottab.v1.achievements';
  static const String keyPriorKnowledge = 'kottab.v1.prior_knowledge';
  static const String keyMistakes = 'kottab.v1.mistakes';
  static const String keySearchHistory = 'kottab.v1.search_history';

  /// Kept under its legacy name so existing installs skip onboarding.
  static const String keyOnboardingDone = 'app_initialized';

  /// Prefix of the copies of unreadable documents (a list per document).
  static const String unreadablePrefix = 'kottab.unreadable.';

  static const int maxStoredSessions = 5000;
  static const int exportFormatVersion = 1;

  /// A backup that is being restored: the whole document, there from before
  /// the first change until after the last.
  static const String keyPendingImport = 'kottab.v1.pending_import';

  // Legacy (pre-1.0) keys — migrated once, then removed.
  static const String _legacyUser = 'user_data';
  static const String _legacyStats = 'statistics_data';
  static const String _legacyMemorized = 'memorized_sets';
  static const String _legacyInProgress = 'in_progress_sets';
  static const String _legacyProgressPrefix = 'progress_';

  SharedPreferences? _prefs;

  Future<SharedPreferences> get _p async =>
      _prefs ??= await SharedPreferences.getInstance();

  // ---------------------------------------------------------------- load

  /// Reads everything. When a document, or an item in it, is damaged, a copy
  /// is kept and [UnreadableDataException] is thrown: carrying on with an
  /// empty document would let the next save overwrite the damaged one. With
  /// [acceptUnreadable] the readable part is returned and saved instead.
  Future<AppSnapshot> load({required DateTime now, bool acceptUnreadable = false}) async {
    final prefs = await _p;
    final damaged = <String>{};
    await _finishPendingImport(prefs, now);
    final hasLegacyUser = !prefs.containsKey(keyUser) && prefs.containsKey(_legacyUser);
    if (hasLegacyUser ||
        prefs.containsKey(_legacyMemorized) ||
        prefs.containsKey(_legacyInProgress)) {
      await _migrateLegacy(prefs, now);
    }

    final user = _readJson(prefs, keyUser, User.fromJson, damaged) ?? User.create(now: now);
    final settings =
        _readJson(prefs, keySettings, AppSettings.fromJson, damaged) ?? const AppSettings();

    final stored = <VerseSet>[];
    final setsRaw = _readJson<Map<String, dynamic>>(prefs, keySets, (j) => j, damaged);
    if (setsRaw != null) {
      for (final entry in setsRaw.entries) {
        try {
          stored.add(VerseSet.fromJson(entry.value as Map<String, dynamic>));
        } catch (e) {
          AppLogger.e('Corrupt set ${entry.key}', error: e);
          damaged.add(keySets);
        }
      }
    }
    // Sets written by an older division of the surahs are carried over.
    final sets = QuranData.remapToCurrentSets(stored);

    final sessions = <MemorizationSession>[];
    final sessionsRaw = _readJsonList(prefs, keySessions, damaged);
    for (final item in sessionsRaw) {
      try {
        sessions.add(MemorizationSession.fromJson(item as Map<String, dynamic>));
      } catch (e) {
        AppLogger.e('Corrupt session', error: e);
        damaged.add(keySessions);
      }
    }
    sessions.sort((a, b) => a.date.compareTo(b.date));

    final unlocked = <String, DateTime>{};
    final unlockedRaw = _readJson<Map<String, dynamic>>(prefs, keyAchievements, (j) => j, damaged);
    unlockedRaw?.forEach((id, value) {
      final d = value is String ? DateTime.tryParse(value) : null;
      if (d != null) {
        unlocked[id] = d;
      } else {
        damaged.add(keyAchievements);
      }
    });

    final prior = _readJson(prefs, keyPriorKnowledge, PriorKnowledge.fromJson, damaged) ?? PriorKnowledge.none;

    final mistakes = <Mistake>[];
    final mistakesRaw = _readJson<List<dynamic>>(prefs, keyMistakes, (j) => j['items'] as List, damaged);
    for (final item in mistakesRaw ?? const []) {
      try {
        mistakes.add(Mistake.fromJson(item as Map<String, dynamic>));
      } catch (e) {
        AppLogger.e('Corrupt mistake', error: e);
        damaged.add(keyMistakes);
      }
    }

    final snapshot = AppSnapshot(
      user: user,
      settings: settings,
      sets: sets,
      sessions: sessions,
      achievementsUnlockedAt: unlocked,
      priorKnowledge: prior,
      mistakes: mistakes,
    );
    if (damaged.isNotEmpty) {
      for (final key in damaged) {
        await _keepUnreadable(prefs, key);
      }
      if (!acceptUnreadable) throw UnreadableDataException(damaged.toList());
      await saveAll(snapshot);
    }
    return snapshot;
  }

  /// Puts the raw text of [key] aside, once per distinct content.
  Future<void> _keepUnreadable(SharedPreferences prefs, String key) async {
    final raw = '${prefs.get(key)}';
    final copies = prefs.getStringList('$unreadablePrefix$key') ?? const [];
    if (copies.contains(raw)) return;
    if (!await prefs.setStringList('$unreadablePrefix$key', [...copies, raw])) {
      throw StateError('No copy of $key could be kept');
    }
  }

  /// Damaged documents found so far: storage key → raw texts, oldest first.
  Future<Map<String, List<String>>> unreadableCopies() async {
    final prefs = await _p;
    return {
      for (final key in prefs.getKeys())
        if (key.startsWith(unreadablePrefix))
          key.substring(unreadablePrefix.length): prefs.getStringList(key) ?? const [],
    };
  }

  // ---------------------------------------------------------------- save

  Future<bool> saveUser(User user) async =>
      (await _p).setString(keyUser, jsonEncode(user.toJson()));

  Future<bool> saveSettings(AppSettings settings) async =>
      (await _p).setString(keySettings, jsonEncode(settings.toJson()));

  Future<bool> saveSets(Map<String, VerseSet> sets) async {
    final json = {
      for (final e in sets.entries)
        if (e.value.isStarted) e.key: e.value.toJson(),
    };
    return (await _p).setString(keySets, jsonEncode(json));
  }

  Future<bool> saveSessions(List<MemorizationSession> sessions) async {
    final kept = sessions.length > maxStoredSessions
        ? sessions.sublist(sessions.length - maxStoredSessions)
        : sessions;
    return (await _p)
        .setString(keySessions, jsonEncode(kept.map((s) => s.toJson()).toList()));
  }

  Future<bool> saveAchievements(Map<String, DateTime> unlockedAt) async {
    return (await _p).setString(
      keyAchievements,
      jsonEncode({for (final e in unlockedAt.entries) e.key: e.value.toIso8601String()}),
    );
  }

  Future<bool> savePriorKnowledge(PriorKnowledge prior) async =>
      (await _p).setString(keyPriorKnowledge, jsonEncode(prior.toJson()));

  Future<bool> saveMistakes(List<Mistake> mistakes) async => (await _p).setString(
        keyMistakes,
        jsonEncode({'version': 1, 'text': QuranText.version, 'items': [for (final m in mistakes) m.toJson()]}),
      );

  /// Writes every document; throws when the device refuses one.
  Future<void> saveAll(AppSnapshot s) async {
    _check(await saveUser(s.user));
    _check(await saveSettings(s.settings));
    _check(await saveSets(s.sets));
    _check(await saveSessions(s.sessions));
    _check(await saveAchievements(s.achievementsUnlockedAt));
    _check(await savePriorKnowledge(s.priorKnowledge));
    _check(await saveMistakes(s.mistakes));
  }

  static void _check(bool written) {
    if (!written) throw StateError('The device did not store the data');
  }

  /// Replaces all data with [incoming] so that an interruption loses neither:
  /// the backup is first stored whole, in one write, next to the current
  /// data. Killed after that, the next [load] finishes the job; when a write
  /// fails, [previous] is put back and the error rethrown. (Without a
  /// readable [previous] the backup stays pending for the next [load].)
  Future<void> replaceAll(AppSnapshot incoming, {required AppSnapshot? previous, required DateTime now}) async {
    final prefs = await _p;
    try {
      _check(await prefs.setString(keyPendingImport, jsonEncode(toExportJson(incoming, now: now))));
      await saveAll(incoming);
    } catch (_) {
      if (previous != null) {
        await saveAll(previous);
        await prefs.remove(keyPendingImport);
      }
      rethrow;
    }
    await prefs.remove(keySearchHistory);
    await prefs.remove(keyPendingImport);
  }

  Future<void> _finishPendingImport(SharedPreferences prefs, DateTime now) async {
    final raw = prefs.getString(keyPendingImport);
    if (raw == null) return;
    AppLogger.d('Finishing an interrupted import', tag: 'repository');
    final AppSnapshot incoming;
    try {
      incoming = fromExportJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      AppLogger.e('Pending import unreadable, keeping the current data', error: e);
      await _keepUnreadable(prefs, keyPendingImport);
      await prefs.remove(keyPendingImport);
      return;
    }
    await saveAll(incoming);
    await prefs.remove(keyPendingImport);
  }

  /// Removes every piece of user data (settings and onboarding flag included).
  Future<void> clearAll() async {
    final prefs = await _p;
    for (final key in prefs.getKeys().toList()) {
      if (key.startsWith('kottab.') ||
          key == _legacyUser ||
          key == _legacyStats ||
          key == _legacyMemorized ||
          key == _legacyInProgress ||
          key.startsWith(_legacyProgressPrefix)) {
        await prefs.remove(key);
      }
    }
  }

  // ---------------------------------------------------------------- misc

  Future<bool> isOnboardingDone() async =>
      (await _p).getBool(keyOnboardingDone) ?? false;

  Future<void> setOnboardingDone(bool done) async =>
      (await _p).setBool(keyOnboardingDone, done);

  Future<List<String>> loadSearchHistory() async =>
      (await _p).getStringList(keySearchHistory) ?? const [];

  Future<void> saveSearchHistory(List<String> history) async =>
      (await _p).setStringList(keySearchHistory, history);

  // ---------------------------------------------------------- export/import

  static Map<String, dynamic> toExportJson(AppSnapshot s, {required DateTime now}) => {
        'app': 'kottab',
        'format': exportFormatVersion,
        'exportedAt': now.toIso8601String(),
        'user': s.user.toJson(),
        'settings': s.settings.toJson(),
        'sets': [for (final v in s.sets.values) if (v.isStarted) v.toJson()],
        'sessions': s.sessions.map((e) => e.toJson()).toList(),
        'achievements': {
          for (final e in s.achievementsUnlockedAt.entries)
            e.key: e.value.toIso8601String()
        },
        'priorKnowledge': s.priorKnowledge.toJson(),
        'mistakes': [for (final m in s.mistakes) m.toJson()],
      };

  static AppSnapshot fromExportJson(Map<String, dynamic> json) {
    if (json['app'] != 'kottab' || json['format'] is! int) {
      throw const ImportFormatException('الملف ليس نسخة احتياطية من كتّاب');
    }
    if ((json['format'] as int) > exportFormatVersion) {
      throw const ImportFormatException('النسخة الاحتياطية من إصدار أحدث من التطبيق');
    }
    try {
      final sets = QuranData.remapToCurrentSets([
        for (final item in (json['sets'] as List? ?? const []))
          VerseSet.fromJson(item as Map<String, dynamic>),
      ]);
      final sessions = [
        for (final item in (json['sessions'] as List? ?? const []))
          MemorizationSession.fromJson(item as Map<String, dynamic>)
      ]..sort((a, b) => a.date.compareTo(b.date));
      final unlocked = <String, DateTime>{};
      (json['achievements'] as Map<String, dynamic>? ?? const {}).forEach((k, v) {
        final d = DateTime.tryParse(v as String? ?? '');
        if (d != null) unlocked[k] = d;
      });
      final priorRaw = json['priorKnowledge'] as Map<String, dynamic>?;
      return AppSnapshot(
        user: User.fromJson(json['user'] as Map<String, dynamic>? ?? const {}),
        settings: AppSettings.fromJson(json['settings'] as Map<String, dynamic>? ?? const {}),
        sets: sets,
        sessions: sessions,
        achievementsUnlockedAt: unlocked,
        priorKnowledge: priorRaw == null ? PriorKnowledge.none : PriorKnowledge.fromJson(priorRaw),
        mistakes: [
          for (final item in (json['mistakes'] as List? ?? const [])) Mistake.fromJson(item as Map<String, dynamic>),
        ],
      );
    } catch (e) {
      throw ImportFormatException('تعذّر قراءة الملف: $e');
    }
  }

  // ------------------------------------------------------------ migration

  /// `"surah:start-end"` → a fresh set of that range (whatever the current
  /// division), or null when the id is not a range of a real surah.
  static VerseSet? _parseLegacyId(String id) {
    final m = RegExp(r'^(\d+):(\d+)-(\d+)$').firstMatch(id);
    if (m == null) return null;
    final surahId = int.parse(m[1]!);
    final start = int.parse(m[2]!);
    final end = int.parse(m[3]!);
    if (!QuranData.isValidSurahId(surahId) || start < 1 || end < start) return null;
    if (end > QuranData.getSurahById(surahId).verseCount) return null;
    return VerseSet.fresh(surahId: surahId, startVerse: start, endVerse: end);
  }

  /// Converts the pre-1.0 storage (ID lists + a user blob) into the new
  /// documents, then deletes the old keys. Sessions cannot be reconstructed.
  Future<void> _migrateLegacy(SharedPreferences prefs, DateTime now) async {
    AppLogger.d('Migrating legacy storage', tag: 'repository');
    User user = User.create(now: now);
    AppSettings settings = const AppSettings();
    final legacyUser = prefs.getString(_legacyUser);
    if (legacyUser != null && legacyUser.isNotEmpty) {
      try {
        final map = jsonDecode(legacyUser) as Map<String, dynamic>;
        user = User.fromJson(map);
        if (map['settings'] is Map<String, dynamic>) {
          settings = AppSettings.fromLegacyMap(map['settings'] as Map<String, dynamic>);
        }
      } catch (e) {
        AppLogger.e('Legacy user unreadable, starting fresh', error: e);
        await _keepUnreadable(prefs, _legacyUser);
      }
    }

    // Legacy ids follow the old 5/10-ayah division; they are parsed as
    // ranges and remapped onto the current sets below.
    final legacy = <VerseSet>[];
    final anchor = MemorizationRules.addDays(now, -1);
    for (final id in prefs.getStringList(_legacyMemorized) ?? const []) {
      final fresh = _parseLegacyId(id);
      if (fresh == null) continue;
      legacy.add(fresh.copyWith(
        status: MemorizationStatus.memorized,
        startedAt: anchor,
        memorizedAt: anchor,
        lastReviewAt: anchor,
        lastQuality: 1.0,
        sessionCount: 1,
        qualitySum: 1.0,
        successStreak: MemorizationRules.reviewsToGraduate,
      ));
    }
    final memorizedIds = {for (final s in legacy) s.id};
    for (final id in prefs.getStringList(_legacyInProgress) ?? const []) {
      if (memorizedIds.contains(id)) continue;
      final fresh = _parseLegacyId(id);
      if (fresh == null) continue;
      final progress = prefs.getDouble('$_legacyProgressPrefix$id') ?? 0.0;
      legacy.add(fresh.copyWith(
        status: MemorizationStatus.inProgress,
        startedAt: anchor,
        lastReviewAt: anchor,
        lastQuality: progress,
        sessionCount: 1,
        qualitySum: progress,
        successStreak: (progress * MemorizationRules.reviewsToGraduate)
            .floor()
            .clamp(0, MemorizationRules.reviewsToGraduate - 1),
      ));
    }
    final sets = QuranData.remapToCurrentSets(legacy);

    await saveUser(user);
    await saveSettings(settings);
    await saveSets(sets);
    await saveSessions(const []);
    await saveAchievements(const {});

    for (final key in prefs.getKeys().toList()) {
      if (key == _legacyUser ||
          key == _legacyStats ||
          key == _legacyMemorized ||
          key == _legacyInProgress ||
          key.startsWith(_legacyProgressPrefix)) {
        await prefs.remove(key);
      }
    }
  }

  // -------------------------------------------------------------- helpers

  T? _readJson<T>(
    SharedPreferences prefs,
    String key,
    T Function(Map<String, dynamic>) parse,
    Set<String> damaged,
  ) {
    final raw = prefs.get(key);
    if (raw == null || raw == '') return null;
    try {
      return parse(jsonDecode(raw as String) as Map<String, dynamic>);
    } catch (e) {
      AppLogger.e('Corrupt document $key', error: e);
      damaged.add(key);
      return null;
    }
  }

  List<dynamic> _readJsonList(SharedPreferences prefs, String key, Set<String> damaged) {
    final raw = prefs.get(key);
    if (raw == null || raw == '') return const [];
    try {
      return jsonDecode(raw as String) as List<dynamic>;
    } catch (e) {
      AppLogger.e('Corrupt list $key', error: e);
      damaged.add(key);
      return const [];
    }
  }
}
