# 1. Purpose

## The idea

**Kottab (كُتّاب)** — *رفيقك في حفظ القرآن* ("your companion for Quran memorization").
The name refers to the traditional *kuttāb*, the neighbourhood Quran school where children
memorize the Quran with a teacher who assigns a daily portion and checks yesterday's.

The app was meant to be that teacher in your pocket: an **Android app that tells you what to
memorize and what to review today**, records how well it went, and adjusts tomorrow's plan.

## What problem it solves

Memorizing the Quran fails for most people not because of the first pass (حفظ), but because of
**review** (مراجعة): old portions fade unless they are revisited on a schedule that gets longer
as the portion becomes solid. Doing this by hand across 6,236 ayat is error-prone. Kottab automates it:

1. **Chunking** — the Quran is pre-split into small, fixed *verse sets* (5–10 ayat; a whole surah if
   it has ≤10 ayat). 114 surahs → **798 verse sets**. The user never has to decide "how much".
2. **Three daily lanes** — mirroring the classical hifz method (سَبَق / سَبَقي / مَنزِل):
   - **حفظ جديد** — new memorization (as many sets as fit the daily ayat target),
   - **مراجعة قريبة** — daily review of the most recently memorized ayat (the rolling window),
   - **مراجعة بعيدة** — spaced review of everything that has left the window.
3. **Spaced repetition with a rolling review window** — the last *N* memorized ayat (the window,
   default 20) are reviewed every day; once a set leaves the window it is scheduled with SM-2:
   first after the "old-review cycle" (default 5 days), then at growing intervals when reviews are
   good and back the next day when one fails. A set counts as *memorized* after three consecutive
   good reviews (≥ 70 %).
4. **Motivation & tracking** — daily streak, weekly progress, overall % of the Quran, statistics,
   achievements.

## What it is *not*

- **Not a mushaf reader.** Since 2026-12-22 the app shows the ayat of a session as text, but
  only to mark recitation mistakes (docs/08 § 8.9); there are no pages, no audio, no tafsir, no translation. The user is expected to memorize from a physical mushaf or
  another app and use Kottab purely as the planner/tracker.
- **Not a social or cloud product.** Everything is stored locally on the device; there are no
  accounts, no sync, no teacher/student mode.

## Target user & design principles

| Principle | How it shows up in the code |
|-----------|------------------------------|
| Arabic-first, RTL | Single locale `ar_SA`; all strings in Arabic; Arabic-Indic digits via `ArabicNumbers`; bundled Cairo (UI) + Amiri (Quranic text) fonts |
| Offline-first, privacy-first | No network access at all (fonts bundled); `shared_preferences` JSON documents are the only store; backup is a user-owned file |
| Zero-decision daily routine | Home screen "today's focus" + 7-day schedule; one-tap session recording |
| Habit building | Streak counter, weekly bars, achievements, congratulatory message after finishing Al-Fatiha |
| Modern Material 3 look | Custom theme, gradients, ring charts (Google-Fit style hero section), light/dark modes |
| Accessibility | System font scaling honoured (clamped 0.85–1.3×), theme-aware colours in light and dark |

## Progression

The automatic plan proposes new material in **mushaf order** (الفاتحة, then البقرة from verse 1 in
sets of 10, and so on), as many sets as fit the daily ayat target. The user may record any set from
the Surahs tab at any time; it then enters the same review cycle. The exact rules are in
[07-ARCHITECTURE.md](07-ARCHITECTURE.md).
