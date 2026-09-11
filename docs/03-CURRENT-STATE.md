# 3. Current State (Actual Situation)

> **Status: RESOLVED.** This is the audit of commit `852096f` (the state the project was found in
> on 2026-09-11). It is kept as the record of the starting point. The defects below were fixed the
> same day on branch `feat/production-ready` — see the resolution table in §3.9 and
> [07-ARCHITECTURE.md](07-ARCHITECTURE.md) for the current design.

Snapshot audited: 2026-09-11, commit `852096f` on `main`, working tree clean.

## 3.1 Timeline

| Date | What happened |
|------|---------------|
| 2025-05-13 | Project created. In one day: app shell, models, `MemorizationService`, home / surahs / stats / schedule screens, session modal, settings, search, help, tutorial, accessibility & performance utils, README (commits `b43aae1` → `3ea3824`) |
| 2025-05-14 | Full 114-surah data added; UI redesign (Google-Fit-style hero, gradients, drawer); many RTL/overflow fixes; "Add new group" feature removed; review button made clickable |
| 2025-05-15 | **SM-2 introduced** across model / service / providers; Al-Fatiha-first progression enforced; ~40 "fix" commits chasing UI-refresh and progress-display issues |
| 2025-05-16 | Last 6 commits: task-overload fixes (tomorrow's list was listing hundreds of sets), tomorrow-preview fixes, `notifyListeners` hacks. **Development stops.** |
| 2025-05-16 → 2026-09-11 | No commits. `build/` still contains the debug APK from May 2025 |

**120 commits in 4 days**, roughly 90 of them titled "Fix …". The commit pattern (feature-complete UI on day 1, then a long tail of fixes after the SM-2 rewrite) suggests the code was largely AI-generated and then patched by hand until it *looked* right, without the persistence layer ever being adapted to the new algorithm.

## 3.2 Metrics

| Metric | Value |
|--------|-------|
| Dart files in `lib/` | 81 (18 screens, 38 widgets, 6 providers, 4 models, 1 service, 2 data, rest config/utils) |
| Lines in `lib/` | ~16,270 |
| Largest files | `home_screen.dart` 1,076 · `memorization_service.dart` 860 · `quran_data.dart` 755 · `today_focus.dart` 677 · `app_drawer.dart` 543 · `session_provider.dart` 517 |
| Tests | 1 file, 0 passing (see [05-TESTING.md](05-TESTING.md)) |
| `print()` debug statements left in `lib/` | 74 |
| `TODO` / "In a real app" / "coming soon" markers | ~25 |
| Dependencies | provider, shared_preferences, path_provider, google_fonts, flutter_svg, percent_indicator, intl, flutter_localizations |
| Stray files | `lib/widgets/navigation/app_drawer.dart.backup`, empty `backups/` dir (`.idea/` was already git-ignored) |

## 3.3 Tooling / build status (verified on this machine, 2026-09-11)

| Check | Result |
|-------|--------|
| Flutter SDK | 3.29.1 stable / Dart 3.7.0 at `C:\dev\flutter` |
| `flutter pub get` | ✅ OK (47 packages have newer incompatible versions; lockfile is from May 2025) |
| `flutter analyze` | **0 errors in `lib/`**, 1 error in `test/`, 68 warnings, 275 infos |
| `flutter test` | ❌ the only test file fails to compile |
| Debug APK | Exists at `build/app/outputs/flutter-apk/app-debug.apk` (May 2025). The app did run on a device/emulator |
| Release build | Never configured: `applicationId = com.example.kottab`, release `signingConfig = debug`, launcher label `"kottab"` (not the Arabic name), no keystore |
| Other platforms | iOS/web/desktop folders are untouched Flutter templates |

## 3.4 Architecture

```
main.dart ─ MultiProvider ─┬─ QuranProvider      (surah list + expanded state)
                           ├─ SessionProvider    (current session being edited, recent sessions, dueSets)
                           ├─ ScheduleProvider   (7-day plan, algorithm settings)
                           ├─ StatisticsProvider (Statistics + User)
                           ├─ SettingsProvider   (theme, notifications, name, reset)
                           └─ SearchProvider     (query, results, history)
                                     │
                                     ▼
                           MemorizationService  (single service; all business logic)
                                     │
                    ┌────────────────┼────────────────┐
                    ▼                ▼                ▼
              QuranData        AppPreferences   SharedPreferences (direct, for in-progress sets)
          (static 114 surahs)  (user / stats /
                                memorized IDs)
```

- Pattern: Provider + ChangeNotifier, one fat service, immutable models with `copyWith`/`toJson`.
- Every provider instantiates its **own** `MemorizationService` and reloads *all* surahs + progress
  from prefs on every refresh (`getSurahsWithProgress()` regenerates 798 sets each call). Works at
  this scale but is wasteful and is the root of the many "UI doesn't refresh" commits.
- `SessionType` enum is declared **twice** (`session_provider.dart` and `schedule_provider.dart`),
  forcing import aliases everywhere (`ScheduleProvider.ScheduleProvider`, `scheduleData.…`).
- Week-schedule generation exists **twice**: `ScheduleProvider._generateWeekSchedule()` (the one the
  UI uses) and `MemorizationService.generateWeekSchedule()` (a later, slightly different copy with a
  hardcoded "tomorrow" and a 2-task cap that is **never called** — dead code, ~300 lines).

## 3.5 Persistence (what is actually on disk)

All storage is `SharedPreferences`:

| Key | Type | Content |
|-----|------|---------|
| `app_initialized` | bool | first-run flag |
| `user_data` | JSON string | `User`: id, name, streak, lastActivity, totalMemorizedVerses, `settings{}` map (dailyVerseTarget, reviewSetSize, oldReviewCycle, theme, notifications…), `dailyProgress[]` |
| `statistics_data` | JSON string | `Statistics`: totals, reviewsByDay, mostReviewedSet, averageReviewQuality, streaks, daysActive |
| `memorized_sets` | string list | verse-set IDs like `"1:1-7"` that reached quality ≥ 0.95 |
| `in_progress_sets` | string list | verse-set IDs currently in progress |
| `progress_<setId>` | double | average quality for each in-progress set |

**Not persisted anywhere:** per-set `repetitionCount`, `easinessFactor`, `interval`,
`nextReviewDate`, `lastReviewDate`, `reviewHistory` (dates/quality/notes), recent sessions,
search history.

## 3.6 Known defects (ranked by impact)

| # | Defect | Where | Effect |
|---|--------|-------|--------|
| 1 | **SM-2 state is never saved.** `VerseSet.addReview()` returns a new set with updated interval/EF/next date; `recordMemorizationSession()` only writes the set's *ID* to a list. `getSurahsWithProgress()` then rebuilds every set from `QuranData.generateDefaultSets()` which hardcodes `nextReviewDate = tomorrow`, `interval = 1`, `repetitionCount = 0`. | `services/memorization_service.dart:136-240`, `data/quran_data.dart:721-754` | The spaced-repetition engine is dead code at runtime. Nothing is ever "due today". |
| 2 | Consequence of #1: `getDueVerseSets()` always returns `[]`; `generateTodayPlan()` always skips every set (`nextReviewDate.isAfter(today)`), so `recent` and `old` lanes are always empty and `new` is just "first not-started set". | `memorization_service.dart:242-329, 402-420` | Home rings for recent/old review never move; schedule days 3–7 are always empty. |
| 3 | Consequence of #1: every one of the 798 sets carries `nextReviewDate = tomorrow`, so `ScheduleProvider._generateWeekSchedule()` puts **all ~797 remaining sets on tomorrow** (once Al-Fatiha is done) and nothing on days 3–7. The 05-16 "task overload" fix did not touch the cause: the widgets simply truncate with `take(2)` (tomorrow) / `take(5)` (other days) and show a "+N more" indicator, and the home tomorrow-preview is hardcoded to "الفاتحة review + البقرة 1-10". A second copy, `MemorizationService.generateWeekSchedule()`, contains a hardcoded tomorrow and a 2-task cap but **is never called**. | `providers/schedule_provider.dart:298-370`, `widgets/schedule/day_schedule.dart:21-24`, `widgets/home/today_focus.dart:274-285`, `memorization_service.dart:432-727` (dead) | The visible plan is a scripted Al-Fatiha → Al-Baqarah storyline plus a truncated dump, not an algorithm. |
| 4 | Schedule settings (`dailyVerseTarget`, `reviewSetSize`, `oldReviewCycle`) are read and then unused. | `memorization_service.dart:250-252` (analyzer: `unused_local_variable`) | The settings UI is decorative. Set size is fixed by `getRecommendedSetSize()`. |
| 5 | Session history is in-memory only (`_recentSessions`); comment says "In a real app, we would load recent sessions from storage". | `providers/session_provider.dart:98` | Activity timeline is empty after every restart; notes are lost. |
| 6 | Achievements, Activity-detail and Weekly-detail screens are hardcoded. | `screens/achievements_screen.dart`, `activity_detail_screen.dart`, `weekly_detail_screen.dart` | Show fake data regardless of the user's progress. |
| 7 | Notifications: settings persisted, no plugin, no scheduling code. | `providers/settings_provider.dart`, `pubspec.yaml` | Reminder feature doesn't exist. |
| 8 | Export shows a fake success dialog; import is "coming soon"; reset skips `in_progress_sets` / `progress_*`. | `screens/settings/data_settings.dart:52,124`, `data/app_preferences.dart:clearAllData` | Data-management section is non-functional / leaky. |
| 9 | Statistics double bookkeeping: `_updateStatistics()` *adds* verses per session, then `refreshStatistics()` *recomputes* the total from the ID lists and overwrites it. `daysActive` increments whenever `user.isActiveToday` is false, but the user was already updated moments earlier. | `memorization_service.dart:729-808` | Totals end up right only because the recompute wins; `daysActive` and `averageReviewQuality` are unreliable. |
| 10 | Streak over-counts: `User.updateTodayProgress()` does `streak + 1` on **every** session when yesterday was active, with no "already counted today" guard. | `models/user_model.dart:101-116` | Two sessions on day 2 → streak = 3. |
| 11 | `orElse: () => null as Surah` — a cast that always throws (analyzer: `cast_from_null_always_fails`). Only safe because Al-Fatiha is always present. | `session_provider.dart:177, 490` | Latent crash if the surah list is ever empty. |
| 12 | `notifyListeners()` called from widgets on providers (`home_screen.dart:107-108`, `add_session_modal.dart:72-75`) plus a `Future.delayed(300ms)` re-notify in `saveCurrentSession()`. | — | Symptom-level fixes for stale UI; will cause rebuild storms / "setState during build" once the refresh path is fixed properly. |
| 13 | Al-Fatiha and Al-Baqarah names, IDs and ranges are string-literal hardcoded in ~10 places. | service, providers, home screen | Any change to the progression rule requires touching them all. |
| 14 | 74 `print()` calls, 68 analyzer warnings (unused imports/fields/variables, duplicate import). | everywhere | Noise in release logs; sign of unfinished cleanup. |
| 15 | Cairo font is loaded via `google_fonts` at runtime → first launch needs internet or falls back to the default font. | `config/app_theme.dart` | Contradicts the "offline first" claim unless the font is bundled. |
| 16 | Android release identity not set (`com.example.kottab`, debug signing, label `kottab`). | `android/app/build.gradle.kts`, `AndroidManifest.xml` | Cannot be published as-is. |
| 17 | SM-2 deviations (verified by running `addReview` in a loop): a fresh set's **first** review keeps `repetitionCount = 0` and therefore falls into the `interval × EF` branch → interval **3**, then 1, 6, 15 … (standard SM-2 is 1, 6, 15 …). The fail threshold is q < 0.5 (0.5 rounds up to grade 3). A set becomes `memorized` **only** when a single review scores ≥ 0.95 — reviewing at 0.8 forever never graduates it, so SM-2 maturity (`repetitionCount`) is never used for status. | `models/verse_set_model.dart:126-190` | Wrong first interval; "memorized" depends on one lucky rating instead of consistency. Masked today by defect #1. |

## 3.7 README accuracy audit

The root `README.md` (written 2025-05-13, before the SM-2 rewrite) is a marketing-style template.
How its claims hold up:

| README claim | Reality |
|--------------|---------|
| "Spaced Repetition: Intelligent review scheduling" | Formulas implemented; **state never persisted → scheduling doesn't happen** |
| "Quality Rating: Rate your memorization quality to adjust review schedules" | Rating adjusts *status* (memorized / in-progress) only; intervals are lost |
| "Daily Streaks" | Exists, over-counts (defect #10) |
| "Achievement System: Rewards for consistent memorization habits" | Static placeholder screen |
| "Notifications: Configurable reminders" | Toggles only; nothing fires |
| "Verse Set Size: Adjustable" / "Review Intervals: Customizable" | Settings saved but ignored by the engine |
| "Offline First" | True for data; Cairo font needs network on first run |
| "Search Functionality: Find surahs and verses quickly" | Surah/set search works; results don't navigate; activity results are fake |
| "Full RTL Support", "Material Design 3", "Light and dark mode" | ✅ Accurate |
| "Performance Monitoring", "Accessibility Tools", "Error Handling" | Utility classes exist; lightly used |
| `flutter test` section | Test suite does not compile |
| Link to `NEXT_STEPS.md` | File never existed (fixed: now points to `docs/`) |
| Logo / screenshots at `github.com/username/kottab/...`, contact `email@example.com` | Placeholders never filled in |
| Platform badge "Android \| iOS" | Only Android was ever built |

## 3.8 Bottom line

- **UI layer:** ~90 % done and visually polished; Arabic/RTL handled well.
- **Engine layer:** SM-2 maths correct in the model, but the data layer was never upgraded to
  store it, so the app behaves as a **manual tracker with a scripted first-week plan**.
- **Peripheral features** (achievements, notifications, import/export, activity history, search
  history): stubs.
- **Quality gates:** no tests, no CI, no release config.
- Resuming the project is mostly *engine and persistence* work plus stub replacement — the
  screens can largely stay. See [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md).

## 3.9 Resolution (branch `feat/production-ready`, 2026-09-11)

| # | Defect | Resolution |
|---|--------|------------|
| 1 | SM-2 state never saved | ✅ Full `VerseSet` state persisted per set (`kottab.v1.sets`); state merged over generated sets on load — `3cb9a77` |
| 2 | Nothing ever due; review lanes empty | ✅ `Scheduler` builds the three lanes from real dates (rolling window + SM-2) — `3cb9a77` |
| 3 | Tomorrow flooded with 798 sets; dead duplicate generator | ✅ Single scheduler with a 7-day projection; duplicate deleted; widgets no longer truncate — `3cb9a77`, `055de7a` |
| 4 | Settings unused | ✅ Daily target, window size and cycle all drive the plan (tested) — `3cb9a77` |
| 5 | Session history in memory only | ✅ Append-only session log (`kottab.v1.sessions`) — `3cb9a77` |
| 6 | Hardcoded achievements / activity / weekly screens | ✅ Bound to derived data; 10 rule-based achievements — `055de7a` |
| 7 | Notifications had no plugin | 🟡 `flutter_local_notifications` wired (permission, daily reminder, toasts); device verification pending — `3cb9a77`, `f460886` |
| 8 | Fake export, missing import, partial reset | 🟡 Share-sheet export, file-picker import with validation, complete reset; device verification pending — `3cb9a77`, `055de7a` |
| 9 | Double statistics bookkeeping | ✅ All statistics derived from sets + log — `3cb9a77` |
| 10 | Streak per session | ✅ Streak/days-active computed from distinct session days — `3cb9a77` |
| 11 | `null as Surah` casts | ✅ Removed with the provider rewrite — `3cb9a77` |
| 12 | `notifyListeners` from widgets, delayed re-notifies | ✅ Providers listen to the store; screens never refresh manually — `3cb9a77`, `055de7a` |
| 13 | Al-Fatiha/Al-Baqarah hardcoded in ~10 places | ✅ Mushaf-order progression is data-driven — `3cb9a77` |
| 14 | 74 `print`s, 68 warnings | ✅ `AppLogger`; `flutter analyze` clean — `3cb9a77`, `055de7a` |
| 15 | Cairo fetched at runtime | ✅ Cairo 400–700 bundled, google_fonts removed — `2eeeaa2` |
| 16 | Release identity/signing | ✅ `com.yassingamalz.kottab`, كتّاب, `key.properties` signing, minify — `f460886` (keystore itself is the owner's) |
| 17 | SM-2 sequence (3,1,6…) and single-rating graduation | ✅ First old interval = cycle; 3 consecutive good reviews graduate; lapse rule — `3cb9a77` |

Metrics after the pass: 72 Dart files / ~9 400 lines in `lib/` (from 81 / ~16 300), 0 analyzer
issues, 43 tests. The Gradle/APK build is the one item not verified from the audit environment
(see [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md) § "Still open").
