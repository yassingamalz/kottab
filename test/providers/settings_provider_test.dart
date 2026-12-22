import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/services/backup_service.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_notifications.dart';

/// Stands in for the share sheet and the file picker.
class FakeBackup extends BackupService {
  const FakeBackup(this.picked, {this.shared = true});

  final Map<String, dynamic>? picked;
  final bool shared;

  static final List<Map<String, dynamic>> exported = [];
  static final List<String> exportedNames = [];

  @override
  Future<bool> exportToShareSheet(Map<String, dynamic> document, DateTime now) async {
    exported.add(document);
    exportedNames.add(fileNameFor(now));
    return shared;
  }

  @override
  Future<Map<String, dynamic>?> pickBackupDocument() async => picked;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late AppStore store;
  late FakeNotifications notifications;

  Future<SettingsProvider> provider({Map<String, dynamic>? picked, bool shared = true}) async {
    store = AppStore(repository: AppRepository(), clock: () => now);
    await store.load();
    notifications = FakeNotifications();
    return SettingsProvider(store, notifications: notifications, backup: FakeBackup(picked, shared: shared));
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 9, 13, 9);
    FakeBackup.exported.clear();
    FakeBackup.exportedNames.clear();
  });

  group('notifications', () {
    test('start-up aligns the OS schedule with the stored settings (reminder on by default)', () async {
      final p = await provider();
      await p.initNotifications();
      expect(notifications.calls, ['init', 'schedule 20:00']);
    });

    test('start-up cancels the reminder when it is off', () async {
      await (await provider()).setReminderEnabled(false);
      final p = await provider(); // relaunch
      await p.initNotifications();
      expect(notifications.calls, ['init', 'cancel']);
    });

    test('a denied permission keeps the master toggle off', () async {
      final p = await provider();
      await p.setNotificationsEnabled(false);
      expect(notifications.calls.last, 'cancel');
      notifications.permissionGranted = false;
      expect(await p.setNotificationsEnabled(true), isFalse);
      expect(p.notificationsEnabled, isFalse);
      expect(notifications.calls.last, 'permission');
      notifications.permissionGranted = true;
      expect(await p.setNotificationsEnabled(true), isTrue);
      expect(p.notificationsEnabled, isTrue);
      expect(notifications.calls.last, 'schedule 20:00');
    });

    test('the switch shows what the system allows, not only what was asked for', () async {
      final p = await provider();
      notifications.permissionGranted = false; // Android 13+, never asked
      await p.initNotifications();
      expect(p.notificationsBlocked, isTrue);
      expect(p.notificationsEnabled, isFalse);

      // Allowed later from the system settings, back to the app.
      notifications.permissionGranted = true;
      await p.refreshPermission();
      expect(p.notificationsBlocked, isFalse);
      expect(p.notificationsEnabled, isTrue);

      // Turned off in the app: off, but not blocked.
      await p.setNotificationsEnabled(false);
      expect(p.notificationsEnabled, isFalse);
      expect(p.notificationsBlocked, isFalse);
    });

    test('the first permission request waits for the plugin and respects the setting', () async {
      final p = await provider();
      await p.askPermission();
      expect(notifications.calls, ['init', 'schedule 20:00', 'permission']);
      await p.setNotificationsEnabled(false);
      notifications.calls.clear();
      await p.askPermission();
      expect(notifications.calls, isEmpty);
    });

    test('changing the time reschedules and persists', () async {
      final p = await provider();
      await p.setReminderTime(const TimeOfDay(hour: 6, minute: 30));
      expect(notifications.calls.last, 'schedule 6:30');
      final again = await provider();
      expect(again.reminderTime, const TimeOfDay(hour: 6, minute: 30));
    });

    test('achievement toasts follow both toggles', () async {
      final p = await provider();
      await p.notifyAchievement('البداية', 'x');
      expect(notifications.calls, ['toast البداية']);
      await p.setAchievementNotificationsEnabled(false);
      await p.notifyAchievement('الفاتحة', 'x');
      expect(notifications.calls.where((c) => c.startsWith('toast')).length, 1);
      await p.setAchievementNotificationsEnabled(true);
      await p.setNotificationsEnabled(false);
      await p.notifyAchievement('الفاتحة', 'x');
      expect(notifications.calls.where((c) => c.startsWith('toast')).length, 1);
    });
  });

  group('appearance and profile', () {
    test('theme and name persist across a relaunch', () async {
      final p = await provider();
      await p.setThemeMode(ThemeMode.dark);
      await p.setUserName('  ياسين ');
      final again = await provider();
      expect(again.themeMode, ThemeMode.dark);
      expect(again.user.name, 'ياسين');
    });

    test('haptics are on by default, and turning them off persists and gates the helper', () async {
      final p = await provider();
      expect(p.hapticsEnabled, isTrue);
      expect(Haptics.enabled, isTrue);
      await p.setHapticsEnabled(false);
      expect(Haptics.enabled, isFalse);
      final again = await provider();
      expect(again.hapticsEnabled, isFalse);
      expect(Haptics.enabled, isFalse);
      await again.setHapticsEnabled(true);
      expect(Haptics.enabled, isTrue);
    });
  });

  group('data', () {
    test('export hands a dated kottab document to the share sheet', () async {
      final p = await provider();
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
      expect(await p.exportData(), isTrue);
      expect(FakeBackup.exportedNames, ['kottab-backup-20260913.json']);
      final doc = FakeBackup.exported.single;
      expect(doc['app'], 'kottab');
      expect(doc['format'], AppRepository.exportFormatVersion);
      expect((doc['sessions'] as List).length, 1);
      expect(doc['exportedAt'], now.toIso8601String());
    });

    test('export reports failure when the share sheet is unavailable', () async {
      final p = await provider(shared: false);
      expect(await p.exportData(), isFalse);
    });

    test('import: cancelled picker changes nothing', () async {
      final p = await provider(picked: null);
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
      expect(await p.importData(), ImportOutcome.cancelled);
      expect(store.sessions.length, 1);
    });

    test('import: a foreign file is rejected with a message and nothing is lost', () async {
      final p = await provider(picked: {'hello': 'world'});
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
      expect(await p.importData(), ImportOutcome.invalid);
      expect(p.lastImportError, isNotEmpty);
      expect(store.sessions.length, 1);
    });

    test('import: a backup replaces the data and re-syncs the reminder', () async {
      // Make a backup on one "phone" …
      final source = await provider();
      await store.recordSession(surahId: 2, startVerse: 1, endVerse: 9, type: SessionType.newMemorization, quality: 0.9);
      await source.setReminderTime(const TimeOfDay(hour: 5, minute: 0));
      await source.setUserName('أحمد');
      await source.exportData();
      final backup = FakeBackup.exported.single;

      // … and restore it on a fresh one.
      SharedPreferences.setMockInitialValues({});
      final target = await provider(picked: backup);
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.5);
      expect(await target.importData(), ImportOutcome.imported);
      expect(store.user.name, 'أحمد');
      expect(store.sessions.single.setIds, ['2:1-9']);
      expect(store.setById('1:1-7').isStarted, isFalse, reason: 'the pre-import session is gone');
      expect(target.reminderTime, const TimeOfDay(hour: 5, minute: 0));
      expect(notifications.calls.last, 'schedule 5:00');
      final relaunched = await provider();
      expect(relaunched.user.name, 'أحمد');
    });

    test('reset wipes progress and settings and restores the default reminder', () async {
      final p = await provider();
      await store.repository.setOnboardingDone(true);
      await store.recordSession(surahId: 1, startVerse: 1, endVerse: 7, type: SessionType.newMemorization, quality: 0.8);
      await p.setReminderTime(const TimeOfDay(hour: 5, minute: 0));
      await p.setThemeMode(ThemeMode.dark);
      await p.resetAllData();
      expect(store.isFirstTime, isTrue);
      expect(p.themeMode, ThemeMode.light);
      expect(p.reminderTime, const TimeOfDay(hour: 20, minute: 0));
      expect(notifications.calls.last, 'schedule 20:00');
      expect(await store.repository.isOnboardingDone(), isTrue, reason: 'onboarding is not shown again');
    });
  });
}
