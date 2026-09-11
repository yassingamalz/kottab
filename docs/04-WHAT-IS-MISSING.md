# 4. What Is Missing

This is the gap between what the app was designed to do ([01-PURPOSE.md](01-PURPOSE.md)) and what
the code actually does ([03-CURRENT-STATE.md](03-CURRENT-STATE.md)), organised as a roadmap.
Phases are ordered so that each one leaves the app in a shippable state.

## Phase 0 — Make the repo healthy again (½ day)

| Task | Why |
|------|-----|
| Fix or delete `test/widget_test.dart` (references non-existent `MyApp`) | `flutter test` must pass before anything else is added |
| `flutter pub upgrade` within current constraints, re-run `flutter analyze`, fix the 68 warnings (mostly unused imports, the two `null as Surah` casts, `notifyListeners` from widgets) | Clean baseline; the casts are latent crashes |
| Replace 74 `print()` with a logger (`debugPrint` or `logging` package) behind a debug flag | Release logs |
| Delete `lib/widgets/navigation/app_drawer.dart.backup`, empty `backups/`, add `.idea/` to `.gitignore` | Hygiene |
| Add `flutter analyze` + `flutter test` GitHub Action | Never regress silently again |

## Phase 1 — Make the memorization engine real (core of the project, ~1 week)

This is the single most important gap. Everything else is cosmetic by comparison.

| Task | Detail |
|------|--------|
| **Persist `VerseSet` state** | Store the full `VerseSet.toJson()` (status, progressPercentage, repetitionCount, easinessFactor, interval, lastReviewDate, nextReviewDate, reviewHistory) per set. Simplest: one JSON map `verse_sets` keyed by set ID in SharedPreferences; better: a small SQLite/Drift or Hive/Isar box, since the map will grow to 798 entries × N reviews |
| **Rewrite `getSurahsWithProgress()`** | Merge stored state over `generateDefaultSets()` instead of only overriding `status`; stop hardcoding `nextReviewDate = tomorrow` for untouched sets (use `null` = "not scheduled") |
| **Make `generateTodayPlan()` the only source of truth** | With real dates, the "due today" filter works. Remove the Al-Fatiha/Al-Baqarah string literals from `ScheduleProvider`, `SessionProvider`, `HomeScreen` and express the on-ramp as a rule: *"next new set = first `notStarted` set in mushaf order, gated on the previous surah being memorized"* (or make gating optional) |
| **Honour the three settings** | `dailyVerseTarget` → how many new sets/ayat per day; `reviewSetSize` → how many recent reviews per day; `oldReviewCycle` → how many old reviews per day (or the day-cycle for منزل). Currently all three are dead |
| **Delete the duplicates** | One `SessionType` enum (move to `models/`), one week-schedule generator (in the service, used by the provider), one `MemorizationService` instance shared via DI instead of one per provider |
| **Fix the SM-2 sequence and graduation rule** | First successful review → interval 1 (not 3); mark a set `memorized` by maturity (e.g. `repetitionCount ≥ 3` with average quality ≥ 0.8), not by a single ≥ 0.95 rating; consider a `mastered` tier for منزل |
| **Fix streak** | Increment once per calendar day; reset only when a full day was skipped |
| **Fix statistics** | Single update path: recompute `Statistics` from the persisted sets + sessions; drop the incremental adds |
| **Persist sessions** | Append every saved session (date, set ID, type, quality, notes) to a `sessions` list → feeds the activity timeline, activity-detail screen, weekly-detail screen and "most reviewed set" |
| **Replace `refreshStatistics()` + `Future.delayed(notifyListeners)` hacks** | Once state is persisted properly, a single reload after save is enough |

Definition of done for Phase 1: record 3 sessions on day 1, change the device date to day 2/3/7/13,
and see the correct sets appear in the three lanes with no hardcoded names anywhere.

## Phase 2 — Replace the stubs with real features (~1 week)

| Feature | What's needed |
|---------|---------------|
| **Achievements** | Define ~10 rules (streak ≥ 7/30, first surah, 50/100 reviews, 100 ayat, juz ʿAmma complete…), evaluate them from `Statistics` on each save, persist `unlockedAt`, replace the static screen |
| **Activity detail / weekly detail** | Bind to the persisted sessions list; delete the sample data |
| **Notifications** | Add `flutter_local_notifications` (+ `timezone`), request permission (Android 13+), schedule a daily reminder at `reminderTime`, cancel when disabled; optionally a "you have N sets due" summary |
| **Export / import** | Serialize all prefs (or the DB) to a JSON file via `path_provider` + `share_plus` / file picker; import with validation and a confirm dialog |
| **Complete reset** | Also remove `in_progress_sets`, `progress_*`, sessions, search history (or just `prefs.clear()` after the migration to a single store) |
| **Search** | Persist history; make results navigate (surah → Surahs tab expanded; set → session modal); remove the two fake activity results |
| **Help/About links** | `url_launcher` for e-mail, website, privacy, terms — or remove the buttons |
| **Tutorial illustrations** | Placeholder boxes → real images/SVGs |

## Phase 3 — Product completeness (optional, larger)

| Feature | Notes |
|---------|-------|
| **Quran text inside the app** | Biggest UX gap: users currently need a separate mushaf. Bundle a text source (e.g. Tanzil Uthmani XML/JSON, or the `quran` pub package) and show the ayat of the current set in the session modal / a reader page. Requires care with font (Amiri is already bundled; KFGQPC/Uthmanic fonts are better) and Hafs numbering (verse counts in `quran_data.dart` already follow Hafs/Kufi — 6,236) |
| **Audio** | Recitation per ayah (e.g. EveryAyah CDN) for listening-repeat mode — needs network |
| **Custom set boundaries** | Let users merge/split sets at natural stops (the removed "Add new group" feature) |
| **Multiple plans / khatmah goals** | "Finish juz 30 in 3 months" → auto-computed `dailyVerseTarget` |
| **Cloud sync / backup** | Firebase or Supabase; ties into accounts — was explicitly out of scope |
| **English UI / i18n** | Strings are hardcoded Arabic; extract to ARB files if a second language is ever wanted |
| **Widgets / wear** | Home-screen widget with today's tasks |

## Phase 4 — Release readiness

| Task |
|------|
| Change `applicationId` from `com.example.kottab` to a real ID; set launcher label to `كُتّاب`; generate a release keystore and signing config |
| Bundle the Cairo font (or switch to Amiri/Tajawal locally) so first launch works offline |
| App icon check, splash on Android 12+ (`flutter_native_splash`), adaptive icon |
| Privacy policy page (required by Play Console even for offline apps) |
| Fill in README placeholders (logo, screenshots, contact); remove the iOS badge or actually test iOS |
| Unit + widget tests per [05-TESTING.md](05-TESTING.md) |

## What is *not* missing (keep as is)

- Screen designs, navigation, theming, RTL handling, Arabic numerals — all good.
- `VerseSet` SM-2 maths, `QuranData` metadata, `generateDefaultSets()` chunking logic.
- Model `toJson`/`fromJson` for `VerseSet`, `Surah`, `User`, `Statistics` — already written, just unused for sets.
- Session modal UX (type / surah / range / quality / notes).
