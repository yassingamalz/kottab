# 8. Next features

**Requested 2026-09-12 by the owner after the first on-device test; shipped the same day (T1–T10).**
This document is the spec and the task list; the decisions are in § 8.5 and the resulting rules are
folded into [07-ARCHITECTURE.md](07-ARCHITECTURE.md) § 7.3–7.5.

Status legend: ☐ not started · ◐ in progress · ☑ done.

---

## 8.1 Prior knowledge — "what do you already memorize?"

Today every user starts from الفاتحة. A user who already memorizes part of the Quran must be able to
say so, have it counted, review it, and continue from where they are.

### User flow

Runs in onboarding right after the name step, and again at any time from **الإعدادات → ما أحفظه
بالفعل** to correct it.

1. **Question** — «هل تحفظ شيئًا من القرآن؟»
   *لا* → continue exactly as today. *نعم* → step 2.
2. **Checklist of the 114 surahs** — tick every surah you know, fully or partially. Search box, and
   quick picks for whole ajzāʾ (e.g. «جزء عمّ») so the common case is two taps.
3. **«أي هذه السور لا تحفظها كاملة؟»** — the selected surahs appear under «كاملة»; drag a surah
   (long-press) into the «جزئيًا» section, or tap its move button (same result, keyboard/talkback
   friendly).
4. **For every partial surah** — «إلى أي آية تحفظ من سورة X؟». The number is snapped **down** to the
   verse-set boundary the engine works with («ستبدأ من الآية N» is shown live). Al-Baqarah 200 and
   Āl ʿImrān 50 land exactly on set boundaries; Al-Baqarah 205 → 200.
5. **Summary** — total known ayat / % of the Quran, and the starting point («ستبدأ من البقرة ٢٠١»),
   then confirm.

### Engine rules

- **Known set** = every set of a fully-known surah, and the sets up to the entered ayah of a partial
  surah. A known set becomes `memorized` (streak 3, `memorizedAt` = wizard date) with a
  `priorKnowledge` marker so it can be told apart from material the app took the user through.
- **Starting point** = the first not-known set in mushaf order (Al-Baqarah 201 in the example). The
  *new* lane continues from there.
- **First-day review** = the last `reviewWindowVerses` ayat before the starting point are seeded into
  the rolling window (Al-Baqarah 181–200 with the default 20). They are reviewed daily like any
  window material and leave the window as new sets arrive — "repeat the configured amount on day one".
- **Reaching a surah with known sets later** (Āl ʿImrān 1–50 after finishing Al-Baqarah, even a year
  later): the *new* lane skips the known sets and continues from the first unknown one (Āl ʿImrān 51);
  on that first day the known sets are put on the plan as a review ("repeat what you entered").
  How much per day → open question Q2.
- **Other known material** (fully-known surahs, and partial surahs not yet reached) → open question Q1.
- **Correcting from settings**: the wizard is re-run pre-filled with the current answers. Sets newly
  marked known → memorized as above. Sets un-marked → back to *not started* (their sessions stay in the
  log); the correction is the user's word and wins over the app's state.
- **Statistics** count known ayat as memorized immediately («محفوظ من القرآن»), surah rings and the
  «محفوظ» chips follow; achievements based on memorized ayat/surahs do **not** unlock from prior
  knowledge alone (they reward work done in the app) — see Q3.

### Storage

`kottab.v1.prior_knowledge`: `{ version: 1, updatedAt, surahs: { "2": 200, "3": 50, "1": 7, … } }`
(value = last known ayah; a full surah stores its ayah count). Kept separately from the sets so the
wizard can be re-run and the backup document carries it.

## 8.2 Pace — ayat per day or a share of a ḥizb

Today the daily new-material target is 1–30 ayat. Many memorize by the muṣḥaf's markers instead:
a quarter, half, three quarters or a whole ḥizb per day.

- Setting `pace`: **ayat** (1–30, as now) **or** **rubʿ al-ḥizb** count 1–4 (¼ · ½ · ¾ · حزب كامل).
- With the ḥizb pace, the day's new portion runs from the current position to the *k*-th next rubʿ
  marker, rounded to whole verse sets (the set crossing the marker is included), so a day's portion
  ends where the muṣḥaf's marker is, not at an average ayah count.
- Data: the 240 rubʿ al-ḥizb starts from the Tanzil Quran metadata (CC-BY, © Tanzil.info) — bundled
  as a Dart table, credited in «عن التطبيق».
- Asked in onboarding («كيف تريد أن تحفظ؟») before the prior-knowledge question, and editable in the
  schedule tab's algorithm settings where «آيات جديدة يوميًا» is today.

## 8.3 Haptic feedback

Short, meaningful vibrations so the app feels responsive:

