# 2. Features and Use Cases

Status legend (verified against the code at commit `852096f`):

| Mark | Meaning |
|------|---------|
| ✅ | Implemented and works as intended |
| ⚠️ | Implemented but partial, buggy, or only works because of a workaround |
| ❌ | Stub, placeholder, hardcoded sample data, or "coming soon" dialog |

## 2.1 Feature inventory

### Navigation & app shell

| Feature | Status | Notes |
|---------|--------|-------|
| Splash screen | ✅ | `widgets/splash_screen.dart`, shown by `MainScreen` for a simulated delay |
| Onboarding → Tutorial → Main | ✅ | First-run detected via `app_initialized` pref; `OnboardingScreen` wraps `TutorialScreen` |
| Bottom navigation (4 tabs) | ✅ | الرئيسية / السور / الإحصائيات / الجدول |
| App drawer | ✅ | Profile header, stats, links to settings/help/about/achievements, theme toggle, reset |
| Global search (app-bar icon) | ⚠️ | See Search below |
| Light / dark / system theme | ✅ | `SettingsProvider.themeMode`, persisted |
| Portrait lock, custom error widget | ✅ | `AppInitializer`, `ErrorHandler` (crash reporting is a TODO) |

### Home (الرئيسية) — `screens/home_screen.dart` (1,076 lines)

| Feature | Status | Notes |
|---------|--------|-------|
| Hero section with 3 rings (new / recent / old) + overall % | ⚠️ | Driven by real data, but "recent" and "old" lanes are never populated by the engine (see §3) |
| Today's focus tasks with progress bars | ⚠️ | Falls back to hardcoded Al-Fatiha → Al-Baqarah 1-10 because `dueSets` is always empty |
| Congratulation card after Al-Fatiha is memorized | ✅ | Works |
| Tomorrow preview | ⚠️ | Hardcoded to Al-Fatiha review + Al-Baqarah 1-10 |
| Weekly progress bars (7 days) | ✅ | From `User.dailyProgress` |
| Activity timeline (recent sessions) | ⚠️ | In-memory only — empties on every app restart |
| Achievements row | ❌ | Static items |
| Stat cards (streak, verses, etc.) | ✅ | From `StatisticsProvider` |
| FAB → Add session modal | ✅ | |

### Surahs (السور) — `screens/surahs_screen.dart`

| Feature | Status | Notes |
|---------|--------|-------|
| List of all 114 surahs with progress bar | ✅ | Names in Arabic + English, ayah counts |
| Expand surah → list of verse sets with status chip | ✅ | notStarted / inProgress / memorized |
| "Review" button on a verse set → session modal pre-filled | ✅ | |
| Al-Fatiha gating (other surahs locked until it is memorized) | ✅ | Enforced in `SessionProvider` and schedule generation |

### Session recording — `widgets/sessions/add_session_modal.dart`

| Feature | Status | Notes |
|---------|--------|-------|
| Choose session type (new / recent review / old review) | ✅ | |
| Choose surah (dropdown) | ✅ | Auto-forced to Al-Fatiha for new memorization until it's done |
| Choose verse range (validated against surah length) | ✅ | Had several dropdown-duplicate bugs, fixed |
| Quality selector (maps to 0.0–1.0) | ✅ | |
| Notes field | ✅ | Stored in `ReviewSession`, but that object is never persisted |
| Save → status update, stats, daily progress, streak | ⚠️ | Works, but SM-2 fields are discarded (see §3) |

### Statistics (الإحصائيات) — `screens/stats_screen.dart`

