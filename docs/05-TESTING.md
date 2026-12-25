# 5. Testing

## 5.1 Current suite

```
$ flutter analyze
No issues found!

$ flutter test
00:45 +369: All tests passed!
```

The suite replaces the phone walkthrough the owner ran by hand on 2026-09-12 (install, move the
date forward day by day, screenshot before and after recording): the same days — nine of them since
the rubʿ-aligned sets and the task ranges of the second round (docs/08 § 8.7) — are replayed
through the real screens on every `flutter test`, both as assertions and as images.

| Layer | File | Tests | What it proves |
|-------|------|:-----:|----------------|
| Engine | `test/engine/memorization_rules_test.dart` | 12 | First contact, graduation after 3 good reviews, streak reset, neutral band, lapse, SM-2 intervals/EF/cap, due-date fallback, JSON round trip |
| Engine | `test/engine/scheduler_test.dart` | 24 | Fresh plan, the run closest to the target (one task per surah, at least one set), **memorization days** (off day plans reviews only, a set started manually still shows, projection follows the days, review-only mode), **ḥizb pace** (a quarter exactly to the marker, one task per quarter, measured from the day's first set, next day finishes its rubʿ, window in quarters never split, old tasks stop at the markers), day-2 review, rolling window in whole sets and the move to the old lane, **day-fixed window** (recording order never changes the plan or a lane), a partly recorded task splits into done/pending, done-today old reviews, overdue ordering, contiguous due sets as one task closing at the review-group size, `laneFor`, 7/10-day projection |
| Engine | `test/engine/quran_data_test.dart` | 7 | **The division**: 887 sets cover the Quran contiguously, every rubʿ start opens a set, rubʿ segments split into equal pieces no longer than the set size (Al-Baqarah 1–9/10–17/18–25 …, 100:1-4/5-8/9-11, 73:20 alone), no 1-ayah leftovers; `remapToCurrentSets` keeps current ids, spreads an old 10-ayah set over the sets it overlaps, largest overlap wins, bogus ids dropped |
| Engine | `test/engine/quran_divisions_test.dart` | 4 | 240 rubʿ starts increasing and inside their surahs, juz anchors (2:142, 8:41, 18:75, 27:56, 46:1, 78:1), rubʿ/ḥizb lookups, ayat to the k-th marker |
| Engine | `test/engine/prior_knowledge_test.dart` | 12 | Snapping of answers, the Al-Baqarah 202 + Āl ʿImrān 51 example (starting point, 20-ayah window seed, staggered old lane, SM-2 seed), day-one and day-two plans (seed as one task), **ḥizb pace** (seed and spread counted in quarters), re-run keeps/re-spreads schedules and resets un-marked sets, reach decisions; store: persistence and export, reach prompt once, «repeat first» queue at window pace as one task (no SM-2 advance, projection, waits when skipped, resumes new material), «continue», corrections keep app work, lapsed prior set earned back, achievements rule |
| Store | `test/engine/app_store_test.dart` | 23 | Persistence across reload, range snapping, multi-set sessions, lanes engine-driven, graduation + achievement, streaks/days active, settings drive the plan, pace and quarter window persist, **memorization days persist and are spelled out**, **stored sets of an older division are carried over**, daily snapshots, skipped days recorded as "0 of N" (on load, on resume, before a session after midnight; limited to 14 days), reset, export → import, foreign-document rejection, legacy migration onto the current division, stable unlock dates |
| Providers | `test/providers/settings_provider_test.dart` | 15 | Reminder scheduled/cancelled from stored settings at start-up, the system permission decides what the switch shows, permission denied keeps the toggle off, time change reschedules and persists, achievement toasts obey both toggles, theme/name persist, haptics default/persist/gate, export document + file name, import cancelled / invalid / valid (replaces data, re-syncs reminder), reset restores defaults and keeps onboarding done — with fake notification and backup services |
| Providers | `test/providers/search_provider_test.dart` | 9 | Hamza/taa-marbuta/tashkeel-insensitive surah search, Arabic or Western digits as surah ids, `١-٧` range hits, status words only for started sets, sessions by notes/lane/surah, blank query clears, result cap, history newest-first/unique/capped/persisted, remove and clear |
| Engine | `test/engine/reminders_test.dart` | 14 | Which reminders are held (docs/08 § 8.11), through the real store: finished before or after the time, a part done, a rest day, review only, away for two weeks (each text compared with the plan the app really shows that day), back again, another time, either switch off, plan, prior knowledge, import, reset |
| Platform | `test/providers/notification_service_test.dart` | 14 | The real service and plugin over a small imitation of Android: the repeating reminder of the first builds is cancelled, one dated notification a day that leaves at midnight, weekly at the end, only changes are written, the one on screen is updated or taken down, a moved time, a late one, clock changes, another time zone |
| UI flows | `test/widgets/app_flow_test.dart` | 7 | Onboarding → main; four tabs at 360×640 and at 1.3× text (scrolled to the end) without overflow; dark theme; task card → modal → save; Surahs tab → set → modal; schedule stepper |
| Engine | `test/engine/order_test.dart` | 17 | The order of memorization (docs/08 § 8.13): every order holds each set once and is planned to the end at both paces; muṣḥaf order cuts at the markers as before; reviews do not change; prior knowledge; old, damaged and restored data; a change today, tomorrow, twice, in the middle of a surah |
| Engine | `test/engine/forecast_test.dart` | 15 | The forecast (docs/08 § 8.12) gives for each surah the day the scheduler's own plans reach it (both paces, days off, other orders, a repeat running); review only; rounding; the user's own pace and what does not count in it; milestones; coming back after days away |
| Engine | `test/engine/station_test.dart` | 16 | The station (docs/08 § 8.14): when it comes and when not, kept over a restart, one a day; new material stopped until resumed; a surah repeated whole, each set once, in the days announced; the spaced-repetition step; old and unreadable settings, backups |
| **Integration** | `test/integration/plan_flow_test.dart` | 5 | Finishing a surah through the session sheet, review only and back, closing the station, the switches of the plan page. First run with an order of one's own, the question in the middle of a surah (closed, finish first, leave now), chosen surahs, from a juz; 360×640 at 1.3× |
| **Integration** | `test/integration/walkthrough_test.dart` | 4 | **The nine-day walkthrough through the UI** (§5.3): every morning's plan on screen (task ranges, lanes, colours, subtitles, counters), every recording through the modal as one session per task (done marks, snackbar, graduations, unlocks), the congratulation and tomorrow's preview, streak pill, Al-Fatiha returning purple on day 9, statistics/achievements/Surahs/Stats/Schedule tabs afterwards; a day change re-plans on resume, not before; a relaunch keeps everything (and a raised target reopens the day); a rest day plans reviews only and the schedule tab spells the days out |
| **Integration** | `test/integration/settings_flow_test.dart` | 5 | Dark mode from the drawer (all tabs, survives relaunch), name dialog updates greeting and drawer, reset with confirm/cancel then the app is like new, window stepper changes today's and tomorrow's reviews on screen, search → surah opens the Surahs tab on that surah / set opens the modal / history |
| **Integration** | `test/integration/prior_knowledge_flow_test.dart` | 5 | The onboarding question («لا» keeps Al-Fatiha first); «نعم» → the four wizard steps through the screens (pick, move to «جزئيًا», up to 205 → 202, summary) → day-one plan and recordings (the seed as one task), Surahs tab, relaunch; reaching Āl ʿImrān asks once (the popup names the review-group size) and «راجع أولًا» queues it (relaunch, next day); «تابع» skips; the settings entry reopens pre-filled and a correction applies |
| Engine | `test/engine/dst_test.dart` | 6 | Calendar days across a clock change: streaks, due dates, week projection, «اليوم/غدًا». Only meaningful in a zone that changes its clocks: CI runs `test/engine` again with `TZ=Europe/Rome` and `TZ=Africa/Cairo` and `EXPECT_DST=1` |
| Engine | `test/engine/import_recovery_test.dart` | 10 | Import killed, or refused by the device, while writing the user, the sets, the sessions or the mistakes: afterwards the data is all new or all old; an unusable file changes nothing; nothing stays pending |
| Engine | `test/engine/wording_test.dart` | 3 | Spelling of الانفطار/الانشقاق, count forms (last two digits, dual, genitive) |
| Engine | `test/engine/review_rules_test.dart` | 14 | The rules of docs/08 § 8.8: same-day repeats worth a quarter, SM-2 one step a day; the real daily amount; the first pass over 30 juz in the chosen days, stored, re-spread only when changed; the daily cap: never reached without a break, backlog gone within ten days after 14 off, the plan fixed while recording |
| Engine | `test/engine/day_order_test.dart` | 14 | Recording in any order leaves the day's plan as it was (ḥizb portion, daily cap); prior knowledge confirmed again keeps today's review and a running repeat and a forgotten set, and unmarking gives the earlier progress back; the history agrees with Home after a change, a skipped day, midnight, an import; dates of the badges |
| Engine | `test/engine/quran_text_test.dart` | 6 | The Quran text: checksum of every character, notice, ayah counts, what is shown equals the file, basmalas, letters join back to every word, a glyph for every sign |
| Engine | `test/engine/mistakes_test.dart` | 15 | States day by day, one entry a day, taking back, clock change; parts and replaced words; restart, backup, damaged document, unknown kinds; plan untouched; suggestions and names for every letter of the Quran |
| UI | `test/widgets/prior_wizard_test.dart` | 7 | A missing amount is asked for, one-set surahs, Back through the wizard and onboarding, every surah name in full at 1× and 1.3×, first-pass length |
| UI | `test/widgets/art_test.dart` | 1 | Every picture named in `Art` exists and every file in `assets/art` is used |
| Platform | `test/widgets/notification_icon_test.dart` | 1 | The notification drawable exists and is kept by the shrinker |
| Platform | `test/widgets/launcher_icon_test.dart` | 5 | At every density the drawing stays inside the part of the launcher icon every phone shows |
| **Integration** | `test/integration/unreadable_data_test.dart` | 11 | A truncated document (each kind), one damaged set, storage that does not open: the error screen, untouched originals, the kept copy; retry, import, share, continue |
| **Integration** | `test/integration/everyday_flows_test.dart` | 15 | Wizard search in Arabic digits and without hamza, search history after a reset, name and pace in onboarding, 320×568 and 360×640 with the keyboard open, split screen |
| **Integration** | `test/integration/mistakes_flow_test.dart` | 7 | Real taps on the drawn words: word, letter with two mistakes, replaced word, forgotten part, whole ayah, free text; followed over days until corrected and deleted; covered text; ignoring the feature changes nothing; the longest ayah and word at 1.3×, light and dark; TalkBack labels |
| **Integration** | `test/integration/notification_permission_test.dart` | 2 | The system question comes once, at the end of onboarding; after a refusal the settings show off + banner and follow the system when the user returns |
| UI | `test/widgets/verse_set_card_test.dart` | 1 | The longest card of the Surahs tab is not cut off on a small phone at 1.3× |
| Accessibility | `test/widgets/contrast_test.dart` | 8 | Palette (`ink`, `fill`, greys) and every label on every screen, light and dark: 4.5:1 for text, 3:1 for icons |
| Accessibility | `test/widgets/custom_switch_test.dart` | 3 | The settings switch: name, on/off and disabled state for TalkBack, 48 px touch height |
| UI | `test/widgets/rtl_arrows_test.dart` | 2 | Row chevrons and wizard arrows point the right way |
| UI | `test/widgets/fab_overlap_test.dart` | 5 | The + button hides while scrolling down and never covers a day ring, five sizes and text scales |
| **Golden** | `test/golden/walkthrough_golden_test.dart` | 1 (19 images) | The phone screenshots, generated: the home screen every morning and evening of the nine days, full page, at the phone's 1.25× font size, plus the modal for the first old review |
| **Golden** | `test/golden/plan_golden_test.dart` | 9 (33 images) | The plan page, the order and its question, the station, new material stopped, the forecasts, back after days away: light, dark and 1.3× |
| **Golden** | `test/golden/screens_golden_test.dart` | 15 (67 images) | Every screen at 360×640: the four tabs, the modal (top and bottom, pre-filled with a two-set task), the drawer — light and dark; the four tabs as full pages at 1.3× (the schedule tab with the weekday toggles); home when the day is done; onboarding (tutorial, name, pace in both units with the memorization days, prior-knowledge question); the four wizard steps; settings, appearance, notifications, data; achievements, activity history, week detail; search (empty, results); help, FAQ, about; the nine pages of recitation mistakes, light, dark and 1.3× |

Test doubles: `SharedPreferences.setMockInitialValues({})` for storage, an injected clock
(`AppStore(clock: () => now)`) for day changes, subclassed `NotificationService` / `BackupService`
fakes (`test/support/fake_*.dart`; `AppHarness.notifications`/`.backup`/`.repository` plug them into the app). Lifecycle changes are sent through the real `flutter/lifecycle`
channel. No network, no platform channels beyond prefs.

### Real fonts in every test

`test/flutter_test_config.dart` loads the bundled Cairo/Amiri families and the Material icon font
before each test file, so text is shaped and measured as on a device instead of with the "Ahem"
placeholder squares `flutter test` uses by default. Cairo's tall line metrics are what decide
whether a layout overflows; the 11 px overflow of the Help screen cards was invisible with Ahem
and appeared as soon as the real font was used.

## 5.2 How to run

```bash
flutter test                           # everything, ~45 s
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
Ubuntu, and the goldens in a separate, informational Windows job that uploads failure diffs
and the new images (`golden-new`): review them, then copy them into `test/golden/goldens/`.

## 5.3 The walkthrough (`test/support/walkthrough.dart`)

Default settings (10 new ayat a day, 20-ayah review group, 5-day cycle, every day a memorization
day), install on Sunday 2026-09-13, name "ياسين", every task recorded at the modal's default 80 %.
Odd days come back from the background (`AppLifecycleState.resumed`), even days cold-start the app
from storage. Al-Baqarah's first rubʿ is cut into 1–9, 10–17 and 18–25, so the 20-ayah window holds
three sets (the crossing set is included) and shows them as one task; a set therefore gets three
recent reviews and graduates inside the window.

| Day | Date | New | Recent (one task per range) | Old | Notes |
|:---:|------|-----|-----------------------------|-----|-------|
| 1 | Sun 13 | 1:1-7 | — | — | `first_session` unlocks; tomorrow preview: 2:1-9 new, 1:1-7 recent |
| 2 | Mon 14 | 2:1-9 | 1:1-7 | — | |
| 3 | Tue 15 | 2:10-17 | 1:1-7, 2:1-9 | — | window at the start of the day: 16 ayat |
| 4 | Wed 16 | 2:18-25 | 1:1-7, 2:1-17 | — | recording the new set first keeps both reviews; Al-Fatiha's third good review → memorized, `fatiha` unlocks |
| 5 | Thu 17 | 2:26-34 | 2:1-25 | — | Al-Fatiha left the window; 2:1-9 graduates |
| 6 | Fri 18 | 2:35-43 | 2:10-34 | — | 2:10-17 graduates |
| 7 | Sat 19 | 2:44-51 | 2:18-43 | — | `streak_7` unlocks on the first session; 2:18-25 graduates |
| 8 | Sun 20 | 2:52-59 | 2:26-51 | — | 2:26-34 graduates |
| 9 | Mon 21 | 2:60-67 | 2:35-59 | **1:1-7** | due 5 days after its day-4 review, on time (purple); next old review 26 Sept; 2:35-43 graduates |
| 10 | Tue 22 | 2:68-74 | 2:44-67 | 2:1-9 | shown in day 9's tomorrow preview |

After day 9: 50 ayat memorized (Al-Fatiha + Al-Baqarah 1–43), 24 in progress, 20 sessions
(11 reviews), streak 9, 9 active days.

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

Second on-device round (2026-09-12, docs/08 § 8.7): the inverted arrows, the 10 + 10 split of the
review group and the ḥizb portion overshooting the marker were all found on the phone, not by the
suite — the goldens faithfully showed what the code did. The re-derived walkthrough (§ 5.3) and the
new scheduler/division tests now pin the corrected behaviour.

Release-blocker round (2026-12-22): streaks and «غدًا» off by one around clock changes, data
overwritten after a failed load, import that could lose everything, permission never requested,
contrast, reversed arrows, unlabelled switch, + button over today's ring. Each has a test above that
failed before its fix. The goldens showed four of these all along: they pin what is drawn, not
whether it is right.

## 5.5 Not covered yet

| Gap | Why it matters | Suggested test |
|-----|----------------|----------------|
| What Android does with the scheduled reminders, `BackupService` file I/O | Platform; only exercised on a device | Manual checklist (below) |
| `LoadErrorScreen` golden | Added on Linux, where goldens cannot be made | Add `screens/load_error` on Windows |
| Real device run | Notifications, share sheet, file picker, external links, real font rendering | `integration_test/` on a phone (the harness is reusable) + the manual checklist |

## 5.6 Manual device checklist (before a release)

Only what the suite cannot reach: plugins and the OS.

1. Fresh install → onboarding → name → the system asks for notifications (Android 13+) → home shows الفاتحة ١-٧ (layout as in `screens/home.png`).
2. Settings → notifications: the switch matches the answer; block the app in the system settings and return → off, with a banner. Allow → set the time 2 minutes ahead → lock the phone → notification arrives and says what is left (may drift a few minutes; inexact scheduling). Record the last task → it leaves the screen. Finish the day before the time → none comes.
3. Data → export → share sheet opens, file `kottab-backup-YYYYMMDD.json` is produced.
4. Data → import the file → progress is back (validation and replacement are tested; the picker is not).
5. Help → "تواصل معنا" and About → project link open the browser.
6. Open the ayat of a session: mark words and letters with the thumb, compare the drawing of a few pages with a printed muṣḥaf.
7. Kill and relaunch the app → nothing is lost; change the date across midnight while the app is in the background → resume shows the new day's plan (tested; confirm once on the OS).
