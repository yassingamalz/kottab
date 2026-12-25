# Kottab — كُتّاب | Quran Memorization Planner

**رفيقك في حفظ القرآن** — *Your companion for Quran memorization*

[![Flutter](https://img.shields.io/badge/Flutter-3.29-blue.svg)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Android-lightgrey.svg)](#building)

Kottab is an Arabic, offline, privacy-first Android app that plans and tracks Quran memorization.
It splits the Quran into **887 fixed verse sets** that follow the muṣḥaf's rubʿ al-ḥizb markers,
tells you on every memorization day what to memorize and every day what to review, and adapts the
review schedule to how well each sitting went. Memorize from your mushaf and let Kottab keep the plan;
the app shows the ayat of a session only to mark where a mistake happened, down to the letter, and
follows each mistake until it is corrected.

## Status

**Rebuilt for production on 2026-09-11** (branch `feat/production-ready`), then extended on
2026-09-12 with prior knowledge, the ḥizb pace and haptics, and corrected after the second on-device
round (memorization days, one task per continuous range, rubʿ-aligned sets — [docs/08-NEXT-FEATURES.md](docs/08-NEXT-FEATURES.md)).
The memorization engine, storage and every screen were rewritten after a full audit;
`flutter analyze` reports no issues and 369 tests cover the engine, the providers, the UI flows, a
nine-day walkthrough replayed through the real screens and 119 golden images of every screen (see
[docs/05-TESTING.md](docs/05-TESTING.md)). Remaining before a store release: verify the plugins on a
device (notifications, backup share/import) and sign the release — see
[docs/04-WHAT-IS-MISSING.md](docs/04-WHAT-IS-MISSING.md) § "Still open".

## The method

Every day has three lanes (the classical سَبَق / سَبَقي / مَنزِل):

| Lane | What it contains | Setting |
|------|------------------|---------|
| **حفظ جديد** — new | On your memorization days, the next sets, in mushaf order or in the order you choose, that make up the day's portion: a number of ayat, or exactly up to the next rubʿ al-ḥizb marker of the muṣḥaf | آيات جديدة في اليوم (1–30) or أرباع الحزب في اليوم (¼–1 ḥizb); أيام الحفظ الجديد (any weekdays) |
| **مراجعة قريبة** — recent | Everything inside the rolling window of the last *N* memorized ayat — or the last *N* quarters with the ḥizb pace — reviewed **every day** | حجم مجموعة المراجعة (5–50 ayat, or ¼–1 ḥizb) |
| **مراجعة بعيدة** — old | Sets that left the window, scheduled with SM-2: first after the cycle, then at growing intervals (max 60 days); a failed review brings a set back the next day | دورة المجموعة القديمة (1–30 days) |

Contiguous sets of one surah in the same lane appear as **one task** («البقرة ١-٢٥») and are
recorded with one tap; with the ḥizb pace a task never crosses a rubʿ marker. You rate each sitting
from 0 to 100 % in 10 % steps. A set becomes **محفوظ** after three consecutive reviews at 70 % or
better; a review under 50 % resets the count (and demotes a memorized set).

## Features

- Home: today's plan with lane rings and completion, weekly rings, activity timeline, achievements
- Start from what you already memorize (ما أحفظه بالفعل): in onboarding or later from the settings, tick the surahs you know — fully or up to an ayah — and they count as memorized, are reviewed on the spaced cycle, and the new lane continues from the first unknown set; when it reaches a surah you partly know, the app asks once whether to repeat that part first
- Pace in ayat or in quarters of a ḥizb, on the weekdays you choose (reviews continue every day); with the ḥizb pace a day's portion ends exactly at the muṣḥaf's rubʿ marker and the review group is counted in quarters
- Surahs: all 114 surahs, every verse set with its status (incl. محفوظ مسبقًا), graduation progress and next review; tap any set to record it
- Session sheet: ranges snap to set boundaries, one sitting can cover several sets, engine-suggested lane, notes
- Plan page (خطة الحفظ): the order (mushaf, juz ʿAmma first, from any place, surahs of your choice), the pace, the days, the review settings, and when you would finish — updated with every change
- At the end of a surah: go on, review only for a while (with whole surahs of your choice), start elsewhere, or change the plan
- Schedule: today plus a six-day projection
- Statistics: Quran %, streaks, days active, sessions per weekday, most-reviewed set; full history; 13 achievements (ten for work done in the app, three that recognise prior knowledge)
- Search over surahs, sets and sessions with Arabic-aware matching and persisted history
- Daily reminder notification, only while something is left to do, and achievement toasts (local, no server); haptic feedback on saves, selections and milestones (toggle)
- JSON backup export (share sheet) and import (file picker); full reset
- Light and dark themes, system font scaling, Arabic-Indic numerals, bundled Cairo and Amiri fonts
- Everything stored on the device; no account, no analytics, no network

## Building

Requirements: Flutter 3.29+ (Dart 3.7+), Android SDK, JDK 17.

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Windows note: if Gradle fails with `Unable to establish loopback connection` (JDK pipe under a home
path containing a space) or a TLS `PKIX` error, set once per shell:

```bash
set JAVA_TOOL_OPTIONS=-Djdk.net.unixdomain.tmpdir=C:\Windows\Temp -Djavax.net.ssl.trustStoreType=WINDOWS-ROOT
```

### Release

1. `keytool -genkey -v -keystore android/app/upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000`
2. Create `android/key.properties` (git-ignored):
   ```
   storeFile=app/upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```
3. Bump `version:` in `pubspec.yaml`, then `flutter build appbundle`.

The whole publishing day, step by step: [store/publish-day.md](store/publish-day.md).

Without `key.properties`, release builds are signed with the debug key so `flutter run --release` still works.

## Project structure

```
lib/
├── data/         static Quran metadata + verse-set division; rubʿ al-ḥizb markers; the Quran text;
│                 SharedPreferences repository,
│                 migration, backup document
├── models/       VerseSet, MemorizationSession, AppSettings (pace, haptics), PriorKnowledge, Mistake, User/DailyProgress,
│                 DailyPlan, Statistics, Achievement
├── services/     memorization rules (graduation, SM-2), scheduler (window + lanes + pace + projection),
│                 prior knowledge, statistics, achievements, notifications, backup
├── providers/    AppStore (single source of truth) + thin per-screen providers
├── screens/      home, surahs, statistics, schedule, search, settings, help, onboarding, prior-knowledge wizard,
│                 mistakes (ayat, earlier mistakes, weak spots)
├── widgets/      home/schedule/surah/session/stats widgets, drawer, shared
├── config/       colours (light/dark), theme, lane styles, error handler
└── utils/        Arabic numerals, date formatting, haptics, logger
test/
├── engine/       rules, scheduler, divisions, set division, prior knowledge, store (persistence, migration, backup, recovery), Quran text, mistakes, the order of memorization, forecast, station, reminders, clock changes — 212 tests
├── providers/    settings and search providers with fake platform services — 38 tests
├── widgets/      end-to-end flows at 360×640 in light and dark, contrast, switch, arrows, the wizard, a verse-set card — 40 tests
├── integration/  the nine-day walkthrough, settings/data/search and prior-knowledge flows, permission, damaged data, mistakes and small phones, the plan page through the UI — 54 tests
├── golden/       every screen light/dark and the walkthrough mornings/evenings — 25 tests, 119 images
└── support/      AppHarness (drives the real app on a prefs mock), Walkthrough, golden and font helpers
docs/             purpose, features, audit, roadmap status, testing, review, architecture, next features
CLAUDE.md         condensed project context for AI-assisted sessions (rules, storage, test harness, conventions)
```

## Documentation

| Document | Content |
|----------|---------|
| [docs/README.md](docs/README.md) | Index and summary |
| [docs/07-ARCHITECTURE.md](docs/07-ARCHITECTURE.md) | Current design: decisions, engine rules, storage, platform, build/release |
| [docs/02-FEATURES-AND-USE-CASES.md](docs/02-FEATURES-AND-USE-CASES.md) | Feature status and user flows |
| [docs/04-WHAT-IS-MISSING.md](docs/04-WHAT-IS-MISSING.md) | Roadmap status and the open-items list |
| [docs/05-TESTING.md](docs/05-TESTING.md) | Test suite, gaps, manual device checklist |
| [docs/08-NEXT-FEATURES.md](docs/08-NEXT-FEATURES.md) | Spec and decisions for prior knowledge, the ḥizb pace and haptics (shipped 2026-09-12) |
| [docs/03-CURRENT-STATE.md](docs/03-CURRENT-STATE.md), [docs/06-FEATURE-REVIEW.md](docs/06-FEATURE-REVIEW.md) | The 2026-09-11 audit of the original build and how each finding was resolved |

## Contributing

Issues and pull requests are welcome at [github.com/yassingamalz/kottab](https://github.com/yassingamalz/kottab).
Please keep `flutter analyze` clean and add tests for engine changes.

## License

MIT — see [LICENSE](LICENSE). Fonts: Cairo and Amiri under the SIL Open Font License 1.1
(`assets/fonts/LICENSE-*.txt`). Surah names and ayah counts follow the Hafs ʿan ʿAsim (Kufi) count.

The Quran text (`assets/quran/quran-uthmani.txt`) is **not** under the MIT licence. It is a verbatim
copy of the Tanzil Quran Text (Uthmani, version 1.1), © Tanzil Project, [tanzil.net](https://tanzil.net),
Creative Commons Attribution 3.0; it may be copied but not changed, and its notice stays in the file.
Juz, ḥizb and rubʿ boundaries come from the [Tanzil.net](https://tanzil.net) Quran metadata (CC-BY).
