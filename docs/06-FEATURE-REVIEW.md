# 6. Deep Feature Review

> **Status: RESOLVED.** This review graded commit `852096f`. Every 🔴/🟡/⚪ row was addressed on
> branch `feat/production-ready` the same day; §6.6 maps each row to its current state. The current
> feature status lives in [02-FEATURES-AND-USE-CASES.md](02-FEATURES-AND-USE-CASES.md).

**Date:** 2026-09-11 · **Commit reviewed:** `852096f` · **Reviewer method:**

1. Read all 81 Dart files in `lib/` (engine, providers, every screen and widget).
2. Wrote a temporary harness (deleted afterwards) that boots the real app with in-memory
   `SharedPreferences` and asserts the *intended* behaviour of each feature:
   22 engine/provider assertions + 3 widget flows at 360×640. Results are reproduced in §6.2.
3. Cross-checked the 114 surah ayah counts against the canonical Hafs/Kufi list.

Verdict scale: ✅ works · 🟡 works with defects · 🔴 broken (does not do what it claims) · ⚪ stub/placeholder.
Code-quality grade: A (clean) → D (needs rewrite).

## 6.1 Feature & use-case verdict table

| # | Feature / use case | Verdict | Code | Evidence & key defects |
|---|--------------------|:-------:|:----:|------------------------|
| 1 | App boot, splash, first-run detection | 🟡 | C | Boots without exceptions (test). Splash is a fake 2 s `Future.delayed` on **every** launch (`main_screen.dart:37`). `AppInitializer._preloadResources()` is a 100 ms sleep. `KottabApp` reassigns the global `ErrorWidget.builder` inside `build()` on every frame (`main.dart:77`) — the test framework flags it. |
| 2 | Onboarding → tutorial → profile name | 🟡 | C | Tutorial → main screen works. The **name-entry step is unreachable**: `_hasCompletedTutorial` is never set (`onboarding_screen.dart:26` unused). |
| 3 | Bottom navigation (4 tabs), app bar, search icon | ✅ | B | All four tabs render and switch (test). |
| 4 | App drawer | 🟡 | C | Settings / Help / About / Achievements / theme toggle / reset work. **"الإشعارات" and "المحفوظات" do nothing** (`app_drawer.dart:83,95`). "الإحصائيات" pushes a second `StatsScreen` on top of the tabbed one. |
| 5 | Quran metadata (114 surahs, names, ayah counts) | ✅ | A | 114/114 counts match the canonical list, total 6 236 (test). |
| 6 | Automatic verse-set chunking | ✅ | A | 798 sets, contiguous, never cross a surah boundary (test). |
| 7 | SM-2 maths (`VerseSet.addReview`) | 🟡 | B | EF formula and JSON round-trip correct (test). Three deviations (test): first review → interval **3** not 1; quality 0.5 counts as a pass; a set reviewed 3× at 0.85 stays `inProgress` — only a single ≥ 0.95 rating ever produces `memorized`. |
| 8 | **UC-2 Record a session** | 🟡 | C | Status, ID lists, statistics and daily progress are saved ✓. But `reviewHistory`, `lastReviewDate`, notes and all SM-2 fields are **lost on reload** (test: history 0, next date reset to "tomorrow"). Session **type is never passed** to the engine — `recordMemorizationSession` has no `type` parameter (test). |
| 9 | **UC-3 Today's plan / due sets** | 🔴 | C | New lane works (`2:1-10` after Al-Fatiha). Recent/old lanes **never** populate; `getDueVerseSets()` is always `[]` (test). The engine never proposes a review. |
| 10 | Al-Fatiha-first gating | ✅ | C | `startNewSession(surahId: 2)` is forced to surah 1 and ranges clamp to 7 (test). Rule is string-literal hardcoded in ~10 places. |
| 11 | **7-day schedule** | 🔴 | D | After memorizing Al-Fatiha the provider yields **[1, 798, 0, 0, 0, 0, 0]** sessions per day (test) — widgets hide it with `take(2)`/`take(5)`. Recorded tasks never show `isCompleted` (test). Session card `onTap` is empty (`session_card.dart:90`). A second, slightly different generator in the service is dead code (~300 lines). |
| 12 | Schedule algorithm settings (3 sliders) | 🔴 | C | Persisted and re-rendered, but `dailyVerseTarget = 30` still plans 10 ayat (test); the other two are never read. |
| 13 | Home hero rings (new / recent / old) | 🔴 | D | `HeroSection` **ignores its progress props** (the four `_…Animation` fields are the unused ones flagged by the analyzer) and draws all rings from today's daily % × 1 / × 0.95 / × 0.9 (`hero_section.dart:161-163`). `HomeScreen` separately fabricates × 0.8 / 0.9 / 0.6 under a comment saying "don't use fake data" (`home_screen.dart:176-184`). After Al-Fatiha the "new" counter is pinned at ٧/٧ forever (`home_screen.dart:580-620`). Rows at `:176` and `:366` overflow at 360 px under the test font. |
| 14 | Today's focus card, congratulation, tomorrow preview | 🟡 | C | Fallback tasks and the Al-Fatiha congratulation work (widget test opened the sheet and the modal). Tomorrow preview = 2 of the 798 flooded sessions. Hardcoded `Colors.white` container. |
| 15 | Weekly progress bars | 🟡 | C | Driven by real `dailyProgress` ✓. **Sunday bug**: `now.weekday - index` with weekday 7 shows *last* Sunday and omits today (`home_screen.dart:678`). First-run placeholder hardcodes Wednesday as today. Header row overflows at 360 px. |
| 16 | Activity timeline & activity-detail screen | 🔴 | C | Timeline is in-memory only — empty after any restart (test). Detail screen shows six hardcoded sample activities. `timeAgo` uses Western digits. |
| 17 | Home stat cards (محفوظ / التتابع) | ✅ | B | Real values from `StatisticsProvider`. |
| 18 | Achievements (row + screen) | ⚪ | D | Row = three current stats relabelled as achievements; screen = static list unrelated to progress. |
| 19 | Surahs list, expand, status chips | ✅ | B | Works. Every card shows "٠ مراجعات / لم تتم المراجعة بعد" even for memorized sets, because history is not persisted (visible symptom of #8). |
| 20 | "Review" button → pre-filled modal | 🟡 | C | Works from `SurahCard`. `VerseSetCard` has a second handler that relies on a `Future.delayed(100 ms)` before setting the range (`verse_set_card.dart:195`) — fails silently if data loads slower. Type is derived only from memorized/not. |
| 21 | Session modal (type, surah, range, quality, notes) | 🟡 | C | End-to-end flow works (widget test). Defects: notes cursor jumps — `_notesController.text` is reset in `build()` on every keystroke (`add_session_modal.dart:116`); changing surah fires `onSurahChanged` **then** `onRangeChanged(1, 5)`, overwriting the provider's smart range (`verse_range_selector.dart:92-93`) — before Al-Fatiha is done, picking any surah yields "الفاتحة 1-5", an ad-hoc set that can never complete Al-Fatiha; free ranges create ad-hoc set IDs that are **invisible in the Surahs tab and double-count** (test: 16 ayat credited for 1-10 + 3-8). Header row and quality row overflow at 360 px. |
| 22 | Statistics screen | 🟡 | B | Totals correct (test: 7 + 0.8×10 = 15). `daysActive` misses the first day (test: 0). `mostReviewedSet` is stuck at the first set ×1 because `reviewCount` is always 1 (test). |
| 23 | Streak | 🟡 | C | Increments per **session**, not per day (test: 3 after two sessions on day 2). |
| 24 | Search | 🟡 | C | Surah / set / status-word search works. Two hardcoded fake "activity" results; history in memory; tapping a result only shows a snackbar and closes (`search_screen.dart:104-131`). |
| 25 | Appearance / dark mode | 🟡 | C | `ThemeMode` persisted ✓ and `darkTheme` defined, but **75 hardcoded `Colors.white`** across 29 files vs 3 theme-aware colour reads → dark mode is white cards on dark scaffold. |
| 26 | Notification settings | ⚪ | — | Toggles + time persisted; no plugin, nothing scheduled. |
| 27 | Data export / import / reset | 🔴 | D | Export shows a fake success dialog; import is "قادم قريباً"; reset leaves `in_progress_sets` and `progress_*` keys (test). |
| 28 | Help, FAQ, About, tutorial replay | 🟡 | B | Static content works; every contact/website/privacy/terms action is a "coming soon" dialog. |
| 29 | RTL & Arabic numerals | ✅ | B | `Directionality.rtl` + `ArabicNumbers` used consistently. `formatPercentage` drops the leading zero of decimals: 1/6236 → "٠.٢٪" instead of "٠.٠٢٪" (test). |
| 30 | Accessibility & performance utilities | ⚪ | C | `TextScaling` and `ColorContrast` are **never referenced**; `main.dart:88` forces `textScaleFactor: 1.0`, which disables the user's system font size — the opposite of the README claim. `AppPerformance` only times boot. |
| 31 | Error handling | 🟡 | C | `ErrorHandler` builds a friendly error widget; crash reporting and retry are TODOs. |
| 32 | Offline-first | 🟡 | — | Data is fully offline; Cairo is fetched from Google Fonts at runtime (bundled Amiri is only used for Quranic text styles). |
| 33 | Tests & CI | 🔴 | — | One template test that does not compile; no CI. |

## 6.2 Executed checks (temporary harness, all reproducible)

| Check | Result |
|-------|:------:|
| 114 surahs, canonical ayah counts, 6 236 total | ✅ |
| `generateDefaultSets`: contiguous, in-bounds, 798 sets | ✅ |
| `VerseSet` JSON round-trip keeps SM-2 fields | ✅ |
| Fresh install → today plan = `1:1-7`, no reviews | ✅ |
| Statistics: memorized 7 + in-progress 10×0.8 = 15 | ✅ |
| `SessionProvider` forces Al-Fatiha, clamps `1-999` → `1-7` | ✅ |
| App boots to onboarding without exceptions | ✅ (but `ErrorWidget.builder` global mutation flagged) |
| Four tabs render at 360×640 | ✅ layout runs; 5 overflow assertions under the test font |
| Focus sheet → "بدء الحفظ" → `AddSessionModal` opens | ✅ |
| First successful review → interval 1 | ❌ got 3 |
| 3 × 0.85 reviews → `memorized` | ❌ stays `inProgress` |
| Quality 0.5 → failed recall | ❌ counted as pass (rep 1 → 2) |
| Two sessions on day 2 → streak 2 | ❌ got 3 |
| `formatPercentage(1/6236)` = ٠.٠٢٪ | ❌ got ٠.٢٪ |
| Recorded session keeps `reviewHistory` / `nextReviewDate` | ❌ history 0, date reset to tomorrow |
| After Al-Fatiha, engine proposes a review | ❌ due = 0, lanes empty |
| Ad-hoc range 2:3-8 after 2:1-10 → 10 ayat, visible | ❌ 16 ayat, set invisible |
| `recordMemorizationSession` accepts session type | ❌ no such parameter |
| `daysActive` counts first day | ❌ 0 |
| `mostReviewedSet` follows the most reviewed set | ❌ stuck at first set ×1 |
| `dailyVerseTarget = 30` → ≥ 20 new ayat planned | ❌ 10 |
| Reset removes `in_progress_*` keys | ❌ 2 keys left |
| Recent sessions survive a provider reload | ❌ 0 |
| Schedule: tomorrow ≤ 5 sessions, later days planned | ❌ [1, 798, 0, 0, 0, 0, 0] |
| Recorded Al-Fatiha shows as completed today | ❌ absent from today's list |

**Score: 9 pass / 16 fail** against intended behaviour.

## 6.3 Findings by area

### Engine & persistence (the root cause of most red rows)
- `recordMemorizationSession()` computes a fully updated `VerseSet` and then stores only its ID in
  `memorized_sets` or `in_progress_sets` + a single double. `getSurahsWithProgress()` rebuilds all
  798 sets from `generateDefaultSets()` (which stamps `nextReviewDate = tomorrow` on every set) and
  re-applies only `status` / `progressPercentage`. Everything else SM-2 needs is discarded.
- Because every set is "due tomorrow" forever: today's due list is empty, tomorrow's is the whole
  Quran, days 3–7 are empty. The 05-16 "task overload" commits added UI truncation and a dead
  service-side generator instead of fixing the persistence.
- Ad-hoc ranges from the modal create IDs (`2:3-8`) that never map back to a generated set:
  invisible progress + overlapping credit in `refreshStatistics()`.
- Two bookkeeping paths for statistics (`_updateStatistics` increments, `refreshStatistics`
  recomputes and overwrites); `daysActive` compares against a `lastActivity` that was already
  bumped; `mostReviewedSet` depends on the never-persisted `reviewHistory`.
- Streak increments on every `updateTodayProgress()` call when yesterday was active.

### State management
- Every provider news up its own `MemorizationService` and reloads all surahs on refresh; the
  home screen manually refreshes five providers in `initState` **and** `didChangeDependencies`,
  the modal refreshes four more after save, then both fire `notifyListeners()` from widgets after
  a 300 ms delay (`home_screen.dart:107`, `add_session_modal.dart:72-75`). This is why the analyzer
  reports `invalid_use_of_protected_member` and why refresh bugs kept recurring.
- `ScheduleProvider` and `SessionProvider` each declare their own `SessionType` enum; every screen
  needs import aliases and a conversion function (`home_screen.dart:1065`).
- `orElse: () => null as Surah` (×2) is a cast that always throws.

### UI layer
- Visual design and RTL are consistently good; the Arabic copy is natural.
- Business logic lives in screens: `home_screen.dart` (1 076 lines) categorises due sets,
  computes streak progress, builds week data, builds achievements and hosts a 200-line bottom
  sheet builder. `today_focus.dart` (677 lines) prioritises tomorrow's sessions.
- Theming: `AppTheme.darkTheme` exists, but widgets paint `Colors.white`, `Colors.grey.shade100`,
  `Colors.black.withOpacity` directly. Dark mode was never actually exercised.
- Layout robustness: header `Row`s use bare `Text` without `Flexible`/`Expanded`
  (`hero_section.dart:176`, `weekly_progress.dart:26`, `add_session_modal.dart:136`,
  `session_quality_selector.dart:20`); fixed 80 px legend boxes (`hero_section.dart:366`).
  These are the same spots that received repeated "fix overflow" commits, and they overflow again
  under a wider font — they will break on narrow phones or with any font change.
- Modal: controller text reset in `build()`, callback-order bug in the surah dropdown, 286-item
  dropdowns for Al-Baqarah, `isDismissible: false` with no drag handle.
- Dead / hollow interactions: schedule session tap, search result tap, drawer "notifications" and
  "bookmarks", help/about links, export, import, tutorial illustrations.

### Hygiene
- 74 `print()` calls (several inside `build()` methods — they run every frame), 68 analyzer
  warnings, duplicate import, unused fields/imports/variables, `app_drawer.dart.backup` committed,
  `.idea/` committed, empty `backups/` folder, `assets/images/` and `assets/launch/` are declared/expected but empty and
  therefore **not tracked by git** — a fresh clone fails `flutter build` with "unable to find
  directory entry in pubspec.yaml: assets/images/" until the folder is recreated (add a
  `.gitkeep`).

