# 2. Features and Use Cases

Status legend (verified on branch `feat/production-ready`, 2026-09-11 — `flutter analyze` clean,
43 tests passing):

| Mark | Meaning |
|------|---------|
| ✅ | Implemented and covered by tests or verified in the widget flows |
| 🟡 | Implemented, not yet verified on a physical device |
| ⬜ | Not implemented |

## 2.1 Feature inventory

### Navigation & app shell

| Feature | Status | Notes |
|---------|--------|-------|
| Boot → onboarding (first run) or main screen | ✅ | Store loads before `runApp`; no fake splash delay |
| Onboarding: 4-page tutorial → optional name → main | ✅ | Name is stored locally only |
| Tabbed shell (الرئيسية / السور / الإحصائيات / الجدول), FAB, search action | ✅ | FAB pre-fills the first pending task |
| App drawer | ✅ | Every entry navigates (stats, schedule, achievements, history, notifications, settings, backup, help, about); dark-mode switch; tap header to edit name |
| Light / dark / system theme | ✅ | Every screen theme-aware (`KottabColors`) |
| System font scaling | ✅ | Honoured, clamped to 0.85–1.3× |
| Global error handling | ✅ | Installed once before `runApp`; friendly in-place error widget |

### Home (الرئيسية)

| Feature | Status | Notes |
|---------|--------|-------|
| Hero: greeting, date, streak pill, centre ring = today's plan completion | ✅ | |
| Three lane rings (done/total sets per lane) | ✅ | Real data from `DailyPlan` |
| Weekly rings (last 7 days, today last) | ✅ | From stored daily snapshots; weekday labels correct on every day |
| Today's tasks grouped by lane, tappable, done state, overdue badge | ✅ | |
| Congratulation card + real tomorrow preview when the day is complete | ✅ | |
| Stat cards (memorized ayat + in-progress, streak + longest) | ✅ | |
| Recent activity timeline (last 5 sessions, notes shown) | ✅ | Persisted |
| Achievement strip (unlocked first, then closest with progress) | ✅ | |

### Surahs (السور)

| Feature | Status | Notes |
|---------|--------|-------|
| 114 surahs with memorized % ring (partial credit for in-progress) | ✅ | |
| Expand → verse sets with status chip, graduation ring, review count, last session, next review | ✅ | Auto-scrolls the expanded surah into view |
| Tap any set → session modal pre-filled with that set and its lane | ✅ | Manual jumps anywhere in the mushaf are allowed |

### Session modal

| Feature | Status | Notes |
|---------|--------|-------|
| Lane picker with the engine's suggestion marked; label editable | ✅ | |
| Surah dropdown + start/end dropdowns on set boundaries only | ✅ | Al-Baqarah: 29 options instead of 286 |
| Multi-set sessions (each covered set recorded) | ✅ | Covered-sets summary with status dots |
| Quality slider in 10 % steps with threshold hints | ✅ | |
| Notes (≤ 300 chars) persisted on the session | ✅ | Cursor no longer jumps |
| Save → snackbar (+ "memorized" message) + achievement toast | ✅ / 🟡 | Toast needs a device |

### Engine

| Feature | Status | Notes |
|---------|--------|-------|
| Rolling review window + SM-2 old-lane scheduling | ✅ | `Scheduler`, `MemorizationRules` |
| Graduation after 3 good reviews; lapse on failure | ✅ | |
| Settings: daily ayat target, window size, old-review cycle | ✅ | All three drive the plan (tested) |
| Persisted set state, session log, daily snapshots, achievements | ✅ | JSON documents; 5 000-session cap |
| Day-change refresh on app resume | ✅ | |
| Legacy (pre-1.0) data migration | ✅ | Status migrated; no session history possible |

### Schedule (الجدول)

| Feature | Status | Notes |
|---------|--------|-------|
| Today + 6-day projection, tasks per lane, today's tasks tappable | ✅ | Projection assumes tasks get done |
| Steppers for the three settings | ✅ | Plan re-computes immediately |
| Method explanation card | ✅ | |

### Statistics, history, achievements

