# Kottab (كُتّاب) — project context for Claude

Read this before touching anything; it replaces re-exploring the repo. Everything here was
verified against the code on 2026-12-25 (plan page, forecast, order, station). Deep references, in this
order: `docs/07-ARCHITECTURE.md` (design), `docs/05-TESTING.md` (test guide),
`docs/04-WHAT-IS-MISSING.md` § "Still open" (backlog), `docs/08-NEXT-FEATURES.md` (feature specs and
their decisions: § 8.1–8.5 prior knowledge / ḥizb pace / haptics, § 8.7 the four fixes of the second
round, § 8.11–8.14 reminder, forecast, order, station). `docs/03` and `docs/06` are the historical audit of the May-2025 build — do not read them
unless asked about the old code.

## What it is

Arabic-only (`ar_SA`, RTL), offline, privacy-first **Android** Quran-memorization *planner*
(ayat are shown as text only to mark mistakes; no muṣḥaf pages, no audio, no accounts, no network). Flutter 3.29.1 / Dart 3.7.0
(`C:\dev\flutter`), Provider, SharedPreferences JSON documents. `com.yassingamalz.kottab`,
launcher label كتّاب, `version: 1.0.0+1`. Fonts bundled: Cairo (UI), Amiri (Quranic).
Repo: github.com/yassingamalz/kottab, MIT. iOS/web/desktop folders are untouched scaffolds.

The Quran (114 surahs, 6 236 ayat, Hafs count) is split into **887 fixed verse sets**
(`QuranData`: each surah is cut at the rubʿ al-ḥizb starts inside it, then every piece is split into
equal parts no longer than the surah's set size — whole surah when ≤ 10 ayat, 5 when ≤ 50, else 10;
id `"surah:start-end"`, e.g. Al-Baqarah `2:1-9`, `2:10-17`, `2:18-25` | `2:26-34`, `2:35-43` | …).
A rubʿ is always a union of whole sets. Every day has three lanes (`SessionType`):
`newMemorization` حفظ جديد (green) · `recentReview` مراجعة قريبة (blue) · `oldReview`
مراجعة بعيدة (purple). The plan's unit is a **task** (`PlannedTask`): a continuous range of
contiguous sets of one surah in one lane (e.g. `2:1-25`), recorded as one session.

## Commands

```bash
flutter pub get
flutter analyze                         # must stay at 0 issues (CI uses --fatal-warnings)
flutter test                            # 369 tests incl. 119 golden images, ~75 s (verified 2026-12-25)
flutter test test/engine test/providers # pure Dart, seconds
flutter test --exclude-tags golden      # what Linux CI runs
flutter test --tags golden              # pixel comparisons only (Windows only, see below)
flutter test --update-goldens test/golden   # ONLY after an intended UI change, on Windows
flutter build apk --debug               # owner builds; see Gradle note under Gotchas
```

CI: `.github/workflows/ci.yml` — Ubuntu job (analyze, non-golden tests, `test/engine` again under `TZ=Europe/Rome` and `Africa/Cairo`, debug APK) + informational
Windows golden job that uploads `test/**/failures/` and the new images (`golden-new`); it draws like the owner's PC.

## Repo map (`lib/`, ~11.6k lines; `test/`, ~3.1k)

