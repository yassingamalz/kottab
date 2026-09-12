# 7. Architecture (current)

**State as of 2026-09-11, branch `feat/production-ready`.** This document describes the app as it
is *now*; documents 03 and 06 record the state it was rebuilt from.

## 7.1 Product decisions (agreed 2026-09-11)

| Question | Decision |
|----------|----------|
| Daily review scheduling | **Rolling window + SM-2.** New material fills the daily ayat target in mushaf order; everything inside the rolling window of the last *N* memorized ayat is reviewed **every day**; sets that leave the window come due on SM-2 dates whose base interval is the "old-review cycle" and which grow with good quality and shrink on failure. |
| When is a set "memorized"? | **Three consecutive good reviews** (≥ 70 %). A review < 50 % resets the count; a memorized set that scores < 50 % lapses back to *in progress*. |
| Progression through the Quran | **Mushaf order only** for the automatic plan (الفاتحة → البقرة …). Any set can still be recorded manually from the Surahs tab and enters the review cycle. |
| Recording a session | **Range snaps to verse-set boundaries**; one session may cover several whole sets and every covered set is updated. The engine suggests the lane (new / recent / old); the label stays editable and is stored on the session. |

Fixed constants (deliberately not user settings): good = 0.7, fail = 0.5, reviews to graduate = 3,
SM-2 minimum EF = 1.3, maximum interval = 60 days. Quality is chosen in 10 % steps.

## 7.2 Layers

```
lib/
├── data/
│   ├── quran_data.dart        114 surahs, Hafs ayah counts, fixed verse-set division (798 sets), range snapping
│   ├── quran_divisions.dart   240 rubʿ al-ḥizb starts (Tanzil metadata, CC-BY): juz/ḥizb/rubʿ lookups
│   └── app_repository.dart    SharedPreferences JSON documents, legacy migration, export/import document
├── models/                    VerseSet (state, `priorKnowledge` marker), MemorizationSession (log), AppSettings
│                              (pace unit, haptics), PriorKnowledge, User + DailyProgress, DailyPlan/PlannedTask,
│                              Statistics (derived), Achievement, SessionType
├── services/
│   ├── memorization_rules.dart  pure state transitions for one set (graduation streak, lapse, SM-2)
│   ├── scheduler.dart           pure planning: window, three lanes, pace target, repeat queue, 7-day projection
│   ├── prior_knowledge_service.dart  wizard answers → set state (known sets, window seed, staggered old lane)
│   ├── statistics_service.dart  totals, streaks, days active, weekday pattern from the session log
│   ├── achievement_service.dart 13 rule-based achievements with stable unlock dates
│   ├── notification_service.dart daily reminder + achievement toasts (flutter_local_notifications)
│   └── backup_service.dart      share-sheet export, file-picker import
├── providers/
│   ├── app_store.dart         single source of truth: loads the snapshot, records sessions, recomputes
│   │                          derived state, saves, notifies; refreshIfDayChanged() on app resume
│   └── *_provider.dart        thin ChangeNotifiers over the store per screen concern
├── screens/ + widgets/        Arabic/RTL Material 3 UI, theme-aware via KottabColors, lane styles
└── config/                    AppColors/KottabColors, AppTheme (bundled Cairo), lane_styles, ErrorHandler
```

Data flow: **UI → provider → `AppStore.recordSession()` → `MemorizationRules` per covered set →
append `MemorizationSession` → recompute (`Scheduler`, `StatisticsService`, `AchievementService`) →
`AppRepository.save*` → `notifyListeners()` → every provider re-notifies → screens rebuild.**
Screens never trigger refreshes; the only manual refresh is the day-change check on resume, which
also closes the days that went by without a session (their plans are rebuilt exactly, since no
session changed a set since then) — the schedule itself never loses a task across skipped days: new
material simply resumes, window sets stay in the window, old reviews become overdue and stay listed.

## 7.3 Engine rules (from `memorization_rules.dart` and `scheduler.dart`)

**First contact with a set** (any lane): status → `inProgress`, `startedAt = now`, streak 0. The set
joins the rolling window.

**Every later session:** quality ≥ 0.7 → `successStreak + 1`; quality < 0.5 → streak 0 (and a
memorized set lapses to `inProgress`); 0.5–0.69 → no change. Streak reaching 3 → `memorized`.

**SM-2** advances only when the set is *outside* the window (an old-lane review):
`grade = round(q × 5)`; success (q ≥ 0.5): interval = cycle on the first repetition, else
`ceil(interval × EF)`, capped at 60 days; failure: interval = 1 day, repetitions reset;
`EF' = EF + 0.1 − (5 − g)(0.08 + 0.02(5 − g))`, floor 1.3; `nextReviewAt = today + interval`.

**Window** = started sets sorted newest first by `startedAt`, accumulated while the running total of
ayat is below `reviewWindowVerses` (the set that crosses the limit is included).

**A day's plan is fixed at the start of the day** (`Scheduler.windowSetIdsAt`): the window used for
*today* is computed over sets started **before** today, so a set started today is today's *new*
material and only pushes older sets out of the window from tomorrow. Consequently the order in which
today's tasks are recorded never changes the plan — recording the new set first neither drops a
planned recent review nor relabels it as an old (purple) one — and `laneFor` / `recordSession` use the
same day-based lane as the cards on screen (found on-device 2026-09-12, fixed the same day).

**Today's plan**
- *New*: sets started today (done) + next not-started sets in mushaf order while they fit in the
  day's target (at least one when nothing was started today). The target is `dailyVerseTarget` ayat,
  or — with the ḥizb pace (`paceUnit = rub`) — the ayat from the day's first new set to the
  `rubPerDay`-th rubʿ marker (`QuranDivisions.versesToRubEnd`), filled with whole sets including the
  one that crosses the marker. While a prior-knowledge repeat queue is active the new lane pauses.
