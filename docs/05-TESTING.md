# 5. Testing

## 5.1 Current suite (branch `feat/production-ready`)

```
$ flutter analyze
No issues found!

$ flutter test
00:10 +43: All tests passed!
```

| File | Tests | What it proves |
|------|:-----:|----------------|
| `test/engine/memorization_rules_test.dart` | 12 | First contact, graduation after 3 good reviews, streak reset on failure, neutral band, lapse of a memorized set, recent-lane reviews never schedule, SM-2 first interval = cycle then × EF with the 60-day cap, failure → 1 day and lower EF, EF floor 1.3, due-date fallback, JSON round trip |
| `test/engine/scheduler_test.dart` | 10 | Fresh-install plan, daily target fitting (30 → three sets; 3 → still one), completion of the new lane, day-2 recent review, rolling-window membership and the move to the old lane, done-today old reviews, most-overdue-first ordering, `laneFor`, 7/10-day projection |
| `test/engine/app_store_test.dart` | 15 | Persistence across reload (the regression that motivated the rewrite), range snapping / no double counting, multi-set sessions, session type stored and lanes engine-driven, graduation + Al-Fatiha achievement across days, streak per day and days active, most-reviewed set and weekday pattern, settings drive the plan and persist, daily snapshots, full reset, export → import round trip, foreign-document rejection, legacy migration, stable achievement unlock dates |
| `test/widgets/app_flow_test.dart` | 6 | Onboarding → main; all four tabs at 360×640 without layout exceptions; dark theme on every tab; task card → modal → save completes the plan; Surahs → set → modal → save records `2:11-20`; schedule shows 7 days and the stepper changes the setting |

Test doubles: `SharedPreferences.setMockInitialValues({})` for storage and an injected clock
(`AppStore(clock: () => now)`) for day changes. No network, no platform channels beyond prefs.

## 5.2 How to run

```bash
flutter test                       # everything
flutter test test/engine           # fast, pure Dart
flutter test test/widgets          # UI flows (~10 s)
flutter test --coverage            # writes coverage/lcov.info
```

CI (`.github/workflows/ci.yml`) runs `flutter analyze --fatal-warnings`, `flutter test --coverage`
and `flutter build apk --debug` on every push to `main` and every pull request.

## 5.3 Not covered yet

| Gap | Why it matters | Suggested test |
|-----|----------------|----------------|
| `NotificationService`, `BackupService` | Platform plugins; only exercised on a device | Manual checklist on a phone (below); optionally unit-test `_nextInstance` with an injected clock |
| `SearchProvider`, `SettingsProvider` | Exercised only through widget flows | Unit tests for normalisation (`الفاتحه` → الفاتحة, Arabic digits), history cap, permission-denied path |
| Golden tests | Visual regressions in RTL layouts and dark mode | Goldens for Home, Surahs, Stats, Schedule in both themes at 360×640 |
| Large font scale | Layouts are clamped at 1.3× but not asserted | Widget test with `textScaleFactor: 1.3` |
| Integration on device | Real notifications, share sheet, file picker, external links | `integration_test/` first-week scenario + the manual checklist |

## 5.4 Manual device checklist (before a release)

1. Fresh install → onboarding → name → home shows الفاتحة ١-٧.
2. Record it at 90 % → congratulation + "مهام الغد" preview; Surahs tab shows الفاتحة 0 % memorized, in progress.
3. Change the device date to tomorrow → home shows البقرة ١-١٠ (new) + الفاتحة (recent).
4. Settings → notifications → enable → OS permission prompt → set the time 2 minutes ahead → lock the phone → notification arrives (may drift a few minutes; inexact scheduling).
5. Data → export → share sheet opens, file `kottab-backup-YYYYMMDD.json` is produced.
6. Data → reset → home is empty; Data → import the file → progress is back.
7. Drawer → dark mode → every screen readable; About → project link opens the browser.
8. Kill and relaunch the app → nothing is lost; change the date across midnight while the app is open in background → resume shows the new day's plan.
