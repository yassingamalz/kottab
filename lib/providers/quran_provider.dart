import 'package:flutter/foundation.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/memorization_rules.dart';

/// Surah list state for the Surahs tab (data comes from [AppStore]).
class QuranProvider extends ChangeNotifier {
  QuranProvider(this._store) {
    _store.addListener(notifyListeners);
  }

  final AppStore _store;
  int? _expandedSurahId;

  List<Surah> get surahs => _store.surahs;

  bool get isLoading => !_store.isLoaded;

  int? get expandedSurahId => _expandedSurahId;

  int get reviewsToGraduate => MemorizationRules.reviewsToGraduate;

  void toggleSurahExpanded(int surahId) {
    _expandedSurahId = _expandedSurahId == surahId ? null : surahId;
    notifyListeners();
  }

  void expandSurah(int surahId) {
    if (_expandedSurahId == surahId) return;
    _expandedSurahId = surahId;
    notifyListeners();
  }

  @override
  void dispose() {
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