```
main.dart                      ErrorHandler.install → AppStore().load() → KottabApp (MultiProvider,
                               clamps text scale 0.85–1.3, refreshIfDayChanged() on resume)
data/quran_data.dart           114 surahs + rubʿ-aligned set division; setsForSurah, allSets, findSet,
                               setsInRange, snapRange, remapToCurrentSets (old ids → current sets)
data/quran_divisions.dart      240 rubʿ al-ḥizb starts (Tanzil, CC-BY); rubStartsIn, rubOf/hizbOf/juzOf,
                               versesToRubEnd
data/quran_text.dart           the Tanzil text (assets/quran, never edit), words and letters
data/app_repository.dart       SharedPreferences docs, legacy migration, export/import document
models/                        VerseSet (full per-set state), MemorizationSession (append-only log),
                               AppSettings (+PaceUnit, memorizationDays, reviewWindowRubs), DailyPlan/PlannedTask
                               (sets → range: id/surahId/startVerse/endVerse), PriorKnowledge (+ReachDecision),
                               MemorizationOrder (§ 8.13),
                               Mistake (MistakeSpot, MistakeKind, MistakeState),
                               User/DailyProgress, Statistics, Achievement, Surah, SessionType
services/memorization_rules.dart  pure per-set transitions: first contact, graduation streak, lapse, SM-2
services/scheduler.dart           pure planning: window (ayat/quarters), memorization days, three lanes,
                                  task grouping, repeat queue, 7-day projection
services/prior_knowledge_service.dart  snapDown, known sets, apply(), repeatQueueFor, reconcileDecisions
services/mistake_wording.dart      titles of mistakes, letter names, suggested kinds per letter
services/statistics_service.dart  totals, streaks (from distinct session days), weekday pattern
services/achievement_service.dart 13 achievements (10 app-work ones that ignore prior sets + 3 "past" badges), stable unlock dates
services/forecast_service.dart, milestones.dart  pure: when it would be finished, what was completed (§ 8.12)
services/reminder_planner.dart     pure: which days get a reminder and its text (docs/08 § 8.11)
services/notification_service.dart flutter_local_notifications: dated reminders (inexact), weekly after 14 days, toasts
services/backup_service.dart      share_plus export, file_picker import
providers/app_store.dart       SINGLE SOURCE OF TRUTH (see Data flow); every other provider is a thin
                               ChangeNotifier over it: quran (expanded surah), session (modal draft),
                               schedule (settings steppers, reach prompt), settings, statistics, search
screens/                       load_error_screen (replaces the app while `AppStore.loadError` is set), main_screen (4 tabs in IndexedStack + FAB + search), home, surahs, stats,
                               schedule, search, settings/*, help/*, onboarding, prior_knowledge/wizard,
                               achievements, activity_detail, weekly_detail,
                               plan/* (plan_screen = «خطة الحفظ», order_screen),
                               mistakes/* (recitation, earlier_mistakes, weak_spots)
widgets/                       plan/* (forecast_card, station_sheet + PausedCard, surah_picker, plan_widgets),
                               mistakes/* (passage, mistake_sheet, mistake_parts), home/* (hero, today_focus→TaskCard, weekly, timeline, achievements,
                               reach_prompt→ReachPromptHost), sessions/* (add_session_modal),
                               schedule/* (day_schedule, pace_settings, settings_item: SettingsItem /
                               SettingsChoice / SettingsWeekdays), surahs/*, stats/*, shared/* (ForwardChevron …)
config/                        app_colors (AppColors, KottabColors, LaneColors), app_theme (Cairo),
                               lane_styles (SessionTypeStyle.color/art), launch/error_handler
utils/                         arabic_numbers, date_formatter, haptics, app_logger
test/support/                  app_harness.dart, walkthrough.dart, golden.dart, fonts.dart
test/flutter_test_config.dart  loads real Cairo/Amiri/Material-icon fonts before every test file
```

## Data flow (never bypass it)