| Feature | Status | Notes |
|---------|--------|-------|
| Quran %, memorized / in-progress ayat, memorized surahs | ✅ | |
| Current & longest streak, days active | ✅ | Derived from the session log |
| Sessions, reviews, average quality, most-reviewed set, last activity | ✅ | |
| Sessions-per-weekday chart (Saturday → Friday) | ✅ | |
| Weekly detail (7-day summary + last 14 days) | ✅ | Real snapshots |
| Activity history grouped by day with times and notes | ✅ | |
| Achievements screen (10 rules, unlock dates, progress toward locked ones) | ✅ | |

### Search

| Feature | Status | Notes |
|---------|--------|-------|
| Surah by Arabic/English name or number; set by range ("١-٧" or "1-7"); status word; session by notes/type | ✅ | Arabic normalisation (tashkeel, alef/taa-marbuta variants, digits) |
| Persisted history (10), remove/clear | ✅ | |
| Result navigation: surah → Surahs tab expanded; set → modal; session → history | ✅ | |

### Settings

| Feature | Status | Notes |
|---------|--------|-------|
| Name, appearance | ✅ | |
| Notifications: master toggle with OS permission, daily reminder time, achievement toasts | 🟡 | Scheduled via `flutter_local_notifications` (inexact); device verification pending |
| Export backup (share sheet), import backup (file picker, validated, confirm dialog) | 🟡 | Round trip tested in the store; device verification pending |
| Reset everything (confirm dialog) | ✅ | |

### Help

| Feature | Status | Notes |
|---------|--------|-------|
| Help centre with tips, FAQ rewritten for the current rules, tutorial replay | ✅ | |
| About: version (package_info), in-app privacy statement, project + issues links | ✅ | |

### Not present

| Feature | Status |
|---------|--------|
| Ayat of a session as text, to mark mistakes on a word or letter and follow them (docs/08 § 8.9) | ✅ |
| Muṣḥaf pages / audio inside the app | ⬜ (planner only, by design for now) |
| Cloud sync / accounts | ⬜ (local-only by design) |
| Languages other than Arabic | ⬜ |
| iOS build | ⬜ |

## 2.2 Use cases (as the app behaves now)

### UC-1 First launch
Tutorial (4 pages) → optional name → home. Today's plan: **الفاتحة ١-٧ (حفظ جديد)**. Rings at 0/1.

### UC-2 Record the new set
Tap the task (or the FAB) → modal pre-filled (lane *new*, range 1-7) → quality 90 % → save.
Result: set → *in progress*, streak 0, session logged, daily snapshot 1/1, streak 1 day,
achievement "البداية" unlocked, home shows the congratulation and tomorrow's preview
(البقرة ١-١٠ new, الفاتحة recent).

### UC-3 Following days
- Day 2: **البقرة ١-١٠ (new)** + **الفاتحة (recent)**. Reviewing الفاتحة at ≥ 70 % → streak 1/3.
- Day 3: **البقرة ١١-٢٠ (new)** + **البقرة ١-١٠, الفاتحة (recent)**. Once البقرة ١١-٢٠ is started
  the default 20-ayat window holds البقرة ١-٢٠ only, so الفاتحة leaves the window (streak 2/3).
- Day 4–7: no الفاتحة task; its first old-lane review is due 5 days after its last session (day 8).
- Day 8: **الفاتحة (مراجعة بعيدة)** — a good review is the third in a row → **محفوظ** (achievement
  "الفاتحة"). From now on each good old review multiplies its interval by the easiness factor
  (13, 34, 60 days…); a review below 50 % brings it back the next day and it must re-earn the status.

### UC-4 A bigger sitting
From the Surahs tab tap البقرة ٢١-٣٠, widen the range to ٢١-٥٠ → three sets recorded in one session.

### UC-5 Tune the load
Schedule tab → raise "آيات جديدة يوميًا" to 20 → two 10-ayat sets tomorrow; raise the window to 50
ayat → more daily recent reviews; raise the cycle to 10 → old reviews start later.

### UC-6 Keep going
Stats and weekly detail update from the log; streak counts calendar days; a skipped day breaks it
(the previous streak stays as "longest"). Reminder fires at the chosen time when enabled.

### UC-7 Move devices
Settings → Data → export → share the JSON to yourself → on the new device import → identical state.
