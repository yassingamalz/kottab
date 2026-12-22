import 'package:flutter/material.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/models/user_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/backup_service.dart';
import 'package:kottab/services/notification_service.dart';

/// Outcome of an import attempt, for the UI.
enum ImportOutcome { imported, cancelled, invalid }

/// Appearance, notifications, profile and data management.
class SettingsProvider extends ChangeNotifier {
  SettingsProvider(
    this._store, {
    NotificationService? notifications,
    BackupService? backup,
  })  : _notifications = notifications ?? NotificationService(),
        _backup = backup ?? const BackupService() {
    _store.addListener(notifyListeners);
  }

  final AppStore _store;
  final NotificationService _notifications;
  final BackupService _backup;

  String? _lastImportError;
  String? get lastImportError => _lastImportError;

  bool get isLoading => !_store.isLoaded;
  AppSettings get settings => _store.settings;
  User get user => _store.user;

  ThemeMode get themeMode => settings.themeMode;

  /// What the user gets: the setting is on and the system allows it.
  bool get notificationsEnabled => settings.notificationsEnabled && !notificationsBlocked;

  /// The system keeps this app's notifications back.
  bool get notificationsBlocked => notificationsAvailable && !_permitted;
  bool _permitted = true;

  bool get reminderEnabled => settings.reminderEnabled;
  bool get achievementNotificationsEnabled =>
      settings.achievementNotificationsEnabled;
  TimeOfDay get reminderTime => settings.reminderTime;
  bool get notificationsAvailable => _notifications.isAvailable;

  /// Initialises the notification plugin and aligns the OS schedule with
  /// the stored settings. Call once after the store has loaded.
  Future<void> initNotifications() => _ready ??= _init();
  Future<void>? _ready;

  Future<void> _init() async {
    await _notifications.init();
    await refreshPermission();
    await _syncReminder();
  }

  /// Re-reads the system permission, which can change outside the app.
  Future<void> refreshPermission() async => _setPermitted(await _notifications.hasPermission());

  void _setPermitted(bool permitted) {
    if (permitted == _permitted || _disposed) return;
    _permitted = permitted;
    notifyListeners();
  }

  /// The system question, for the end of onboarding: reminders are on by
  /// default, and Android 13+ shows none until the user agrees.
  Future<void> askPermission() async {
    await initNotifications();
    if (!settings.notificationsEnabled) return;
    _setPermitted(await _notifications.requestPermission());
  }

  Future<void> _syncReminder() async {
    if (settings.notificationsEnabled && settings.reminderEnabled) {
      await _notifications.scheduleDailyReminder(settings.reminderTime);
    } else {
      await _notifications.cancelDailyReminder();
    }
  }

  Future<void> notifyAchievement(String title, String description) async {
    if (!settings.notificationsEnabled || !settings.achievementNotificationsEnabled) {
      return;
    }
    await _notifications.showAchievement(title, description);
  }

  // ------------------------------------------------------------ appearance

  Future<void> setThemeMode(ThemeMode mode) =>
      _store.updateSettings((s) => s.copyWith(themeMode: mode));

  bool get hapticsEnabled => settings.hapticsEnabled;

  Future<void> setHapticsEnabled(bool enabled) =>
      _store.updateSettings((s) => s.copyWith(hapticsEnabled: enabled));

  // ---------------------------------------------------------- notifications

  /// Returns false when the OS denied permission (the toggle stays off).
  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notifications.requestPermission();
      _setPermitted(granted);
      if (!granted) return false;
    }
    await _store.updateSettings((s) => s.copyWith(notificationsEnabled: enabled));
    await _syncReminder();
    return true;
  }

  Future<void> setReminderEnabled(bool enabled) async {
    await _store.updateSettings((s) => s.copyWith(reminderEnabled: enabled));
    await _syncReminder();
  }

  Future<void> setAchievementNotificationsEnabled(bool enabled) =>
      _store.updateSettings((s) => s.copyWith(achievementNotificationsEnabled: enabled));

  Future<void> setReminderTime(TimeOfDay time) async {
    await _store.updateSettings((s) => s.copyWith(reminderTime: time));
    await _syncReminder();
  }

  // --------------------------------------------------------------- profile

  Future<void> setUserName(String name) => _store.setUserName(name);

  // ------------------------------------------------------------------ data

  Future<void> resetAllData() async {
    await _store.resetAll();
    await _syncReminder();
  }

  /// Opens the system share sheet with a backup file.
  Future<bool> exportData() =>
      _backup.exportToShareSheet(_store.exportJson(), _store.now);

  /// Shares the kept copies of damaged documents, as they were found.
  Future<bool> shareUnreadableData() => _backup.shareDocument(
        {'app': 'kottab-unreadable', 'documents': _store.unreadableCopies},
        fileName: 'kottab-unreadable.json',
        subject: 'بيانات تالفة من كتّاب',
      );

  /// Picks a backup file and replaces all data with it.
  Future<ImportOutcome> importData() async {
    _lastImportError = null;
    try {
      final document = await _backup.pickBackupDocument();
      if (document == null) return ImportOutcome.cancelled;
      await _store.importJson(document);
      await _syncReminder();
      return ImportOutcome.imported;
    } on ImportFormatException catch (e) {
      _lastImportError = e.message;
      notifyListeners();
      return ImportOutcome.invalid;
    } catch (e) {
      _lastImportError = 'تعذّر الاستيراد: $e';
      notifyListeners();
      return ImportOutcome.invalid;
    }
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _store.removeListener(notifyListeners);
    super.dispose();
  }
}
