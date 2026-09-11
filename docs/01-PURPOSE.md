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
   - **حفظ جديد** — new memorization (one new set per day),
   - **مراجعة قريبة** — recent review of sets memorized in the last few days,
   - **مراجعة بعيدة** — old review of well-known sets, cycled slowly.
3. **Spaced repetition** — each set carries SM-2 state (repetition count, easiness factor,
   interval, next review date). Rating a session 0–100 % moves the next review date closer or
   farther. The README calls this "Spaced Repetition with a Rolling Review Window".
4. **Motivation & tracking** — daily streak, weekly progress, overall % of the Quran, statistics,
   achievements.

## What it is *not*

- **Not a mushaf reader.** The app contains surah names and ayah counts only — **no Quran text**,
  no audio, no tafsir, no translation. The user is expected to memorize from a physical mushaf or
  another app and use Kottab purely as the planner/tracker.
- **Not a social or cloud product.** Everything is stored locally on the device; there are no
  accounts, no sync, no teacher/student mode.

## Target user & design principles

| Principle | How it shows up in the code |
|-----------|------------------------------|
| Arabic-first, RTL | Single locale `ar_SA`; all strings hardcoded in Arabic; Arabic-Indic digits via `ArabicNumbers` util; Cairo + Amiri fonts |
| Offline-first, privacy-first | No network layer at all; `shared_preferences` is the only store |
| Zero-decision daily routine | Home screen "today's focus" + 7-day schedule; one-tap session recording |
| Habit building | Streak counter, weekly bars, achievements, congratulatory message after finishing Al-Fatiha |
| Modern Material 3 look | Custom theme, gradients, ring charts (Google-Fit style hero section), light/dark modes |
| Accessibility & performance | Helper utils for text scaling, colour contrast, image cache, timing measurements |

## Intended progression

The code enforces a deliberate on-ramp: **the user must fully memorize Al-Fatiha (1:1-7) before
any other surah is offered**, after which the plan continues with Al-Baqarah from verse 1 in sets of
10. (See [03-CURRENT-STATE.md](03-CURRENT-STATE.md) for why this progression is currently
hardcoded rather than algorithmic.)
