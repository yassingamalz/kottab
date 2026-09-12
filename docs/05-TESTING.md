# 5. Testing

## 5.1 Current suite

```
$ flutter analyze
No issues found!

$ flutter test
00:52 +120: All tests passed!
```

The suite replaces the phone walkthrough the owner ran by hand on 2026-09-12 (install, move the
date forward day by day, screenshot before and after recording): the same eight days are now
replayed through the real screens on every `flutter test`, both as assertions and as images.

| Layer | File | Tests | What it proves |
|-------|------|:-----:|----------------|
| Engine | `test/engine/memorization_rules_test.dart` | 12 | First contact, graduation after 3 good reviews, streak reset, neutral band, lapse, SM-2 intervals/EF/cap, due-date fallback, JSON round trip |
| Engine | `test/engine/scheduler_test.dart` | 17 | Fresh plan, daily target fitting, day-2 review, rolling window and the move to the old lane, **day-fixed window** (recording order never changes the plan or a lane), done-today old reviews, overdue ordering, `laneFor`, 7/10-day projection, **ḥizb pace** (quarter to the marker with the crossing set, measured from the day's first set, next day finishes its rubʿ, whole ḥizb) |
| Engine | `test/engine/quran_divisions_test.dart` | 4 | 240 rubʿ starts increasing and inside their surahs, juz anchors (2:142, 8:41, 18:75, 27:56, 46:1, 78:1), rubʿ/ḥizb lookups, ayat to the k-th marker |
| Engine | `test/engine/prior_knowledge_test.dart` | 11 | Snapping of answers, the Al-Baqarah 200 + Āl ʿImrān 50 example (starting point, window seeds, staggered old lane, SM-2 seed), day-one and day-two plans, re-run keeps/re-spreads schedules and resets un-marked sets, reach decisions; store: persistence and export, reach prompt once, «repeat first» queue at window pace (no SM-2 advance, projection, waits when skipped, resumes new material), «continue», corrections keep app work, lapsed prior set earned back, achievements rule |
| Store | `test/engine/app_store_test.dart` | 21 | Persistence across reload, range snapping, multi-set sessions, lanes engine-driven, graduation + achievement, streaks/days active, settings drive the plan, pace persists, daily snapshots, skipped days recorded as "0 of N" (on load, on resume, before a session after midnight; limited to 14 days), reset, export → import, foreign-document rejection, legacy migration, stable unlock dates |
| Providers | `test/providers/settings_provider_test.dart` | 13 | Reminder scheduled/cancelled from stored settings at start-up, permission denied keeps the toggle off, time change reschedules and persists, achievement toasts obey both toggles, theme/name persist, haptics default/persist/gate, export document + file name, import cancelled / invalid / valid (replaces data, re-syncs reminder), reset restores defaults and keeps onboarding done — with fake notification and backup services |
| Providers | `test/providers/search_provider_test.dart` | 9 | Hamza/taa-marbuta/tashkeel-insensitive surah search, Arabic or Western digits as surah ids, `١-٧` range hits, status words only for started sets, sessions by notes/lane/surah, blank query clears, result cap, history newest-first/unique/capped/persisted, remove and clear |
| UI flows | `test/widgets/app_flow_test.dart` | 7 | Onboarding → main; four tabs at 360×640 and at 1.3× text (scrolled to the end) without overflow; dark theme; task card → modal → save; Surahs tab → set → modal; schedule stepper |
| **Integration** | `test/integration/walkthrough_test.dart` | 3 | **The eight-day walkthrough through the UI** (§5.3): every morning's plan on screen (ids, lanes, colours, subtitles, counters), every recording through the modal (done marks, snackbar, unlocks), the congratulation and tomorrow's preview, streak pill, Al-Fatiha returning purple on day 8 and graduating, statistics/achievements/Surahs/Stats/Schedule tabs afterwards; a day change re-plans on resume, not before; a relaunch keeps everything (and a raised target reopens the day) |
| **Integration** | `test/integration/settings_flow_test.dart` | 5 | Dark mode from the drawer (all tabs, survives relaunch), name dialog updates greeting and drawer, reset with confirm/cancel then the app is like new, window stepper changes today's and tomorrow's reviews on screen, search → surah opens the Surahs tab on that surah / set opens the modal / history |
| **Integration** | `test/integration/prior_knowledge_flow_test.dart` | 5 | The onboarding question («لا» keeps Al-Fatiha first); «نعم» → the four wizard steps through the screens (pick, move to «جزئيًا», up to 205 → 200, summary) → day-one plan and recordings, Surahs tab, relaunch; reaching Āl ʿImrān asks once and «راجع أولًا» queues it (relaunch, next day); «تابع» skips; the settings entry reopens pre-filled and a correction applies |
| **Golden** | `test/golden/walkthrough_golden_test.dart` | 1 (17 images) | The phone screenshots, generated: the home screen every morning and evening of the eight days, full page, at the phone's 1.25× font size, plus the modal for the first old review |
| **Golden** | `test/golden/screens_golden_test.dart` | 12 (41 images) | Every screen at 360×640: the four tabs, the modal (top and bottom), the drawer — light and dark; the four tabs as full pages at 1.3×; home when the day is done; onboarding (tutorial, name, pace in both units, prior-knowledge question); the four wizard steps; settings, appearance, notifications, data; achievements, activity history, week detail; search (empty, results); help, FAQ, about |

Test doubles: `SharedPreferences.setMockInitialValues({})` for storage, an injected clock
(`AppStore(clock: () => now)`) for day changes, subclassed `NotificationService` / `BackupService`
fakes for the provider tests. Lifecycle changes are sent through the real `flutter/lifecycle`
channel. No network, no platform channels beyond prefs.

### Real fonts in every test

`test/flutter_test_config.dart` loads the bundled Cairo/Amiri families and the Material icon font
before each test file, so text is shaped and measured as on a device instead of with the "Ahem"
placeholder squares `flutter test` uses by default. Cairo's tall line metrics are what decide
whether a layout overflows; the 11 px overflow of the Help screen cards was invisible with Ahem
and appeared as soon as the real font was used.

## 5.2 How to run

```bash
flutter test                           # everything, ~25 s
flutter test test/engine test/providers # pure Dart, ~2 s
flutter test test/integration          # the walkthrough and the settings flows
flutter test --tags golden             # pixel comparisons only
flutter test --exclude-tags golden     # what CI runs on Linux
flutter test --update-goldens test/golden   # regenerate after an intended UI change
flutter test --coverage                # writes coverage/lcov.info
```

Goldens live in `test/golden/goldens/**.png` (≈2.8 MB). A failed comparison writes
`test/golden/failures/<name>_masterImage.png`, `_testImage.png`, `_isolatedDiff.png` and
`_maskedDiff.png` (git-ignored) — open the diff to see what moved. Text rasterisation differs
between operating systems, so **generate and compare goldens on the same OS** (Windows for this
project). CI (`.github/workflows/ci.yml`) runs analyze + all non-golden tests + the debug APK on
Ubuntu, and the goldens in a separate, informational Windows job that uploads failure diffs.

## 5.3 The walkthrough (`test/support/walkthrough.dart`)

Default settings (10 new ayat/day, 20-ayah window, 5-day cycle), install on Sunday 2026-09-13,
name "ياسين", every task recorded at the modal's default 80 %. Odd days come back from the
background (`AppLifecycleState.resumed`), even days cold-start the app from storage.

| Day | Date | New | Recent | Old | Notes |
|:---:|------|-----|--------|-----|-------|
| 1 | Sun 13 | 1:1-7 | — | — | `first_session` unlocks; tomorrow preview: 2:1-10 new, 1:1-7 recent |
| 2 | Mon 14 | 2:1-10 | 1:1-7 | — | |
| 3 | Tue 15 | 2:11-20 | 1:1-7, 2:1-10 | — | window at the start of the day: 17 ayat |
| 4 | Wed 16 | 2:21-30 | 2:1-10, 2:11-20 | — | Al-Fatiha left the window; recording the new set first keeps both reviews |
| 5 | Thu 17 | 2:31-40 | 2:11-20, 2:21-30 | — | |
| 6 | Fri 18 | 2:41-50 | 2:21-30, 2:31-40 | — | |
| 7 | Sat 19 | 2:51-60 | 2:31-40, 2:41-50 | — | `streak_7` unlocks on the first session |
| 8 | Sun 20 | 2:61-70 | 2:41-50, 2:51-60 | **1:1-7** | due 5 days after its day-3 review; third good review → memorized, `fatiha` unlocks; next old review 25 Sept |
| 9 | Mon 21 | 2:71-80 | 2:51-60, 2:61-70 | 2:1-10 | shown in day 8's tomorrow preview |

After day 8: 7 ayat memorized, 70 in progress, 22 sessions (14 reviews), streak 8, 8 active days.

The driver (`test/support/app_harness.dart`) launches `KottabApp` on a prefs mock, taps cards,
saves the modal, moves the clock, resumes or relaunches, scrolls lazy lists to the end and collects
framework errors per step. `Walkthrough.fastForward(day)` builds the same state through the store
in milliseconds for tests that only need it (goldens, settings flows).

## 5.4 Found by the suite (fixed on 2026-09-12)

| Found by | Defect | Fix |
|----------|--------|-----|
| Help golden, real fonts | Help cards in a fixed-aspect grid overflowed by 11 px (stripes on the phone) | Two content-sized card rows (`IntrinsicHeight`) |
| Walkthrough golden at 1.25× | "مراجعة بعيدة" truncated to "مراجعة بع…" in the modal's lane chip | Label wraps to two lines; chips share the row height |
| Name-dialog flow | `TextEditingController` disposed while the dialog was still animating out (assertion in debug builds) | The dialog owns its controller |
| Search flow | Tapping a surah result closed search but did not switch tabs (`findAncestorStateOfType` from a sibling route) | `MainScreen` awaits the search route's result and navigates |
| Search flow | Surahs far down the list (e.g. يس) were expanded but never scrolled to — the lazy row was not built yet | Jump near the row first, then align it |
| Goldens (determinism) | "آخر جلسة"/"المراجعة القادمة"/"آخر نشاط" used the wall clock instead of the app clock | `now` passed from the store |

## 5.5 Not covered yet

| Gap | Why it matters | Suggested test |
|-----|----------------|----------------|
| `NotificationService` internals, `BackupService` file I/O | Platform plugins; only exercised on a device | Manual checklist (below); optionally unit-test `_nextInstance` with an injected clock |
| Real device run | Notifications, share sheet, file picker, external links, real font rendering | `integration_test/` on a phone (the harness is reusable) + the manual checklist |
| Goldens on Linux CI | Rasteriser differences | Confirm the Windows CI job matches; otherwise keep goldens local |

## 5.6 Manual device checklist (before a release)

Only what the suite cannot reach: plugins and the OS.

1. Fresh install → onboarding → name → home shows الفاتحة ١-٧ (layout as in `screens/home.png`).
2. Settings → notifications → enable → OS permission prompt → set the time 2 minutes ahead → lock the phone → notification arrives (may drift a few minutes; inexact scheduling).
3. Data → export → share sheet opens, file `kottab-backup-YYYYMMDD.json` is produced.
4. Data → import the file → progress is back (validation and replacement are tested; the picker is not).
5. Help → "تواصل معنا" and About → project link open the browser.
6. Kill and relaunch the app → nothing is lost; change the date across midnight while the app is in the background → resume shows the new day's plan (tested; confirm once on the OS).