## 6.4 Code-quality scorecard

| Area | Grade | Why |
|------|:-----:|-----|
| Data model & static data | A− | Correct Quran metadata, clean immutable models with `copyWith`/JSON |
| SM-2 algorithm | B | Formulas right; sequence/graduation rules wrong |
| Persistence | D | Wrong storage granularity; state discarded; partial reset |
| Business logic / service | C− | One 860-line class, duplicated generators, hardcoded progression, two stats paths |
| State management | C− | Provider used, but refresh choreography is manual and leaky |
| Screens & widgets | B (visual) / C− (code) | Polished look; logic in views, hardcoded colours, fragile rows |
| Hygiene | D | prints, warnings, dead code, stray files |
| Tests | F | none |

## 6.5 Fix order (what a "make it correct" pass looks like)

1. **Persist the whole `VerseSet`** (JSON per set, keyed by ID) and merge it over the generated
   defaults; use `nextReviewDate = null` for untouched sets. This alone turns rows 8, 9, 11, 19,
   22 (mostReviewed) from red/yellow to green.
2. **Forbid ad-hoc ranges**: the modal should pick a *set*, not a free range (or snap the range to
   set boundaries). Removes the double-count and the "Fatiha 1-5" trap.
3. Pass **session type** into the service and use it (new vs review affects status transitions
   and which lane a set belongs to).