UI → provider → `AppStore.recordSession()` (a task card records its whole range) →
`Scheduler.laneFor()` decides the lane per covered set (the user's label is stored on the session
but the engine uses the plan's lane) →
`MemorizationRules.applySession()` per set → session appended → `_recomputeDerived()`
(`Scheduler.buildPlan/buildWeek`, `StatisticsService`, `AchievementService`) → `repository.save*` →
`notifyListeners()` → providers re-notify → screens rebuild. Screens never trigger refreshes; the
only manual refresh is `refreshIfDayChanged()` on resume (also runs before a session recorded
after midnight). `AppStore(clock: () => now)` is the injected clock — widgets must take `now`
from the store, never `DateTime.now()` (goldens are deterministic).

## Engine rules (fixed constants — not settings)

| Constant | Value |
|---|---|
| good / fail quality | ≥ 0.70 counts toward graduation · < 0.50 resets streak, lapses a memorized set, resets SM-2 · 0.50–0.69 neutral |
| graduation | 3 consecutive good reviews → `memorized`; only the first session of a day counts 1, further good ones 1/4 (`repeatCount`) |
| SM-2 | advances on old-lane reviews and on repeats outside the window (`Scheduler.advancesSpacing`), one step a day: first interval = `oldReviewCycleDays`, then `ceil(interval × EF)`, cap 60 days; fail → 1 day, reps 0; EF floor 1.3, initial 2.5 |
| defaults | 10 ayat/day (1–30) or 1 rubʿ/day (1–4) · memorization days = every day · window 20 ayat (5–50) or 1 rubʿ (1–4) · cycle 5 days (1–30) · reminder 20:00 · light theme · haptics on |

- **Window** = started sets newest-first by `startedAt`: ayat pace — accumulated while total <
  `reviewWindowVerses` (the crossing set is included; with ~8-ayah sets the default 20 holds three
  sets, so a set gets three recent reviews and graduates inside the window); ḥizb pace — every
  started set of the `reviewWindowRubs` most recently started quarters.
- **Memorization days** (`memorizationDays`, weekday set): the new lane plans only on those days; a
  set started manually on another day still shows as that day's done new task; reviews every day;
  empty = review only. Pace label: «١٠ آيات يوميًا» / «١٠ آيات في ٥ أيام أسبوعيًا» / «مراجعة فقط، بلا حفظ جديد».
- **Tasks are ranges** (`Scheduler.group`): contiguous sets, one surah, one lane, same done state →
  one `PlannedTask` («البقرة ١-٢٥»); ḥizb pace: never across a rubʿ; old lane, ayat pace: closes at
  `reviewWindowVerses`. Old-task due date = earliest set. A partly recorded task shows as done part +
  pending rest. Never split a task in the UI — the modal range stays editable for that.
- **Day-fixed plan** (`Scheduler.windowSetIdsAt`): today's window is computed over sets started
  *before* today. A set started today is *new* all day and joins the window tomorrow, so recording
  order never changes the plan or a lane colour. Found on the phone 2026-09-12; keep it.
- **Order** (`settings.newOrder`, docs/08 § 8.13): the new lane walks `order.on(day).apply(allSets)`, not muṣḥaf order;
  a change made after recording new material starts tomorrow, or after the surah in progress. Ayat inside a surah always go forward.
- **New material stopped** (`settings.newPaused`, § 8.14): no new lane until the user resumes. `repeatQueue` serves any
  surah, from `repeatQueuedAt` on. `pendingStation` = a surah just finished, announced once by `ReachPromptHost`.
- **Forecast** (§ 8.12): `ForecastService.byPlan` replays the scheduler's portions; a change of how the new lane is cut must
  be made there too (`forecast_test.dart` compares the two day by day).
- **Lanes today**: new = started-today (done) + on a memorization day the day's portion: ayat pace
  → the run of not-started sets whose total is **closest** to `dailyVerseTarget` (ties → fewer, at
  least one when nothing was started today; «١٠ آيات» ≈ 8–9 a day in Al-Baqarah); recent = window
  sets (done when `lastReviewAt` is today); old = started sets outside the window whose due date
  (`nextReviewAt`, else last session + cycle) ≤ today, most overdue first, plus those reviewed today
  as old.
- **Ḥizb pace** (`PaceUnit.rub`): the portion = every not-started set that ends before the
  `rubPerDay`-th rubʿ marker after the portion start (`nextNewSetsToMarker`) — exactly to the marker,
  known sets in between skipped. The start is the first set not started *this morning* (mushaf order):
  recording the portion in another order, or a later surah, does not move it.
- **Daily cap** (`Scheduler.oldReviewCap`): old reviews beyond it wait for the next days
  (`DailyPlan.deferredVerses`); a normal day never reaches it. Must not read anything a recording changes: a
  set reviewed today keeps this morning's place in the queue (`VerseSet.dueBeforeReview`).
- **Real amount**: `Scheduler.realDailyVerses` under the ayat stepper, because sets are never split.
- **Week projection**: day 0 real; days 1–6 simulate every task done at quality 0.8.
- **Skipped days**: on day change `_recordMissedDays` writes `0/N` snapshots (last 14 days) so the
  weekly summary keeps the planned tasks; the schedule never loses a task.
- **Session ranges snap outward to set boundaries**; one session may cover several whole sets.

### Prior knowledge (docs/08 § 8.1, engine in `PriorKnowledgeService`)
- Wizard answers = `surahId → last known ayah`, snapped **down** to a set boundary (Baqarah 205 → 200).
- Known sets → `memorized` with `priorKnowledge: true`, streak 3, SM-2 rep 1 / interval 30 (so the
  first old review jumps to the 60-day cap). Sets the app already graduated are left alone.
- Starting point = first not-known set in mushaf order. One review group before it
  (`reviewWindowVerses` ayat / `reviewWindowRubs` quarters) is seeded into the window (started
  "yesterday"); every other prior set is spread over the old lane from tomorrow, one review group a
  day (`_ReviewGroups` counter in the service), or over `priorKnowledge.firstPassDays` chosen in the wizard.
- Un-marking a prior set in the settings wizard → back to its progress before it was marked
  (`VerseSet.beforePrior`), else not started (sessions stay). Confirming again touches only surahs whose
  answer changed: a set forgotten since then stays forgotten.
  A lapsed prior set that is re-earned in the app loses the `priorKnowledge` flag.
- **Reach prompt** (`AppStore.pendingReachPrompt`, `ReachPromptHost` on Home): when the new lane
  reaches a surah with prior sets and no decision, ask once. `repeatFirst` → `repeatQueue` of that
  surah's prior sets, served as *recent* reviews in window-sized chunks while the new lane pauses;
  `continueNew` → skip. The starting surah is never asked (`ReachDecision.windowSeed`);
  `reconcileDecisions` re-asks surahs whose range changed. `repeatChunk` serves one review group a
  day (ayat or quarters).
- Achievements (decision Q3): the 10 memorization badges count only sets earned in the app
  (`memorizedSurahIds`/`appVerses` exclude `priorKnowledge`); three badges recognise prior knowledge —
  `prior_start` «بداية من رصيد», `juz_5_any` «خمسة أجزاء», `juz_15_any` «نصف القرآن»
  (`AchievementService.completeJuzCount`, any source). Prior memorized sets show the chip «محفوظ مسبقًا».

### Recitation mistakes (docs/07 § 7.8)
- Place (ayah / word / letter / part) + kind; one entry a day (happened or correct); 3 correct days close it, a
  relapse reopens it. Saved at once, independent of the session. They never touch plan, quality or graduation.
- `MistakeKind` names are stored: never rename. The text file is verbatim with a checksum test: never edit it.

## Storage (SharedPreferences, one JSON string per key)

`kottab.v1.user` (User + dailyProgress snapshots) · `kottab.v1.settings` (incl. `memorizationDays`
list, `reviewWindowRubs`) · `kottab.v1.sets` (started sets only, id → VerseSet; ids of an older
division are remapped onto the overlapping current sets on load — `QuranData.remapToCurrentSets`,
also for backups and the legacy lists) · `kottab.v1.sessions` (cap 5 000) · `kottab.v1.achievements`
(id → unlock date) · `kottab.v1.prior_knowledge` (`{version, updatedAt, surahs, reachDecisions,
repeatQueue, repeatQueuedAt}`) · `kottab.v1.mistakes` (`{version, text, items}`) · `kottab.v1.search_history` · `app_initialized` (onboarding, legacy
name kept) · `kottab.v1.pending_import` (a backup being restored; the next load finishes it) ·
`kottab.unreadable.<key>` (copies of damaged documents). A damaged document is never read as empty:
`load` throws `UnreadableDataException` and `LoadErrorScreen` lets the user decide (docs/07 § 7.4). Legacy pre-1.0 keys are migrated once and deleted. Backup document:
`{app:"kottab", format:1, exportedAt, user, settings, sets, sessions, achievements, priorKnowledge, mistakes}`;
import validates `app`/`format` and replaces everything (`AppRepository.replaceAll`, recoverable; never
`clearAll` first).

## UI conventions

- All strings are hardcoded Arabic; digits through `ArabicNumbers` (`toArabicDigits`,
  `formatVerseCount`, `formatDayCount`, `formatTaskCount`); dates through `DateFormatter`.
- Colours: `context.kColors` (`KottabColors` light/dark: background, card, textPrimary/Secondary/
  Tertiary, border, divider, subtleFill, `tint(color)`) — never `Colors.white` etc. Lane colour/icon
  from `SessionTypeStyle` (`lane.color`, `lane.art`). Brand: primary `#059669`.
- **Look** (docs/08 § 8.8): app bars carry `flexibleSpace: const HeaderBackground()`; cards `cardDecoration`;
  icons of rows, lanes and tiles are pictures: `ArtIcon(Art.x)` (`assets/art/`, generated with ChatGPT; eight-pointed
  stars, never six). `AppIcons` (thin-line Lucide subset) only for small marks in the text colour.
- **Contrast**: accents (`AppColors.x`, `lane.color`) are for rings, borders and `tint`. Text and icons:
  `context.kColors.ink(accent)`; background under white text: `AppColors.fill(accent)`.
  `contrast_test.dart` checks every screen; add new screens to it.
- Days between dates: `MemorizationRules.daysBetween`/`addDays`, never `difference().inDays` (clock changes).
- **RTL glyphs**: Material mirrors `arrow_back/forward` and `chevron_left/right` with the text
  direction. Back = the default `BackButton` (renders →); the "opens this" affordance at the end of a
  row = `ForwardChevron` (`Icons.chevron_right`, renders ‹). Never use `arrow_forward` or
  `chevron_left` for these — that was the inverted-arrows bug of the second round.
- Counts through `ArabicNumbers` (`formatVerseCount`, `formatDayCount`, `formatTaskCount`,
  `formatSetCount`: proper singular/dual/plural).
- Material 3, `fontFamily: 'Cairo'`; every screen must survive 360×640 at 1.3× text without
  overflow (tests enforce it). Cairo's tall metrics decide overflow — test with real fonts.
- Haptics through `Haptics.selection/impact/success/warning` (gated by the setting; safe in tests).
- Logging through `AppLogger.d/e` — no `print`.
- Onboarding steps: tutorial (تخطي) → name (متابعة) → pace «كيف تريد أن تحفظ؟» (unit, amount,
  weekday toggles «أيام الحفظ الجديد», متابعة) → prior «هل تحفظ شيئًا من القرآن؟» (`لا، أبدأ من الفاتحة` /
  `نعم، أحفظ بعض السور` → `PriorKnowledgeWizard`: pick → partial → amounts → summary/تأكيد). Settings
  entry «ما أحفظه بالفعل» reopens it pre-filled. Schedule tab settings: pace unit, «آيات جديدة في
  اليوم» / «أرباع الحزب في اليوم», the weekday toggles, «حجم مجموعة المراجعة» (ayat) or «مجموعة
  المراجعة» (quarters), «دورة المجموعة القديمة».
- Tabs: الرئيسية · السور · الإحصائيات · الجدول. Modal save button text: حفظ.

## Tests (`docs/05-TESTING.md`)

| Dir | What |
|---|---|
| `test/engine/` | reminders (14), dst (6), day_order (14), import_recovery (10), quran_text (6), mistakes (15), wording (3), review_rules (14), rules (12), scheduler (24), quran_data — the division + remap (7), quran_divisions (4), app_store (23), prior_knowledge (12) |
| `test/providers/` | settings (15, fakes in `test/support/fake_*.dart`), search (9), notification_service (14, the real plugin over an imitated Android) |
| `test/widgets/app_flow_test.dart` | onboarding → main, tabs light/dark/1.3×, modal round trips (7) |
| `test/widgets/` (others) | contrast (6), custom_switch (3), rtl_arrows (2), fab_overlap (5), prior_wizard (7), notification_icon (1), launcher_icon (5), art (1) |
| `test/integration/` | recitation mistakes (7), everyday flows: search, onboarding, small phones, keyboard (15), unreadable data (11), notification permission (2), 9-day walkthrough through the real UI + rest day (4), settings/data/search flows (5), prior-knowledge flows (5) |
| `test/golden/` | `screens_golden_test.dart` (15 tests, 67 images: every screen light/dark, full pages at 1.3×, onboarding incl. pace/prior, the four wizard steps) + `walkthrough_golden_test.dart` (1 test, 19 images: home morning/evening days 1–9 at 1.25× + the day-9 old-review modal); images in `test/golden/goldens/{screens,walkthrough}/` |

**`AppHarness`** (`test/support/app_harness.dart`) drives the real `KottabApp` on a prefs mock:
`device(size, textScale)`, `freshInstall()`, `launch(onboarding:, theme:)`, `relaunch()`,
`resume()` (real lifecycle channel → re-plans the day), `nextDay()`, `later()`, `settle()`,
`check(step)`/`expectClean()`, `openTab(label)`, `openDrawerItem(title)`, `scrollTo/ToTop/ToEnd`,
`openAyat/tapWord/tapLetter` (`mistakes.dart`), `taskCard(taskId)` (a set id or a task range such as `2:1-25`), `recordTask(taskId, quality:, type:)`
→ `RecordedStep`, `recordAllPending()`.
**`Walkthrough`** (`test/support/walkthrough.dart`): canonical scenario — install Sun 2026-09-13,
defaults, name ياسين, 80 % quality, one Baqarah set/day; `ExpectedDay(newTasks:, recent:, old:,
graduates:)`; `install()`, `morning(day)`, `completeDay(day)`, `fastForward(day)` (store-only, fast).
Day 4: the recent task `2:1-17` (two sets) and Al-Fatiha graduates; day 5: `2:1-25`; day 9: Al-Fatiha
returns as an old review (docs/05 § 5.3 has the table). Reuse these instead of writing new drivers.

Golden rules: after **any** UI change run `flutter test`, open `test/golden/failures/*_maskedDiff.png`
(git-ignored), fix or — only if the change is intended — `flutter test --update-goldens test/golden`.
Goldens are rasterised on **Windows** (the owner's PC or the CI job); never regenerate them elsewhere, never commit them unreviewed. Tag `golden` has a 4× timeout.

## Gotchas on this machine / workflow

- **Gradle/APK from the Claude shell fails** (space in `C:\Users\Yassin Gamal` breaks the JDK pipe;
  TLS trust). Workaround per shell: `set JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\Windows\Temp -Djavax.net.ssl.trustStoreType=WINDOWS-ROOT`.
  Normally the owner builds and installs the APK; don't burn time on it.
- After every `flutter test`/`run`, `linux/`, `macos/`, `windows/` generated plugin registrant files
  show as modified — **EOL only**. Restore with `git checkout -- linux macos windows`; never commit them.
- Bash heredocs containing Arabic + escaped quotes have failed here: use the Write/Edit tools (or a
  Python script) for files with Arabic.
- In widget tests `pumpWidget` of a same-typed root keeps the old element tree — give each launch a new
  `ValueKey` (the harness already does).
- `flutter pub get` reports ~66 outdated packages; that is expected, don't "fix" the lockfile.
- Worktrees live under `.claude/worktrees/`; the main checkout may hold uncommitted work from another
  session — check `git -C <repo root> status` before assuming main is clean.

## Owner preferences (Yassin, @yassingamalz)

- Wants a **production-ready app, not a redesign**; consult before changing "deep logic" (engine rules,
  scheduling, what counts as memorized). Decisions already taken are in docs/07 § 7.1 and docs/08 § 8.5.
- Tests replace manual phone checks; only plugins (notifications, share, file picker, links) still need
  the phone (docs/05 § 5.6). Owner tests on Android with ~1.25× system font, moving the date forward.
- Commits: conventional prefixes as in history (`feat(engine): …`, `fix(ui): …`, `test: …`,
  `docs(next): …`), imperative, descriptive bodies. **No `Co-Authored-By`/Claude trailers.**
  Never squash or rewrite the May-2025 history. Owner pushes to `origin` themselves.
- Don't put the owner's personal e-mail into app strings; keep README/docs free of placeholders.
- Keep docs in step: engine/UI changes update docs/07 (design) and docs/05 (tests); new features are
  specified in docs/08 first, then folded into docs/07 when shipped.

## Status snapshot (2026-12-22) — confirm with `git log --oneline -8` and `git status`

Branch `fix/qa-round` (on top of `feat/mistakes`): the bugs of a full test as a user, docs/08 § 8.10.

Branch `feat/mistakes` (on top of `feat/redesign`): recitation mistakes, docs/08 § 8.9.

Branch `feat/redesign` (on top of `fix/release-blockers`): the four rules, the fixes and the redesign of docs/08 § 8.8.
Its UI changed every golden image; they were replaced on 2026-12-22 with the ones the Windows CI job drew.

Branch `fix/release-blockers` (on top of `68627dc`): clock changes, «غدًا», wording, arrows, switch,
contrast, + button, notification permission, unreadable data, recoverable import; one commit each. Its UI
changes make golden tests fail until the owner reviews and regenerates the images on Windows.

Before that, `main`: docs/08 features T1–T10 shipped (haptics `efb7b60`, ḥizb pace `fb85047`, prior
knowledge `899cdd6`+`7698496`, achievements `3db1cce`, docs/help fold-in `ccfe7b4`, CLAUDE.md
`c31fd54`), then the second on-device round (docs/08 § 8.7: RTL arrows, memorization days,
rubʿ-aligned sets + task ranges, quarter window) on top. `origin/main` is behind (owner pushes). Old
branches (`feat/production-ready`, `docs/project-audit`, `claude/test-gold-integration-*`,
`claude/faceless-*`) are fully merged; `claude/mobile-ui-color-cycles-*` has one stale docs commit.
Analyze clean; 260 non-golden tests green. README, docs/07 and docs/05 are current with the code. When the
numbers change (tests, goldens, achievements), update README § Status/Structure, docs/05 § 5.1 and
the Commands/Tests sections here. `design/stitch-reference/` is the owner's Stitch UI reference set
(commit `00d9e9f`) — a design reference, not part of the build.

Next steps, in order: docs/04 § "Steps to finish". Backlog (docs/04 § "Still open"): device verification of plugins (notifications, share sheet,
file picker, links); release signing (`android/app/upload.jks` + `android/key.properties`, owner
only); Play listing (privacy URL, screenshots); iOS; a teacher's check of the mistake kinds and pages; Phase-3 product ideas (audio,
custom sets, goals, i18n, widget). New features go into docs/08-style spec → decisions → tasks first.