- *Recent*: window sets not started today; done when `lastReviewAt` is today.
- *Old*: started sets outside the window whose due date (`nextReviewAt`, or last session + cycle
  when never scheduled) is today or earlier, most overdue first; sets reviewed today as old stay
  listed as done. Queued repeat sets are excluded.

**Prior knowledge** (`PriorKnowledgeService.apply`, run by the wizard in onboarding or from
الإعدادات → ما أحفظه بالفعل): a known set (whole sets only — the entered ayah snaps down) becomes
`memorized` with the `priorKnowledge` marker, streak 3 and an SM-2 seed of repetition 1 / 30 days
(its first old review jumps to the 60-day cap). The starting point is the first unknown set in
mushaf order; the known tail before it, up to `reviewWindowVerses` ayat, is seeded into the window
(started "yesterday", newest closest to the start) so day one repeats it as recent reviews; every
other prior set gets a `nextReviewAt` spread from tomorrow at the review-window pace. Correcting
the answers keeps future schedules, re-spreads overdue ones and resets un-marked prior sets to *not
started*. When the new lane first plans a set of a surah with prior sets, the home tab asks once
(«راجع ما أحفظه أولًا» / «تابع الحفظ الجديد»); the repeat answer queues the surah's prior sets as
recent reviews, `reviewWindowVerses` ayat a day (`Scheduler.repeatChunk`), pauses new material, and
the queue is pruned on each day change. A lapsed prior set that graduates again in the app loses the
marker. Memorization achievements ignore prior sets; three badges recognise them.

**Week projection**: day 0 is the real plan; days 1–6 simulate every task being completed at good
quality and re-plan.

## 7.4 Storage (SharedPreferences, JSON per document)

| Key | Content |
|-----|---------|
| `kottab.v1.user` | `User`: id, name, createdAt, `dailyProgress[]` snapshots (tasksDone/tasksTotal/versesCovered per day); a day skipped after the last activity gets a `0/N` snapshot on the next day change (`AppStore._recordMissedDays`, last 14 days), so the weekly summary counts its planned tasks |
| `kottab.v1.settings` | `AppSettings`: dailyVerseTarget, paceUnit (`ayat` \| `rub`), rubPerDay, reviewWindowVerses, oldReviewCycleDays, themeMode, notification toggles, reminder time, hapticsEnabled |
| `kottab.v1.sets` | map id → `VerseSet` JSON, **started sets only** (`prior: true` on prior-knowledge sets) |
| `kottab.v1.prior_knowledge` | `PriorKnowledge`: surah → last known ayah, updatedAt, reach decisions per surah, repeat queue + queuedAt |
| `kottab.v1.sessions` | append-only `MemorizationSession[]`, capped at 5 000 |
| `kottab.v1.achievements` | id → unlock date |
| `kottab.v1.search_history` | last 10 queries |
| `app_initialized` | onboarding done (legacy key kept) |

Legacy pre-1.0 keys (`user_data`, `memorized_sets`, `in_progress_sets`, `progress_*`,
`statistics_data`) are migrated once on first load and deleted: memorized → memorized, in-progress →
in progress with a proportional streak, settings mapped; sessions cannot be reconstructed.

Backup document: `{app: "kottab", format: 1, exportedAt, user, settings, sets, sessions, achievements,
priorKnowledge}` (older backups without `priorKnowledge` import as "none"). Import validates
`app`/`format`, replaces everything, and re-syncs the reminder.

## 7.5 Platform

- Android: `com.yassingamalz.kottab`, label كتّاب, min/target SDK from Flutter, Java/Kotlin 17,
  Kotlin Gradle plugin 2.1.0, core-library desugaring, minify + shrink in release, ProGuard keeps for
  flutter_local_notifications, adaptive launcher icons, `POST_NOTIFICATIONS` / boot receivers,
  `https` query for url_launcher. Release signing reads `android/key.properties` (git-ignored);
  without it release builds use the debug key.
- Notifications: daily reminder uses `inexactAllowWhileIdle` (no exact-alarm permission; delivery
  may drift a few minutes on Android 12+). Permission is requested when the master toggle is turned on.
- Fonts: Cairo 400–700 and Amiri bundled; no network access anywhere in the app.
- Haptics: Flutter's `HapticFeedback` through `Haptics` (selection ticks, save impact, double tap
  on milestones, heavy tap before destructive confirms), gated by `hapticsEnabled`.
- Muṣḥaf divisions: Tanzil.net metadata (CC-BY), credited in «عن التطبيق».
- iOS/web/desktop: folders are Flutter scaffolds only; untested (see open items).

## 7.6 Build, test, release

```bash
flutter pub get
flutter analyze            # 0 issues expected
flutter test               # 120 tests (engine, providers, UI flows, walkthrough, goldens) — see 05
flutter test --update-goldens test/golden   # after an intended UI change (same OS: Windows)
flutter build apk --debug
```

Windows note (this developer machine): the JDK's internal pipe fails when the user's home path has a
space and Gradle then needs the OS trust store for downloads. Set once per shell:

```bash
set JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\Windows\Temp -Djavax.net.ssl.trustStoreType=WINDOWS-ROOT
```

Release: `keytool -genkey -v -keystore android/app/upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`,
create `android/key.properties` (`storeFile=upload.jks`, `storePassword`, `keyAlias=upload`, `keyPassword`),
bump `version:` in `pubspec.yaml`, then `flutter build appbundle`.

## 7.7 Open items

See [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md) § "Still open" for the maintained list.