| Feature | Status | Notes |
|---------|--------|-------|
| Overall Quran % ring + X / 6236 verses | ✅ | Recomputed from stored set IDs on every load |
| Total reviews, current/longest streak, days active, average quality, most-reviewed set | ⚠️ | Real values, but streak over-counts (bug #10 in §3) |
| Reviews-by-weekday bar chart | ✅ | `Statistics.reviewsByDay` |
| Milestone cards | ✅ | Derived from totals |
| Pull-to-refresh | ✅ | |

### Schedule (الجدول) — `screens/schedule_screen.dart`

| Feature | Status | Notes |
|---------|--------|-------|
| 7-day view, today highlighted, session cards per day | ✅ | UI works |
| Content of each day | ⚠️ | Today = Al-Fatiha logic + whatever `generateTodayPlan()` returns; tomorrow = hardcoded 2 tasks; days 3–7 = sets whose `nextReviewDate` matches (never, in practice) |
| Algorithm settings: آيات جديدة يوميًا / حجم مجموعة المراجعة / دورة المجموعة القديمة | ❌ | Values are saved to the user profile and the screen reloads, but **none of the three is used by the algorithm** (`flutter analyze` flags them as unused locals) |

### Search — `screens/search_screen.dart`, `providers/search_provider.dart`

| Feature | Status | Notes |
|---------|--------|-------|
| Search surah by Arabic/English name | ✅ | |
| Search verse set by range ("1-7") or status word (محفوظ …) | ✅ | |
| Search activity history | ❌ | Returns two hardcoded fake results for "مراجعة" / "حفظ" |
| Search history | ⚠️ | Kept in memory only; 4 TODOs for SharedPreferences persistence |
| Tap result → navigate | ❌ | Comment: "In a real app, we would navigate to the appropriate screen" |

### Settings — `screens/settings/*`

| Feature | Status | Notes |
|---------|--------|-------|
| Appearance (theme) | ✅ | |
| Display name | ✅ | |
| Notifications: master toggle, reminders, achievements, reminder time | ❌ | Toggles are persisted, but there is **no notification plugin** in `pubspec.yaml` — nothing is ever scheduled or shown |
| Export data | ❌ | Shows a fake "success" dialog; no file is written |
| Import data | ❌ | "قادم قريباً" dialog |
| Reset all data | ⚠️ | Clears user/stats/memorized keys but **not** `in_progress_sets` / `progress_*` keys → partial-progress ghosts survive a reset |

### Help — `screens/help/*`

| Feature | Status | Notes |
|---------|--------|-------|
| Help centre, FAQ (expandable items), tutorial replay, About | ✅ | Static content, works |
| Contact e-mail / chat, website, privacy, terms links | ❌ | All TODO → "coming soon" dialog |

### Secondary screens

| Screen | Status | Notes |
|--------|--------|-------|
| Achievements (`achievements_screen.dart`) | ❌ | 3 "unlocked" + 5 "locked" items are hardcoded; not linked to any stat |
| Activity detail (`activity_detail_screen.dart`) | ❌ | Six hardcoded sample activities |
| Weekly detail (`weekly_detail_screen.dart`) | ❌ | Bar heights from `index % 3`, totals hardcoded (٧٥ / ١٢ / ٨٥٪) |

### Engine / data layer

| Feature | Status | Notes |
|---------|--------|-------|
| Static Quran metadata (114 surahs, names, ayah counts) | ✅ | `data/quran_data.dart` |
| Automatic verse-set generation (798 sets) | ✅ | ≤10 ayat → 1 set; ≤50 → sets of 5; else sets of 10; respects surah boundaries |
| SM-2 maths (`VerseSet.addReview`, `calculateNextInterval`, `calculateNextEasinessFactor`) | ✅ | Correct implementation of the formulas |
| Persisting SM-2 state per verse set | ❌ | **Not done.** Only `memorized_sets` (list of IDs) and `in_progress_sets` + `progress_<id>` (double) are saved |
| Due-set computation (`getDueVerseSets`, `generateTodayPlan`) | ❌ | Always empty / always falls back, because every set is regenerated with `nextReviewDate = tomorrow` |
| User profile, daily progress, streak | ⚠️ | Persisted as JSON; streak logic buggy |
| Statistics | ⚠️ | Persisted as JSON; two competing update paths |
| Quran text, audio, translations | ❌ | Not present, not planned in code |

## 2.2 Use cases (as the app behaves today)

### UC-1 First launch
1. App shows splash → onboarding/tutorial pages → main screen.
2. Home shows today's focus: **الفاتحة ١-٧ (حفظ جديد)**. Everything else is locked.
3. User taps the FAB or the Surahs tab → "review" on الفاتحة 1-7 → session modal.

### UC-2 Record a memorization session
1. Modal opens pre-filled (type, surah, range). User rates quality (e.g. ممتاز = 1.0) and optionally writes a note.
2. On save: set status becomes `memorized` (quality ≥ 0.95) or `inProgress`; ID is added to the corresponding pref list; `Statistics` and `User.dailyProgress` are updated; streak recalculated; all providers refresh.
3. Home shows a congratulations card; Surahs tab shows الفاتحة at 100 %; Stats shows 7 / 6236.
4. **What silently does not happen:** the SM-2 interval/EF/next-date computed for that set are discarded, and the session itself (date, quality, note) is not stored anywhere.

### UC-3 Next day
1. Home/schedule now offer **البقرة ١-١٠ (حفظ جديد)** plus **الفاتحة ١-٧ (مراجعة قريبة)** — both hardcoded, not scheduled.
2. Recording sessions keeps working exactly as UC-2. Progress on البقرة accumulates set by set (1-10, 11-20, …) via the "first notStarted set" fallback.
3. Reviews of older sets are never proposed by the app; the user must find them manually in the Surahs tab.

### UC-4 Check progress
- Stats tab: overall %, totals, weekday pattern. Weekly bars on Home. Streak in drawer/hero.

### UC-5 Adjust the plan
- Schedule tab → change "آيات جديدة يوميًا" etc. → the screen reloads but the plan does not change (values unused).

### UC-6 Change appearance / reset
- Drawer or Settings → dark mode works. Reset works but leaves in-progress ghosts.

## 2.3 Use cases the design implies but the code cannot deliver yet

- "Show me everything due today" driven by SM-2 dates.
- "Remind me at 20:00" push notification.
- "Back up / restore my progress" (export/import).
- "Unlock the '10-day streak' achievement".
- "See the history of my sessions for this set" (notes, quality over time).
- "Read the ayat inside the app".
