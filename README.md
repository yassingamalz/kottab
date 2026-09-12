# Kottab — كُتّاب | Quran Memorization Planner

**رفيقك في حفظ القرآن** — *Your companion for Quran memorization*

[![Flutter](https://img.shields.io/badge/Flutter-3.29-blue.svg)](https://flutter.dev)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Android-lightgrey.svg)](#building)

Kottab is an Arabic, offline, privacy-first Android app that plans and tracks Quran memorization.
It splits the Quran into **798 fixed verse sets**, tells you every day what to memorize and what to
review, and adapts the review schedule to how well each sitting went. It does **not** display the
Quran text — memorize from your mushaf and let Kottab keep the plan.

## Status

**Rebuilt for production on 2026-09-11** (branch `feat/production-ready`). The memorization engine,
storage and every screen were rewritten after a full audit; `flutter analyze` reports no issues and
92 tests cover the engine, the providers, the UI flows, an eight-day walkthrough replayed through
the real screens and 50 golden images of every screen (see
[docs/05-TESTING.md](docs/05-TESTING.md)). Remaining before a store release: verify the plugins on a
device (notifications, backup share/import) and sign the release — see
[docs/04-WHAT-IS-MISSING.md](docs/04-WHAT-IS-MISSING.md) § "Still open".

## The method

Every day has three lanes (the classical سَبَق / سَبَقي / مَنزِل):

| Lane | What it contains | Setting |
|------|------------------|---------|
| **حفظ جديد** — new | The next sets in mushaf order, as many as fit the daily ayat target | آيات جديدة يوميًا (1–30) |
| **مراجعة قريبة** — recent | Everything inside the rolling window of the last *N* memorized ayat, reviewed **every day** | حجم مجموعة المراجعة (5–50 ayat) |
| **مراجعة بعيدة** — old | Sets that left the window, scheduled with SM-2: first after the cycle, then at growing intervals (max 60 days); a failed review brings a set back the next day | دورة المجموعة القديمة (1–30 days) |

You rate each sitting from 0 to 100 % in 10 % steps. A set becomes **محفوظ** after three consecutive
reviews at 70 % or better; a review under 50 % resets the count (and demotes a memorized set).

## Features

- Home: today's plan with lane rings and completion, weekly rings, activity timeline, achievements
- Surahs: all 114 surahs, every verse set with its status, graduation progress and next review; tap any set to record it
- Session sheet: ranges snap to set boundaries, one sitting can cover several sets, engine-suggested lane, notes
- Schedule: today plus a six-day projection, with the three algorithm settings
- Statistics: Quran %, streaks, days active, sessions per weekday, most-reviewed set; full history; 10 achievements
- Search over surahs, sets and sessions with Arabic-aware matching and persisted history
- Daily reminder notification and achievement toasts (local, no server)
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
   storeFile=upload.jks
   storePassword=…
   keyAlias=upload
   keyPassword=…
   ```
3. Bump `version:` in `pubspec.yaml`, then `flutter build appbundle`.

Without `key.properties`, release builds are signed with the debug key so `flutter run --release` still works.

## Project structure

```
lib/
├── data/         static Quran metadata + verse-set division; SharedPreferences repository, migration, backup document
├── models/       VerseSet, MemorizationSession, AppSettings, User/DailyProgress, DailyPlan, Statistics, Achievement
├── services/     memorization rules (graduation, SM-2), scheduler (window + lanes + projection), statistics,
│                 achievements, notifications, backup
├── providers/    AppStore (single source of truth) + thin per-screen providers
├── screens/      home, surahs, statistics, schedule, search, settings, help, onboarding
├── widgets/      home/schedule/surah/session/stats widgets, drawer, shared
└── config/       colours (light/dark), theme, lane styles, error handler
test/
├── engine/       rules, scheduler, store (persistence, migration, backup) — 37 tests
└── widgets/      end-to-end flows at 360×640 in light and dark — 6 tests
docs/             purpose, features, audit, roadmap status, testing, review, architecture
```

## Documentation

| Document | Content |
|----------|---------|
| [docs/README.md](docs/README.md) | Index and summary |
| [docs/07-ARCHITECTURE.md](docs/07-ARCHITECTURE.md) | Current design: decisions, engine rules, storage, platform, build/release |
| [docs/02-FEATURES-AND-USE-CASES.md](docs/02-FEATURES-AND-USE-CASES.md) | Feature status and user flows |
| [docs/04-WHAT-IS-MISSING.md](docs/04-WHAT-IS-MISSING.md) | Roadmap status and the open-items list |
| [docs/05-TESTING.md](docs/05-TESTING.md) | Test suite, gaps, manual device checklist |
| [docs/03-CURRENT-STATE.md](docs/03-CURRENT-STATE.md), [docs/06-FEATURE-REVIEW.md](docs/06-FEATURE-REVIEW.md) | The 2026-09-11 audit of the original build and how each finding was resolved |

## Contributing

Issues and pull requests are welcome at [github.com/yassingamalz/kottab](https://github.com/yassingamalz/kottab).
Please keep `flutter analyze` clean and add tests for engine changes.

## License

MIT — see [LICENSE](LICENSE). Fonts: Cairo and Amiri under the SIL Open Font License 1.1
(`assets/fonts/LICENSE-*.txt`). Surah names and ayah counts follow the Hafs ʿan ʿAsim (Kufi) count.
