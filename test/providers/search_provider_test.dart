import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/search_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late AppStore store;

  Future<SearchProvider> provider() async {
    store = AppStore(repository: AppRepository(), clock: () => now);
    await store.load();
    final p = SearchProvider(store);
    await Future<void>.delayed(Duration.zero); // history loads asynchronously
    return p;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 13, 9);
  });

  List<SearchResult> of(SearchProvider p, SearchResultType type) =>
      p.searchResults.where((r) => r.type == type).toList();

  group('matching', () {
    test('surah names ignore hamza/taa-marbuta spelling and tashkeel', () async {
      final p = await provider();
      for (final q in ['الفاتحة', 'الفاتحه', 'فاتحة', 'الفَاتِحَة', 'Al-Fatihah', 'fatiha']) {
        p.search(q);
        expect(of(p, SearchResultType.surah).map((r) => r.surahId), contains(1), reason: q);
      }
      p.search('البقره');
      expect(of(p, SearchResultType.surah).single.surahName, 'البقرة');
    });

    test('a number, Arabic or Western, is a surah id', () async {
      final p = await provider();
      p.search('٢');
      expect(of(p, SearchResultType.surah).single.surahId, 2);
      p.search('114');
      expect(of(p, SearchResultType.surah).single.surahId, 114);
      p.search('115');
      expect(p.searchResults, isEmpty);
    });

    test('a range like 1-7 lists the verse sets with exactly that range', () async {
      final p = await provider();
      p.search('١-٧');
      final sets = of(p, SearchResultType.verseSet);
      expect(sets, isNotEmpty);
      expect(sets.every((r) => r.startVerse == 1 && r.endVerse == 7), isTrue);
      expect(sets.map((r) => r.surahId), contains(1));
      expect(sets.first.displayText, 'الفاتحة ١-٧');
    });

    test('status words find started sets only', () async {
      final p = await provider();
      p.search('قيد الحفظ');
      expect(p.searchResults, isEmpty, reason: 'nothing started yet');
      await store.recordSession(surahId: 2, startVerse: 1, endVerse: 10, type: SessionType.newMemorization, quality: 0.8);
      // The store change re-runs the current query.
      final hit = of(p, SearchResultType.verseSet).single;
      expect(hit.surahId, 2);
      expect(hit.status, MemorizationStatus.inProgress);
    });

    test('sessions match by notes, lane label and surah name', () async {
      final p = await provider();
      await store.recordSession(
          surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8, notes: 'صعبة قليلاً');
      p.search('صعبة');
      expect(of(p, SearchResultType.activity).single.session!.notes, 'صعبة قليلاً');
      p.search('حفظ جديد');
      expect(of(p, SearchResultType.activity).length, 1);
      p.search('الفاتحة');
      expect(of(p, SearchResultType.activity).single.displayText, 'حفظ جديد: الفاتحة ١-٧');
    });

    test('an empty or blank query clears the results', () async {
      final p = await provider();
      p.search('البقرة');
      expect(p.searchResults, isNotEmpty);
      p.search('   ');
      expect(p.currentQuery, '');
      expect(p.searchResults, isEmpty);
      p.search('البقرة');
      p.clearSearch();
      expect(p.searchResults, isEmpty);
    });

    test('results are capped', () async {
      final p = await provider();
      p.search('ا'); // matches almost every surah
      expect(p.searchResults.length, SearchProvider.maxResults);
    });
  });

  group('history', () {
    test('committed queries are kept newest first, unique, capped at 10 and persisted', () async {
      final p = await provider();
      for (var i = 1; i <= 12; i++) {
        await p.commitQuery('بحث $i');
      }
      await p.commitQuery('بحث 5'); // moves to the front, no duplicate
      await p.commitQuery('   ');
      expect(p.searchHistory.length, SearchProvider.maxHistory);
      expect(p.searchHistory.first, 'بحث 5');
      expect(p.searchHistory.where((q) => q == 'بحث 5').length, 1);
      expect(p.searchHistory, isNot(contains('بحث 1')));

      final reloaded = await provider();
      expect(reloaded.searchHistory, p.searchHistory);
    });

    test('entries can be removed one by one or all at once', () async {
      final p = await provider();
      await p.commitQuery('الفاتحة');
      await p.commitQuery('البقرة');
      await p.removeFromHistory('الفاتحة');
      expect(p.searchHistory, ['البقرة']);
      await p.clearSearchHistory();
      expect(p.searchHistory, isEmpty);
      expect((await provider()).searchHistory, isEmpty);
    });
  });
}
