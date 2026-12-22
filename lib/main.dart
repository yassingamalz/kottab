import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:kottab/config/app_theme.dart';
import 'package:kottab/config/launch/error_handler.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/quran_provider.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/providers/search_provider.dart';
import 'package:kottab/providers/session_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/onboarding_screen.dart';
import 'package:kottab/services/notification_service.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorHandler.install();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final store = AppStore();
  await store.load();
  final onboardingDone = await store.repository.isOnboardingDone();

  runApp(KottabApp(store: store, showOnboarding: !onboardingDone));
}

/// Root widget. [store] must already be loaded.
class KottabApp extends StatefulWidget {
  final AppStore store;
  final bool showOnboarding;

  /// Replaced in tests.
  final NotificationService? notifications;

  const KottabApp({super.key, required this.store, this.showOnboarding = false, this.notifications});

  @override
  State<KottabApp> createState() => _KottabAppState();
}

class _KottabAppState extends State<KottabApp> with WidgetsBindingObserver {
  late final SettingsProvider _settings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _settings = SettingsProvider(widget.store, notifications: widget.notifications);
    WidgetsBinding.instance.addPostFrameCallback((_) => _settings.initNotifications());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    widget.store.refreshIfDayChanged();
    _settings.initNotifications().then((_) => _settings.refreshPermission());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AppStore>.value(value: widget.store),
        ChangeNotifierProvider<SettingsProvider>.value(value: _settings),
        ChangeNotifierProvider(create: (_) => QuranProvider(widget.store)),
        ChangeNotifierProvider(create: (_) => SessionProvider(widget.store)),
        ChangeNotifierProvider(create: (_) => ScheduleProvider(widget.store)),
        ChangeNotifierProvider(create: (_) => StatisticsProvider(widget.store)),
        ChangeNotifierProvider(create: (_) => SearchProvider(widget.store)),
      ],
      child: Consumer<SettingsProvider>(
        builder: (context, settings, _) {
          final brightness = switch (settings.themeMode) {
            ThemeMode.dark => Brightness.dark,
            ThemeMode.light => Brightness.light,
            ThemeMode.system => MediaQuery.platformBrightnessOf(context),
          };
          SystemChrome.setSystemUIOverlayStyle(
            brightness == Brightness.dark
                ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent)
                : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
          );
          return MaterialApp(
            title: 'كتّاب',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settings.themeMode,
            locale: const Locale('ar', 'SA'),
            supportedLocales: const [Locale('ar', 'SA')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: widget.showOnboarding ? const OnboardingScreen() : const MainScreen(),
            // Honour the system font size, within a range the layouts can take.
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.3,
              child: child ?? const SizedBox.shrink(),
            ),
          );
        },
      ),
    );
  }
}