| Moment | Feedback |
|--------|----------|
| Session saved | medium impact |
| Today's plan completed | success pattern (two impacts) |
| Achievement unlocked / set memorized | success pattern |
| Quality step, lane chip, checklist tick, drag-drop | selection click |
| Destructive confirmation (reset, import) | heavy impact |

Uses Flutter's `HapticFeedback` (no plugin). Master toggle «الاهتزاز عند التفاعل» in الإعدادات → المظهر;
respects the device's own haptics setting automatically.

## 8.4 Tasks

| # | Task | Status |
|---|------|--------|
| T1 | Rubʿ al-ḥizb table (`lib/data/quran_divisions.dart`) + tests (240 entries, juz alignment, monotonic) | ☑ |
| T2 | Haptics helper + setting toggle + hooks (session saved, plan complete, achievement, selectors) | ☑ |
| T3 | `AppSettings.paceUnit`/`rubPerDay` (existing `dailyVerseTarget` kept for the ayat unit), scheduler `newVerseTarget()` + reach-the-marker fill | ☑ |
| T4 | Pace UI: onboarding step «كيف تريد أن تحفظ؟» + schedule settings unit switch (`PaceSettings`, `SettingsChoice`) | ☑ |
| T5 | `PriorKnowledge` model + repository key + backup export/import | ☑ |
| T6 | Engine: `PriorKnowledgeService.apply` (known → memorized, window seed, staggered old lane, corrections), reach prompt + repeat queue in `Scheduler`/`AppStore` + tests | ☑ |
| T7 | Wizard screens: surah checklist (search, juz quick picks) → full/partial drag-drop (+ move button) → per-surah ayah → summary (`PriorKnowledgeWizard`) | ☑ |
| T8 | Onboarding question step, settings entry «ما أحفظه بالفعل», reach popup (`ReachPromptHost`) + integration tests and goldens | ☑ |
| T9 | Stats/rings count prior sets; «محفوظ مسبقًا» chip; existing achievements app-only; badges «بداية من رصيد», «خمسة أجزاء», «نصف القرآن» | ☑ |
| T10 | Docs 07/05 fold-in, FAQ section «ما أحفظه بالفعل» + ḥizb question, tutorial page «ابدأ من حيث وصلت», Tanzil credit in «عن التطبيق» | ☑ |

Order: T1 → T2 → T3 → T4 → T5 → T6 → T7 → T8 → T9 → T10. T1–T2 need no product decisions; T6/T7/T9
wait for the answers in § 8.5.

## 8.5 Open questions → decisions (answered 2026-09-12)

| # | Question | Decision |
|---|----------|----------|
| Q1 | Known material that is *not* the starting surah (fully-known surahs; partial surahs not yet reached): review it only when the new lane reaches it, or also put it in the spaced (SM-2) cycle right away? | **Spaced cycle now + repeat on reach.** Prior sets enter the old lane immediately with staggered due dates at the review-window pace (≈ 20 ayat/day), seeded as well-known (SM-2 repetition 1, interval 30 days → next interval hits the 60-day cap), so the initial pass is spread out and later passes are every ~2 months. |
| Q2 | The repeat when reaching a surah with known ayat: how much, when? | **Ask the user with a popup** the day the new lane reaches such a surah: «راجع ما تحفظه أولًا» queues the known sets as review tasks at the review-window pace and pauses new material until the queue is done; «تابع الحفظ الجديد» skips the repeat (the sets stay in the spaced cycle). Asked once per surah; the answer is stored; re-running the wizard asks again for surahs whose range changed. The starting surah never asks — its repeat is the window seed. |
| Q3 | May prior knowledge unlock achievements? | **No for the existing ones** (they reward work done in the app; prior sets are excluded from their counts). **Yes for new "past" badges**: «بداية من رصيد» (entered prior knowledge), «خمسة أجزاء» (five complete ajzāʾ, any source), «نصف القرآن» (fifteen complete ajzāʾ, any source) — a juz-ʿAmma badge was dropped because «جزء عمّ» already exists. |
| Q4 | Ḥizb pace: end at the muṣḥaf's rubʿ markers or an average ayah count? | **Muṣḥaf markers**, rounded up to whole verse sets. |

Assumptions taken without asking (say so if wrong): partial-surah input snaps *down* to the set
boundary; ḥizb pace ends at the muṣḥaf's rubʿ markers (not an average ayah count); un-marking in the
settings wizard resets those sets to *not started*; drag-and-drop has a tap alternative.

## 8.6 Coordination

A parallel session (`claude/test-gold-integration-92eea6`) is writing integration and golden tests.
The onboarding flow, the schedule-tab settings and the settings screen change under this feature;
goldens of those screens will need re-recording after T4/T7/T8 land. Engine tests are additive.
