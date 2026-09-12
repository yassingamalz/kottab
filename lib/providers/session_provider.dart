import 'package:flutter/foundation.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/utils/app_logger.dart';

/// An unsaved session being edited in the modal.
class SessionDraft {
  final int surahId;
  final int startVerse;
  final int endVerse;
  final SessionType type;
  final double quality;
  final String notes;

  const SessionDraft({
    required this.surahId,
    required this.startVerse,
    required this.endVerse,
    required this.type,
    this.quality = 0.8,
    this.notes = '',
  });

  String get surahName => QuranData.getSurahById(surahId).arabicName;

  int get verseCount => endVerse - startVerse + 1;

  String get verseRange => '$startVerse-$endVerse';

  SessionDraft copyWith({
    int? surahId,
    int? startVerse,
    int? endVerse,
    SessionType? type,
    double? quality,
    String? notes,
  }) {
    return SessionDraft(
      surahId: surahId ?? this.surahId,
      startVerse: startVerse ?? this.startVerse,
      endVerse: endVerse ?? this.endVerse,
      type: type ?? this.type,
      quality: quality ?? this.quality,
      notes: notes ?? this.notes,
    );
  }
}

/// Owns the session draft and saves it through [AppStore].
class SessionProvider extends ChangeNotifier {
  SessionProvider(this._store) {
    _store.addListener(notifyListeners);
  }

  final AppStore _store;
  SessionDraft? _draft;
  bool _isSaving = false;

  SessionDraft? get draft => _draft;
  bool get isSaving => _isSaving;
  bool get isLoading => !_store.isLoaded;
  List<Surah> get surahs => _store.surahs;

  /// Sets covered by the current draft range (whole sets only).
  List<VerseSet> get coveredSets {
    final d = _draft;
    if (d == null) return const [];
    return QuranData.setsInRange(d.surahId, d.startVerse, d.endVerse)
        .map((fresh) => _store.setById(fresh.id))
        .toList();
  }

  /// The lane the engine would put the first covered set in.
  SessionType get suggestedType {
    final covered = coveredSets;
    if (covered.isEmpty) return SessionType.newMemorization;
    return _store.laneFor(covered.first);
  }

  // ---------------------------------------------------------------- start

  /// Starts a draft for [surahId], pre-selecting the most relevant set:
  /// the first not-started set, else the first in-progress one, else the
  /// first set of the surah.
  void startSession({required int surahId, SessionType? type}) {
    if (!QuranData.isValidSurahId(surahId)) surahId = 1;
    final surah = _store.surahById(surahId);
    final target = surah.verseSets.firstWhere(
      (s) => !s.isStarted,
      orElse: () => surah.verseSets.firstWhere(
        (s) => s.status == MemorizationStatus.inProgress,
        orElse: () => surah.verseSets.first,
      ),
    );
    startSessionForSet(target, type: type);
  }

  void startSessionForSet(VerseSet set, {SessionType? type}) {
    _draft = SessionDraft(
      surahId: set.surahId,
      startVerse: set.startVerse,
      endVerse: set.endVerse,
      type: type ?? _store.laneFor(set),
    );
    notifyListeners();
  }

  /// Starts a draft over the task's whole range (one session covers every
  /// set of the range).
  void startSessionForTask(PlannedTask task) {
    _draft = SessionDraft(
      surahId: task.surahId,
      startVerse: task.startVerse,
      endVerse: task.endVerse,
      type: task.lane,
    );
    notifyListeners();
  }

  // --------------------------------------------------------------- update

  void updateSurah(int surahId) {
    if (_draft == null || !QuranData.isValidSurahId(surahId)) return;
    if (_draft!.surahId == surahId) return;
    final current = _draft!;
    startSession(surahId: surahId);
    _draft = _draft!.copyWith(quality: current.quality, notes: current.notes);
    notifyListeners();
  }

  /// Snaps the range outward to set boundaries.
  void updateRange(int startVerse, int endVerse) {
    if (_draft == null) return;
    final snapped = QuranData.snapRange(_draft!.surahId, startVerse, endVerse);
    _draft = _draft!.copyWith(startVerse: snapped.start, endVerse: snapped.end);
    _draft = _draft!.copyWith(type: suggestedType);
    notifyListeners();
  }

  void updateType(SessionType type) {
    if (_draft == null) return;
    _draft = _draft!.copyWith(type: type);
    notifyListeners();
  }

  void updateQuality(double quality) {
    if (_draft == null) return;
    _draft = _draft!.copyWith(quality: quality.clamp(0.0, 1.0));
    notifyListeners();
  }

  void updateNotes(String notes) {
    if (_draft == null) return;
    _draft = _draft!.copyWith(notes: notes);
    // No notifyListeners: the text field owns this value while typing.
  }

  void clear() {
    _draft = null;
    notifyListeners();
  }

  // ----------------------------------------------------------------- save

  Future<RecordResult?> save() async {
    final d = _draft;
    if (d == null || _isSaving) return null;
    _isSaving = true;
    notifyListeners();
    try {
      final result = await _store.recordSession(
        surahId: d.surahId,
        startVerse: d.startVerse,
        endVerse: d.endVerse,
        type: d.type,
        quality: d.quality,
        notes: d.notes,
      );
      _draft = null;
      return result;
    } catch (e, st) {
      AppLogger.e('Saving session failed', error: e, stackTrace: st);
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
