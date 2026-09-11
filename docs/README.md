# Kottab (كُتّاب) — Project Documentation

> **Snapshot:** written 2026-09-11 against commit `852096f` (last commit, 2025-05-16).
> The project had been dormant for ~16 months when these docs were produced. Every claim
> below was verified by reading the code, running `flutter analyze` / `flutter test`,
> and checking the git history — not taken from the old README.

| # | Document | Answers |
|---|----------|---------|
| 1 | [01-PURPOSE.md](01-PURPOSE.md) | What was the app's purpose and vision? |
| 2 | [02-FEATURES-AND-USE-CASES.md](02-FEATURES-AND-USE-CASES.md) | What features exist, what state is each in, and what are the user flows? |
| 3 | [03-CURRENT-STATE.md](03-CURRENT-STATE.md) | Actual situation: timeline, metrics, architecture, build status, known defects, README accuracy audit |
| 4 | [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md) | Gap analysis and a prioritized roadmap to resume the project |
| 5 | [05-TESTING.md](05-TESTING.md) | What is (and is not) tested, actual test results, and a recommended test plan |
| 6 | [06-FEATURE-REVIEW.md](06-FEATURE-REVIEW.md) | Deep review: every feature/use case graded (works / defective / broken / stub) with executed evidence, code-quality scorecard, fix order |

## One-paragraph summary

Kottab is a Flutter (Android-first) **Quran memorization planner/tracker** written in Arabic (RTL). It
splits the Quran's 114 surahs / 6,236 ayat into **798 verse sets** of 5–10 ayat, lets the user record a
memorization or review session with a quality score, and is meant to schedule daily work using
**SM-2 spaced repetition** across three lanes: new memorization (حفظ جديد), recent review (مراجعة قريبة)
and old review (مراجعة بعيدة). The UI is essentially complete (home, surahs, statistics, 7-day schedule,
session modal, search, settings, help, onboarding), the app compiles and a debug APK was produced,
but the **core scheduling engine is not functional**: SM-2 state is computed and then thrown away
because only a list of memorized/in-progress set IDs is persisted. Several screens (achievements,
activity detail, weekly detail) show hardcoded data, notifications and import/export are stubs, and
there are **zero passing tests**. The project is best described as a *polished UI prototype with a
half-finished engine*.

## Quick facts

| Item | Value |
|------|-------|
| Framework | Flutter 3.x / Dart ≥3.0, Provider state management, SharedPreferences storage |
| Platforms scaffolded | Android, iOS, web, Windows, macOS, Linux (only Android was ever built) |
| Language | Arabic UI only (`Locale('ar','SA')`), RTL, fonts: Cairo (Google Fonts, runtime download) + Amiri (bundled) |
| Code size | 81 Dart files, ~16,300 lines in `lib/` |
| Dev period | 2025-05-13 → 2025-05-16 (4 days, 120 commits), then nothing |
| Repo | https://github.com/yassingamalz/kottab |
| License | MIT |
