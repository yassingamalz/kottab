# 7. Architecture (current)

**State as of 2026-09-12 (after the second on-device round, docs/08 § 8.7).** This document
describes the app as it is *now*; documents 03 and 06 record the state it was rebuilt from.

## 7.1 Product decisions (agreed 2026-09-11, extended 2026-09-12)

| Question | Decision |
|----------|----------|
| Daily review scheduling | **Rolling window + SM-2.** New material fills the day's target in mushaf order; everything inside the rolling window of the last *N* memorized ayat (or the last *N* quarters with the ḥizb pace) is reviewed **every day**; sets that leave the window come due on SM-2 dates whose base interval is the "old-review cycle" and which grow with good quality and shrink on failure. |
| When is a set "memorized"? | **Three consecutive good reviews** (≥ 70 %). Only the first session of a day counts in full; a good repeat on the same day is worth a quarter of a review (docs/08 § 8.8). A review < 50 % resets the count; a memorized set that scores < 50 % lapses back to *in progress*. |
| Progression through the Quran | **Mushaf order only** for the automatic plan (الفاتحة → البقرة …). Any set can still be recorded manually from the Surahs tab and enters the review cycle. |
| Recording a session | **Range snaps to verse-set boundaries**; one session may cover several whole sets and every covered set is updated. The engine suggests the lane (new / recent / old); the label stays editable and is stored on the session. |
| Which days bring new material? | **The user's memorization days** (`memorizationDays`, default every day). Reviews run every day; the new lane plans only on those days; an empty set means "review only". |
| The unit shown and recorded | **A task is a continuous range**, not a set: contiguous sets of one surah in one lane and state (one rubʿ at most with the ḥizb pace; old-lane ranges close at the review-group size in the ayat pace). One tap records one session over the whole range. Sets remain the unit of state. |
| Set boundaries | **Cut at the rubʿ al-ḥizb starts**, then into equal pieces no longer than the surah's set size (887 sets). A rubʿ is always a union of whole sets, so the ḥizb pace ends exactly at the muṣḥaf's marker and the review group in quarters never splits one. |
| After a break | **A daily cap on the old lane**; the rest of the backlog moves to the following days, most overdue first (docs/08 § 8.8). |
| First pass over prior knowledge | **The user chooses how long it takes** (30/60/90/180 days, or the usual one review group a day). |
| Daily target smaller than a set | **Sets are never split**; the app shows the real daily amount next to the target. |

Fixed constants (deliberately not user settings): good = 0.7, fail = 0.5, reviews to graduate = 3, same-day repeat = 1/4,
SM-2 minimum EF = 1.3, maximum interval = 60 days. Quality is chosen in 10 % steps.

## 7.2 Layers

