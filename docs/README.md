# Kottab (كُتّاب) — Project Documentation

> **Two snapshots on 2026-09-11.** The audit documents (03, 06) describe commit `852096f`, the
> state the project was found in after 16 dormant months. The same day the engine and UI were
> rebuilt on branch `feat/production-ready`; documents 02, 04, 05 and 07 describe the current state
> and 03/06 carry resolution tables. Everything was verified by running the code, not by reading
> the old README.

| # | Document | Answers |
|---|----------|---------|
| 1 | [01-PURPOSE.md](01-PURPOSE.md) | What was the app's purpose and vision? |
| 2 | [02-FEATURES-AND-USE-CASES.md](02-FEATURES-AND-USE-CASES.md) | What features exist, what state is each in, and what are the user flows? |
| 3 | [03-CURRENT-STATE.md](03-CURRENT-STATE.md) | Actual situation: timeline, metrics, architecture, build status, known defects, README accuracy audit |
| 4 | [04-WHAT-IS-MISSING.md](04-WHAT-IS-MISSING.md) | Gap analysis and a prioritized roadmap to resume the project |
| 5 | [05-TESTING.md](05-TESTING.md) | What is (and is not) tested, actual test results, and a recommended test plan |
| 6 | [06-FEATURE-REVIEW.md](06-FEATURE-REVIEW.md) | Deep review of the audited build (33 rows with executed evidence) + per-row resolution |
| 7 | [07-ARCHITECTURE.md](07-ARCHITECTURE.md) | **Current design**: product decisions, layers, engine rules, storage format, platform config, build/release steps |

## One-paragraph summary

Kottab is a Flutter (Android-first) **Quran memorization planner/tracker** in Arabic (RTL). It splits
the 114 surahs / 6,236 ayat into **798 fixed verse sets**, plans three lanes every day — new
memorization in mushaf order up to a daily ayat target, daily review of the rolling window of the last
*N* memorized ayat, and SM-2-spaced review of everything older — and marks a set *memorized* after
three consecutive good reviews. State is fully persisted (sets, session log, daily snapshots,
achievements), every screen reads derived data, dark mode and system font scaling work, backups
export/import as JSON, and a daily reminder is scheduled locally. `flutter analyze` is clean and 89
tests cover the engine, the providers, the UI flows, the owner's eight-day phone walkthrough replayed
through the real screens, and 50 golden images of every screen. What remains is device verification
of the plugins (notifications, share/file picker), a signed release build by the owner, and optional
product extensions (Quran text, audio, iOS).

## Quick facts

| Item | Value |
|------|-------|
| Framework | Flutter 3.29 / Dart 3.7, Provider, SharedPreferences JSON documents |
| Platforms | Android configured for release (`com.yassingamalz.kottab`); iOS/web/desktop scaffolds only |
| Language | Arabic UI only (`ar_SA`), RTL; bundled Cairo (UI) and Amiri (Quran) fonts; no network use |
| Code size | 72 Dart files, ~9,400 lines in `lib/`; 89 tests + 50 goldens |
| History | Built 2025-05-13 → 05-16 (120 commits); audited and rebuilt 2026-09-11 |
| Repo | https://github.com/yassingamalz/kottab |
| License | MIT (fonts under SIL OFL 1.1) |
