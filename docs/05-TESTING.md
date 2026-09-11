# 5. Testing

## 5.1 What is tested today

**Nothing.**

| Item | State |
|------|-------|
| Test files | 1 — `test/widget_test.dart` |
| Content | The unmodified Flutter *counter app* template: pumps `const MyApp()`, expects to find `'0'`, taps `Icons.add`, expects `'1'` |
| Does it compile? | **No.** The app's root widget is `KottabApp`; `MyApp` does not exist → `creation_with_non_type` |
| Unit tests for models / SM-2 maths | none |
| Unit tests for `MemorizationService` | none |
| Provider tests | none |
| Widget / golden tests | none |
| Integration tests (`integration_test/`) | none |
| CI | none (no `.github/workflows`) |
| Mocks / fakes / test helpers | none |
| Test dependencies | only `flutter_test` (no `mockito`, `mocktail`, `shared_preferences` in-memory setup, etc.) |

### Actual run (2026-09-11, Flutter 3.29.1)

```
$ flutter test
test/widget_test.dart:16:35: Error: Couldn't find constructor 'MyApp'.
    await tester.pumpWidget(const MyApp());
                                  ^^^^^
Failed to load "test/widget_test.dart": Compilation failed
00:00 +0 -1: Some tests failed.
```

```
$ flutter analyze
error - The name 'MyApp' isn't a class - test\widget_test.dart:16:35 - creation_with_non_type
1 error, 68 warnings, 275 infos (all warnings/infos are in lib/)
```

### How the app was validated instead

Manual runs on a device/emulator during the 4-day sprint (a debug APK from 2025-05-16 is in
`build/`). The ~90 "Fix …" commits are the record of that manual QA: overflow errors, dropdown
assertion errors, stale UI after saving a session, wrong progress rings, "task overload" in the
schedule. There is no written test plan or checklist.

The consequence is visible in [03-CURRENT-STATE.md §3.6](03-CURRENT-STATE.md): the biggest defect
(SM-2 state never persisted) is invisible in a single manual session and would have been caught by
one unit test that saves a review and reloads the set.

## 5.2 Recommended test plan (for the roadmap in [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md))

### Step 0 — unblock

Replace `test/widget_test.dart` with a smoke test that actually matches the app:

```dart
testWidgets('app boots to onboarding or main screen', (tester) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(const KottabApp());
  await tester.pumpAndSettle();
  expect(find.byType(MaterialApp), findsOneWidget);
});
```

Add `shared_preferences` mock values in `setUp` for every test that touches storage
(`SharedPreferences.setMockInitialValues({})`).

### Step 1 — unit tests for the pure logic (highest value, no Flutter needed)

`test/models/verse_set_test.dart`
- `calculateNextEasinessFactor`: q=1.0 → EF+0.1; q=0.6 (=grade 3) → EF−0.14; floor at 1.3.
- `addReview` sequence on a fresh set with q=0.8 — **current behaviour** (verified 2026-09-11): interval 3 → 1 → 6 → 15, rep 0 → 1 → 2 → 3. **Intended SM-2**: 1 → 6 → 15. Write the test for the intended sequence; it documents defect #17 until fixed.
- Failed review: q ≤ 0.49 (grade < 3) resets rep to 0 and interval to 1; q = 0.5 already counts as a pass (rounds to 3).
- Status thresholds: q≥0.95 → memorized; 0.7≤q<0.95 (or any prior history) → inProgress; first review q<0.7 → notStarted. Add a test asserting that a set reviewed successfully N times (e.g. rep ≥ 3, average ≥ 0.8) becomes memorized — currently fails, documents defect #17.
- `toJson`/`fromJson` round-trip preserves all SM-2 fields.

`test/data/quran_data_test.dart`
- 114 surahs; verse counts sum to 6,236.
- `generateDefaultSets` for every surah: sets are contiguous, start at 1, end at `verseCount`, never cross the boundary; total = 798.
- Set size rule: ≤10 → whole surah; ≤50 → 5; else 10.

`test/models/user_model_test.dart`
- `updateTodayProgress`: two sessions on the same day increment streak **once** (currently fails — documents defect #10).
- Streak resets after a skipped day; `weeklyProgress` returns ≤7 entries.

### Step 2 — service tests with in-memory prefs

`test/services/memorization_service_test.dart`
- **Persistence regression test (the one that would have caught defect #1):** record a session with q=0.8 on `1:1-7`, call `getSurahWithProgress(1)`, assert `reviewHistory.length == 1`, `lastReviewDate == today`, and that `interval` / `easinessFactor` / `nextReviewDate` equal what `addReview` returned (today: rep 0, interval 3, next = today+3) — i.e. that nothing was reset to defaults.
- `generateTodayPlan()` on a fresh install → exactly one new set (`1:1-7`), no reviews.
- After memorizing Al-Fatiha and advancing the clock (inject a `clock`/`now()` provider) → Al-Fatiha appears in `recent` on day 2 and in `old` after rep ≥ 3; next new set is `2:1-10`.
- `refreshStatistics()` totals = memorized verses + rounded partial credit.
- `clearAllData()` leaves no `progress_*` keys.
- Settings: changing `dailyVerseTarget` changes the number of new sets returned (currently fails — documents defect #4).

### Step 3 — provider tests

- `SessionProvider.startNewSession(surahId: 2)` before Al-Fatiha is memorized → session is forced to surah 1.
- `SessionProvider.updateSessionVerseRange(1, 999)` on surah 1 → clamped to 1-7.
- `ScheduleProvider.weekSchedule` has 7 entries, first `isToday`, and no day has more than the configured maximum.
- `SettingsProvider.setThemeMode(dark)` persists `'dark'`.

### Step 4 — widget tests

- `AddSessionModal`: dropdowns never contain duplicate values (regression for the May-14 assertion errors); save button calls the provider.
- `SurahCard` expand/collapse; `VerseSetCard` shows the right status chip.
- `HeroSection` ring values reflect provider data; no overflow at 360×640 and with `textScaleFactor 1.3`.
- Golden tests for Home, Surahs, Stats, Schedule in light and dark.

### Step 5 — integration test

`integration_test/first_week_test.dart`: onboarding → record Al-Fatiha with quality ممتاز →
congratulation card → next day (mock clock) → البقرة ١-١٠ appears as new and الفاتحة as review →
record both → stats show 17 / 6236 and streak 2.

### Tooling to add

```yaml
dev_dependencies:
  flutter_test: { sdk: flutter }
  mocktail: ^1.0.0        # or mockito
  clock: ^1.1.1            # injectable time for schedule tests
  integration_test: { sdk: flutter }
```

Plus a `.github/workflows/ci.yml` running `flutter pub get`, `flutter analyze --fatal-warnings`,
`flutter test --coverage`, and `flutter build apk --debug`.