```
lib/
├── data/
│   ├── quran_data.dart        114 surahs, Hafs ayah counts, rubʿ-aligned verse-set division (887 sets), range
│   │                          snapping, remap of stored ids from an older division
│   ├── quran_text.dart        the Tanzil text, read on first use; words, letters (§ 7.8)
│   ├── quran_divisions.dart   240 rubʿ al-ḥizb starts (Tanzil metadata, CC-BY): juz/ḥizb/rubʿ lookups
│   └── app_repository.dart    SharedPreferences JSON documents, damaged-document copies, recoverable import,
│                              legacy migration, export/import document
├── models/                    VerseSet (state, `priorKnowledge` marker), MemorizationOrder (docs/08 § 8.13), MemorizationSession (log), AppSettings
│                              (pace unit, haptics), PriorKnowledge, Mistake (spot, kind, history), User + DailyProgress, DailyPlan/PlannedTask,
│                              Statistics (derived), Achievement, SessionType
├── services/
│   ├── memorization_rules.dart  pure state transitions for one set (graduation streak, lapse, SM-2)
│   ├── scheduler.dart           pure planning: window (ayat or quarters), memorization days, three lanes,
│   │                            task ranges, pace target, repeat queue, 7-day projection
│   ├── forecast_service.dart, milestones.dart  when it would be finished, what was completed (docs/08 § 8.12)
│   ├── prior_knowledge_service.dart  wizard answers → set state (known sets, window seed, staggered old lane)
│   ├── mistake_wording.dart     mistakes in words, suggested kinds per letter
│   ├── statistics_service.dart  totals, streaks, days active, weekday pattern from the session log
│   ├── achievement_service.dart 13 rule-based achievements with stable unlock dates
│   ├── notification_service.dart holds the reminders the planner asks for + achievement toasts (flutter_local_notifications)
│   ├── reminder_planner.dart    pure: on which days a reminder is due and what it says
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

**Verse sets** (`QuranData`): every surah is first cut at the rubʿ al-ḥizb starts inside it, and
each piece is split into equal parts no longer than the surah's set size (10 ayat for surahs over
50 ayat, 5 up to 50, the whole surah up to 10) — Al-Baqarah 1–9, 10–17, 18–25 | 26–34, 35–43 | …,
887 sets in all. Every rubʿ is a union of whole sets. Sets stay the unit of state, of manual
recording and of the Surahs tab. Ids stored by an older division (`kottab.v1.sets`, backups, the
legacy lists) are carried over on load: the state is copied onto every current set the old range
overlaps, the largest overlap winning (`QuranData.remapToCurrentSets`).

**Window** (`Scheduler.windowSetIds`): started sets sorted newest first by `startedAt`; with the
ayat pace, accumulated while the running total of ayat is below `reviewWindowVerses` (the set that
crosses the limit is included); with the ḥizb pace, every started set of the `reviewWindowRubs`
most recently started quarters.

**Memorization days** (`AppSettings.memorizationDays`, `DateTime.weekday` values, default all): the
new lane plans material only on those days; a set the user starts on another day still shows as
that day's done new task. Reviews are planned every day. An empty set means "review only". The
week projection follows the same rule.

**Tasks are ranges** (`PlannedTask.sets`, built by `Scheduler.group`): after the lanes are decided
per set, contiguous sets of one surah in the same lane and done state are shown as one task
(«البقرة ١-٢٥ · مراجعة قريبة · ٢٥ آية»); with the ḥizb pace a task never crosses a rubʿ marker; old-lane
tasks in the ayat pace close once they hold `reviewWindowVerses` ayat, so a late catch-up is served
in review-group-sized tasks. Tapping a task records one session over its whole range (the modal
keeps the range editable); a partly recorded task shows as its done part and its pending rest. An
old-lane task's due date is the earliest of its sets.

**A day's plan is fixed at the start of the day** (`Scheduler.windowSetIdsAt`): the window used for
*today* is computed over sets started **before** today, so a set started today is today's *new*
material and only pushes older sets out of the window from tomorrow. Consequently the order in which
today's tasks are recorded never changes the plan — recording the new set first neither drops a
planned recent review nor relabels it as an old (purple) one — and `laneFor` / `recordSession` use the
same day-based lane as the cards on screen (found on-device 2026-09-12, fixed the same day).

**Today's plan**
- *New*: sets started today (done) + — on a memorization day — the next not-started sets in mushaf
  order that make up the day's portion. Ayat pace: the run whose total is **closest** to
  `dailyVerseTarget` (ties → fewer sets; at least one when nothing was started today — sets are
  uneven now, so «١٠ آيات» is about 8–9 a day in Al-Baqarah). Ḥizb pace (`paceUnit = rub`): every
  not-started set that ends before the `rubPerDay`-th rubʿ marker after the day's first new set
  (`Scheduler.nextNewSetsToMarker`) — exactly to the marker, known sets in between simply skipped.
  The order of the sets is `settings.newOrder` (docs/08 § 8.13), muṣḥaf order unless the user chose another.
  While a prior-knowledge repeat queue is active the new lane pauses.
- *Recent*: window sets not started today; done when `lastReviewAt` is today.
- *Old*: started sets outside the window whose due date (`nextReviewAt`, or last session + cycle
  when never scheduled) is today or earlier, most overdue first; sets reviewed today as old stay
  listed as done. Queued repeat sets are excluded.

**Prior knowledge** (`PriorKnowledgeService.apply`, run by the wizard in onboarding or from
الإعدادات → ما أحفظه بالفعل): a known set (whole sets only — the entered ayah snaps down) becomes
`memorized` with the `priorKnowledge` marker, streak 3 and an SM-2 seed of repetition 1 / 30 days
(its first old review jumps to the 60-day cap). The starting point is the first unknown set in
mushaf order; the known tail before it — one review group: `reviewWindowVerses` ayat, or
`reviewWindowRubs` quarters with the ḥizb pace — is seeded into the window (started "yesterday",
newest closest to the start) so day one repeats it as recent reviews; every other prior set gets a
`nextReviewAt` spread from tomorrow, one review group a day. Correcting the answers keeps future
schedules, re-spreads overdue ones and takes un-marked prior sets back to the progress they had before (`beforePrior`), else *not started*; a
set forgotten since then stays forgotten while its surah's answer is unchanged. When the new
lane first plans a set of a surah with prior sets, the home tab asks once («راجع ما أحفظه أولًا» /
«تابع الحفظ الجديد»); the repeat answer queues the surah's prior sets as recent reviews, one review
group a day (`Scheduler.repeatChunk`), pauses new material, and the queue is pruned on each day
change. A lapsed prior set that graduates again in the app loses the marker. Memorization
achievements ignore prior sets; three badges recognise them.

**Week projection**: day 0 is the real plan; days 1–6 simulate every task being completed at good
quality and re-plan.

## 7.4 Storage (SharedPreferences, JSON per document)

| Key | Content |
|-----|---------|
| `kottab.v1.user` | `User`: id, name, createdAt, `dailyProgress[]` snapshots (tasksDone/tasksTotal/versesCovered per day); a day skipped after the last activity gets a `0/N` snapshot on the next day change (`AppStore._recordMissedDays`, last 14 days), so the weekly summary counts its planned tasks |
| `kottab.v1.settings` | `AppSettings`: dailyVerseTarget, paceUnit (`ayat` \| `rub`), rubPerDay, memorizationDays (weekday list; missing = every day), reviewWindowVerses, reviewWindowRubs, oldReviewCycleDays, themeMode, notification toggles, reminder time, hapticsEnabled, ayatHidden |
| `kottab.v1.sets` | map id → `VerseSet` JSON, **started sets only** (`prior: true` on prior-knowledge sets); ids of an older division are remapped on load |
| `kottab.v1.prior_knowledge` | `PriorKnowledge`: surah → last known ayah, updatedAt, reach decisions per surah, repeat queue + queuedAt |
| `kottab.v1.sessions` | append-only `MemorizationSession[]`, capped at 5 000 |
| `kottab.v1.achievements` | id → unlock date |
| `kottab.v1.mistakes` | `{version, text, items[]}`: `Mistake` = surah, ayah, word?, letter?, endAyah?, endWord?, kind, note?, history (`"2026-09-13x"` happened, `"…v"` correct); `text` names the version of the Quran text whose words are counted |
| `kottab.v1.search_history` | last 10 queries |
| `kottab.v1.pending_import` | a backup being restored, whole; only there while an import is running |
| `kottab.unreadable.<key>` | raw text of each damaged document found under `<key>` (list); removed by «إعادة تعيين البيانات» |
| `app_initialized` | onboarding done (legacy key kept) |

Legacy pre-1.0 keys (`user_data`, `memorized_sets`, `in_progress_sets`, `progress_*`,
`statistics_data`) are migrated once on first load and deleted: memorized → memorized, in-progress →
in progress with a proportional streak, settings mapped; sessions cannot be reconstructed.

Backup document: `{app: "kottab", format: 1, exportedAt, user, settings, sets, sessions, achievements,
priorKnowledge, mistakes}` (older backups without `priorKnowledge` or `mistakes` import as "none"). Import validates
`app`/`format`, replaces everything, and the reminders follow.

**Unreadable data.** When a document, or one set, session or unlock date in it, cannot be read,
`AppRepository.load` copies the raw text to `kottab.unreadable.*`, writes nothing else and throws
`UnreadableDataException`. `AppStore.loadError` is then set and `KottabApp` shows `LoadErrorScreen`
instead of the app: import a backup, retry, share the damaged data, or continue with what was
readable (`load(acceptUnreadable: true)`). Never read a damaged document as empty: the next save
would overwrite it.

**Import** (`AppRepository.replaceAll`): the backup is stored under `pending_import` in one write,
then the documents are overwritten one by one, then the key is removed. Killed in between, the next
load finishes the import; if a write is refused, the previous data is put back. Every `save*` returns
whether the device stored it; `saveAll` throws when one did not.

## 7.5 Platform

- Android: `com.yassingamalz.kottab`, label كتّاب, min/target SDK from Flutter, Java/Kotlin 17,
  Kotlin Gradle plugin 2.1.0, core-library desugaring, minify + shrink in release, ProGuard keeps for
  flutter_local_notifications, adaptive launcher icons, `POST_NOTIFICATIONS` / boot receivers,
  `https` query for url_launcher. Release signing reads `android/key.properties` (git-ignored);
  without it release builds use the debug key.
- Reminders (docs/08 § 8.11): one dated notification for each of the next 14 days whose plan would have
  something left, then one a week. `SettingsProvider` writes them again whenever the store has a new
  `todayPlan` (session, settings, day, prior knowledge, import, reset) and on every resume; only what changed
  goes to the system. The texts come from `AppStore.planIfUntouched(day)`. Ids: 10–37 by day, 2 weekly, 1 was
  the repeating reminder of 1.0.0+1 and is always cancelled.
- Notifications: reminders use `inexactAllowWhileIdle` (no exact-alarm permission; delivery
  may drift a few minutes on Android 12+). Permission is requested once at the end of onboarding
  and when the master toggle is turned on. `SettingsProvider.notificationsEnabled` is the setting *and*
  the system permission; the permission is re-read on every resume.
- Fonts: Cairo 400–700 and Amiri bundled; no network access anywhere in the app.
- Haptics: Flutter's `HapticFeedback` through `Haptics` (selection ticks, save impact, double tap
  on milestones, heavy tap before destructive confirms), gated by `hapticsEnabled`.
- Look (docs/08 § 8.8): `HeaderBackground` paints the emerald ground of every app bar; the tabs and the
  achievements continue it under their first card with `HeaderScroll`, onboarding with its own header.
  Cards use `cardDecoration`.
- Pictures: `Art` (`lib/config/art.dart`) names the illustrated icons, the achievement medals, the open
  book and the header lattice in `assets/art/`; `ArtIcon` shows one. They were generated with ChatGPT for
  this app, on eight-pointed star badges, and serve light and dark alike. Never a six-pointed star.
  An earned medal is shown in full, a coming one pale inside its progress ring.
- Small marks that follow the text colour (navigation bar, chips, hints): `AppIcons`, 22 glyphs of Lucide
  300 in `assets/fonts/KottabIcons.ttf`. Material icons remain for the arrows, search, menu, close and +/−.
- The notification icon is `res/drawable/ic_stat_kottab.xml` (white shape), kept from the resource
  shrinker by `res/raw/keep.xml`.
- Contrast: text 4.5:1, icons 3:1. `AppColors` accents are for rings, borders and tints; as text or
  icon use `context.kColors.ink(accent)`, under white text `AppColors.fill(accent)`.
- Calendar arithmetic: `MemorizationRules.daysBetween` / `addDays`, never `difference().inDays`: a day
  has 23 or 25 hours when the clocks change.
- RTL glyphs: Material mirrors its directional icons with the text direction, so the back button is
  Flutter's own `BackButton` (renders →) and every "opens this" row affordance is the shared
  `ForwardChevron` (`Icons.chevron_right`, renders ‹) — never `arrow_forward` / `chevron_left`.
- Muṣḥaf divisions: Tanzil.net metadata (CC-BY), credited in «عن التطبيق».
- iOS/web/desktop: folders are Flutter scaffolds only; untested (see open items).

## 7.6 Build, test, release

```bash
flutter pub get
flutter analyze            # 0 issues expected
flutter test               # 208 tests (engine, providers, UI flows, walkthrough, goldens) — see 05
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