4. Fix SM-2 sequence (first interval 1), threshold (`< 0.6` fails), and graduation by maturity.
5. Fix streak (once per day) and `daysActive`; compute `Statistics` from persisted data only.
6. One `SessionType`, one schedule generator (in the service), one `MemorizationService`
   instance injected into providers; providers notify themselves; delete the delayed re-notifies.
7. Hero rings = real lane progress (completed/target per lane); remove both fabricated scalings;
   fix the ٧/٧ pin and the Sunday off-by-one.
8. Replace `Colors.white` with `Theme.of(context).colorScheme.surface` / `cardColor`; wrap header
   texts in `Flexible`; drop the forced `textScaleFactor`.
9. Persist sessions and search history; bind activity/weekly/achievement screens to real data.
10. Wire the dead taps (schedule card, search result, drawer items) or remove them; logger instead
    of `print`; fix the 68 warnings; add the tests from [05-TESTING.md](05-TESTING.md).

## 6.6 Resolution per row (branch `feat/production-ready`)

| # | Feature | Then | Now | What changed |
|---|---------|:----:|:---:|--------------|
| 1 | Boot / splash | 🟡 | ✅ | Store loaded before `runApp`; no fake delay; error handler installed once |
| 2 | Onboarding | 🟡 | ✅ | Tutorial → name step → main |
| 3 | Navigation | ✅ | ✅ | `NavigationBar`, `MainScreen.switchTo` for cross-screen jumps |
| 4 | Drawer | 🟡 | ✅ | Dead items replaced by real destinations |
| 5 | Quran metadata | ✅ | ✅ | Unchanged (cached) |
| 6 | Verse-set chunking | ✅ | ✅ | Plus `snapRange` / `setsInRange` |
| 7 | SM-2 maths | 🟡 | ✅ | Rules rewritten; 12 tests |
| 8 | Record a session | 🟡 | ✅ | Full state + log persisted; type stored |
| 9 | Today's plan | 🔴 | ✅ | Scheduler with real due dates |
| 10 | Al-Fatiha gating | ✅ | ✅ | Mushaf order by data, manual jumps allowed |
| 11 | 7-day schedule | 🔴 | ✅ | Projection, completion, tappable |
| 12 | Algorithm settings | 🔴 | ✅ | All three honoured |
| 13 | Hero rings | 🔴 | ✅ | Real lane completion |
| 14 | Today's focus | 🟡 | ✅ | Real tasks, real tomorrow |
| 15 | Weekly bars | 🟡 | ✅ | Snapshots; Sunday bug gone |
| 16 | Activity timeline / detail | 🔴 | ✅ | Persisted log, grouped history |
| 17 | Stat cards | ✅ | ✅ | |
| 18 | Achievements | ⚪ | ✅ | 10 rules, unlock dates |
| 19 | Surahs list | ✅ | ✅ | Cards show real review data |
| 20 | Review button → modal | 🟡 | ✅ | One launcher, no timing hacks |
| 21 | Session modal | 🟡 | ✅ | Set-boundary ranges, no cursor jump, no double counting |
| 22 | Statistics screen | 🟡 | ✅ | Derived statistics |
| 23 | Streak | 🟡 | ✅ | Per calendar day |
| 24 | Search | 🟡 | ✅ | Persisted, navigates, no fake hits |
| 25 | Dark mode | 🟡 | ✅ | Theme-aware everywhere (tested) |
| 26 | Notifications | ⚪ | 🟡 | Implemented; device verification pending |
| 27 | Export / import / reset | 🔴 | 🟡 | Implemented; device verification pending |
| 28 | Help / FAQ / About | 🟡 | ✅ | Real links, FAQ rewritten, privacy dialog, version |
| 29 | RTL & numerals | ✅ | ✅ | `formatPercentage` fixed |
| 30 | Accessibility utils | ⚪ | ✅ | Dead utils removed; system font scaling honoured |
| 31 | Error handling | 🟡 | ✅ | |
| 32 | Offline-first | 🟡 | ✅ | Cairo bundled |
| 33 | Tests / CI | 🔴 | 🟡 | 43 tests; CI workflow runs on first push |
