import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/models/mistake.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Restoring a backup writes several documents. Whatever happens in between,
/// the app must come back with the old data or the new, never with neither.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 9, 13, 9);

  Future<AppStore> open([AppRepository? repository]) async {
    final store = AppStore(repository: repository ?? AppRepository(), clock: () => now);
    await store.load();
    return store;
  }

  Future<void> record(AppStore store, int surah, int end) => store.recordSession(
      surahId: surah, startVerse: 1, endVerse: end, type: SessionType.newMemorization, quality: 0.8);

  /// A backup by «أحمد» with a session on Al-Baqarah; then a phone where
  /// «ياسين» has one on Al-Fatiha.
  late Map<String, dynamic> backup;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final source = await open();
    await source.setUserName('أحمد');
    await record(source, 2, 9);
    backup = source.exportJson();
    SharedPreferences.setMockInitialValues({});
    final phone = await open();
    await phone.setUserName('ياسين');
    await record(phone, 1, 7);
  });

  void expectWhole(AppStore store, String name, String set) {
    expect(store.loadError, isNull);
    expect(store.user.name, name);
    expect(store.sessions.single.setIds, [set]);
    expect(store.allSets.where((s) => s.isStarted).map((s) => s.id), [set]);
  }

  for (final step in _Step.values) {
    test('the app is killed while writing the ${step.name}: the import is finished at the next start', () async {
      final store = await open(_Stops(step, kill: true));
      unawaited(store.importJson(backup));
      await pumpEventQueue();
      expectWhole(await open(), 'أحمد', '2:1-9');
      expectWhole(await open(), 'أحمد', '2:1-9');
    });

    test('writing the ${step.name} fails: the old data stays', () async {
      final store = await open(_Stops(step, kill: false));
      await expectLater(store.importJson(backup), throwsA(anything));
      expectWhole(store, 'ياسين', '1:1-7');
      expectWhole(await open(), 'ياسين', '1:1-7');
    });
  }

  test('a file that cannot be used changes nothing', () async {
    final store = await open();
    await expectLater(store.importJson({...backup, 'sets': 'x'}), throwsA(isA<ImportFormatException>()));
    expectWhole(await open(), 'ياسين', '1:1-7');
  });

  test('a finished import leaves nothing pending: later sessions are kept', () async {
    final store = await open();
    await store.importJson(backup);
    await record(store, 1, 7);
    final again = await open();
    expect(again.sessions, hasLength(2));
  });
}

enum _Step { user, sets, sessions, mistakes }

/// Storage that stops working once, at [step] of an import.
class _Stops extends AppRepository {
  _Stops(this.step, {required this.kill});
  final _Step step;
  final bool kill;
  bool _done = false;

  Future<bool> _write(_Step at, Future<bool> Function() write) {
    if (at != step || _done) return write();
    _done = true;
    return kill ? Completer<bool>().future : Future.value(false); // e.g. the disk is full
  }

  @override
  Future<bool> saveUser(User user) => _write(_Step.user, () => super.saveUser(user));
  @override
  Future<bool> saveSets(Map<String, VerseSet> sets) => _write(_Step.sets, () => super.saveSets(sets));
  @override
  Future<bool> saveSessions(List<MemorizationSession> sessions) =>
      _write(_Step.sessions, () => super.saveSessions(sessions));
  @override
  Future<bool> saveMistakes(List<Mistake> mistakes) =>
      _write(_Step.mistakes, () => super.saveMistakes(mistakes));
}