## 7.8 Recitation mistakes (decisions in docs/08 § 8.9)

**The text.** `assets/quran/quran-uthmani.txt` is the Tanzil file, untouched (`-text` in `.gitattributes`).
Nobody edits it; `quran_text_test.dart` holds its checksum. `QuranText` splits it at the spaces into tokens
(pause marks, ۞ and ۩ are not words), takes the basmala off ayah 1 of 112 surahs, and cuts words into
letters with their marks. `Passage` paints it as one running paragraph per verse set, marks behind it.

**A mistake** is a place plus a kind. The place is a whole ayah, a word, a letter, or a part from one word to
another (a forgotten part is *one* mistake). Two kinds in one place are two mistakes.

- One entry a day per mistake: it happened, or it was read correctly. The last answer of the day counts.
- State, always computed: `fresh` (happened on one day) · `repeating` (on two or more) · `improving` (one or
  two correct days since) · `corrected` (three correct days since it last happened). If it happens again it
  reopens with its history.
- `isDueOn(day)`: it was open when the day began. Those are asked about after «إنهاء». No answer, or a
  session recorded without opening the ayat, writes nothing: silence is not a correct reading.
- Marks are saved at once by `AppStore.markMistake`/`answerMistake`, not with the session: nothing is lost
  when the app is killed or the sheet cancelled, and the ayat can be opened without recording.
- They change neither the quality, the plan nor graduation. The session sheet only shows their number.
- Never rename a `MistakeKind`: its name is what is stored. Unknown ones are kept and shown as «خطأ».

**Ways in**: session sheet → «الآيات والأخطاء» → `RecitationScreen` → `MistakeSheet` / «إنهاء» →
`EarlierMistakesScreen`; statistics → «مواضع الضعف» (`WeakSpotsScreen`); the disc on a task card counts
its open mistakes. A word-level kind closes the sheet (two taps a mistake); for a letter it stays open.
