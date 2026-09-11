import 'package:flutter/foundation.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/utils/arabic_numbers.dart';

enum SearchResultType { surah, verseSet, activity }

/// One search hit. Surah hits open the Surahs tab; set hits open the
/// session modal; activity hits open the activity history.
class SearchResult {
  final SearchResultType type;
  final int surahId;
  final String surahName;
  final int? startVerse;
  final int? endVerse;
  final MemorizationStatus? status;
  final MemorizationSession? session;

  const SearchResult({
    required this.type,
    required this.surahId,
    required this.surahName,
    this.startVerse,
    this.endVerse,
    this.status,
    this.session,
  });

  String get displayText {
    switch (type) {
      case SearchResultType.surah:
        return surahName;
      case SearchResultType.verseSet:
        return '$surahName ${ArabicNumbers.toArabicDigits(startVerse!)}-${ArabicNumbers.toArabicDigits(endVerse!)}';
      case SearchResultType.activity:
        return '${session!.type.label}: $surahName ${ArabicNumbers.toArabicDigits(session!.startVerse)}-${ArabicNumbers.toArabicDigits(session!.endVerse)}';
    }
  }
}

/// Searches surahs, verse sets and the session log; keeps a persisted
/// history of queries.
class SearchProvider extends ChangeNotifier {
  SearchProvider(this._store, {AppRepository? repository})
      : _repository = repository ?? _store.repository {
    _store.addListener(_onStoreChanged);
    _loadHistory();
  }

  static const int maxHistory = 10;
  static const int maxResults = 60;

  final AppStore _store;
  final AppRepository _repository;

  List<String> _history = [];
  List<SearchResult> _results = [];
  String _query = '';

  List<String> get searchHistory => List.unmodifiable(_history);
  List<SearchResult> get searchResults => _results;
  String get currentQuery => _query;
  bool get isLoading => !_store.isLoaded;

  Future<void> _loadHistory() async {
    _history = List.of(await _repository.loadSearchHistory());
    notifyListeners();
  }

  void _onStoreChanged() {
    if (_query.isNotEmpty) _results = _compute(_query);
    notifyListeners();
  }

  void search(String query) {
    _query = query.trim();
    _results = _query.isEmpty ? const [] : _compute(_query);
    notifyListeners();
  }

  /// Records the query in history (call when the user commits a search).
  Future<void> commitQuery(String query) async {
    final q = query.trim();
    if (q.isEmpty) return;
    _history.remove(q);
    _history.insert(0, q);
    if (_history.length > maxHistory) _history = _history.sublist(0, maxHistory);
    await _repository.saveSearchHistory(_history);
    notifyListeners();
  }

  Future<void> removeFromHistory(String query) async {
    _history.remove(query);
    await _repository.saveSearchHistory(_history);
    notifyListeners();
  }

  Future<void> clearSearchHistory() async {
    _history = [];
    await _repository.saveSearchHistory(_history);
    notifyListeners();
  }

  void clearSearch() {
    _query = '';
    _results = const [];
    notifyListeners();
  }

  List<SearchResult> _compute(String query) {
    final q = _normalize(query);
    final results = <SearchResult>[];

    for (final surah in _store.surahs) {
      final nameMatch = _normalize(surah.arabicName).contains(q) ||
          surah.name.toLowerCase().contains(q) ||
          surah.id.toString() == q;
      if (nameMatch) {
        results.add(SearchResult(
          type: SearchResultType.surah,
          surahId: surah.id,
          surahName: surah.arabicName,
        ));
      }
      for (final set in surah.verseSets) {
        final rangeMatch = q.contains('-') && set.rangeText == q;
        final statusMatch = q.length >= 3 && _normalize(set.status.label).contains(q) && set.isStarted;
        if (rangeMatch || statusMatch) {
          results.add(SearchResult(
            type: SearchResultType.verseSet,
            surahId: surah.id,
            surahName: surah.arabicName,
            startVerse: set.startVerse,
            endVerse: set.endVerse,
            status: set.status,
          ));
        }
      }
      if (results.length >= maxResults) break;
    }

    for (final session in _store.recentSessions) {
      final surahName = _store.surahById(session.surahId).arabicName;
      if (_normalize(session.notes).contains(q) ||
          _normalize(session.type.label).contains(q) ||
          (_normalize(surahName).contains(q) && q.length >= 3)) {
        results.add(SearchResult(
          type: SearchResultType.activity,
          surahId: session.surahId,
          surahName: surahName,
          session: session,
        ));
      }
      if (results.length >= maxResults) break;
    }

    return results.take(maxResults).toList();
  }

  /// Lower-cases, strips tashkeel and unifies alef/taa-marbuta variants so
  /// "الفاتحه" finds "الفاتحة".
  static String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp('[ً-ْٰ]'), '')
        .replaceAll(RegExp('[أإآ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAllMapped(
          RegExp('[٠-٩]'),
          (m) => (m[0]!.codeUnitAt(0) - 0x0660).toString(),
        )
        .trim();
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }
}
