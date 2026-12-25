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

---

## 8.7 Second on-device round — four fixes (requested 2026-09-12, shipped the same day)

The owner's second test on the phone asked for four corrections and a product review ("no new
features unless clearly necessary for the core purpose"). Spec, decisions and tasks in one place;
the resulting rules are folded into [07-ARCHITECTURE.md](07-ARCHITECTURE.md) § 7.1 and § 7.3.

### F1 Back arrows follow the RTL layout

Material mirrors `Icons.arrow_back`, `arrow_forward`, `chevron_left` and `chevron_right` with the
text direction. Two places relied on the *unmirrored* glyph: the prior-knowledge wizard drew its
back button with `arrow_forward` (mirrored → pointing left, the wrong way) and every tappable row
(task cards, settings tiles, search results, onboarding choice) used `chevron_left` as its "opens"
affordance (mirrored → pointing right, i.e. *back*). Rule from now on: the back button is Flutter's
own `BackButton` / `Icons.arrow_back` (renders → in RTL); the "opens" chevron is the shared
`ForwardChevron` widget (`Icons.chevron_right`, renders ‹ in RTL, matching «مشاهدة الكل»).

### F2 New material is not forced on every day

`AppSettings.memorizationDays`: the weekdays on which the new lane plans material (`DateTime.weekday`
values; default all seven). On other days the plan has no new tasks — reviews (recent + old) go on
every day, and a set the user starts manually on an off day still shows as that day's done new task.
An empty set is allowed and means "review only". The 7-day projection follows the same rule.
Chosen with seven toggles (السبت … الجمعة) in the pace settings — onboarding step «كيف تريد أن
تحفظ؟» and the schedule tab — and spelled out in the pace label («١٠ آيات يوميًا» / «١٠ آيات في ٥
أيام أسبوعيًا» / «مراجعة فقط، بلا حفظ جديد»).

### F3 One task per continuous range — no 10 + 10

*Problem.* The 20-ayah review group appeared as two 10-ayah cards, and every sitting was recorded set
by set. *Rule.* The plan's unit is now a **group** (`PlannedTask.sets`): the maximal run of
contiguous verse sets of one surah, in one lane, with the same done state. A group never crosses a
surah; with the ḥizb pace it never crosses a rubʿ; old-lane groups in the ayat pace close once they
hold the review-group size (so a late catch-up is served in review-group-sized cards, not one 60-ayah
card). The card shows the group range («البقرة ١-٢٥ · مراجعة قريبة · ٢٥ آية»); tapping it records one
session over the whole group (the range stays editable in the modal, so part of a group can still be
recorded on its own — the plan then shows the done part and the rest as two groups). Verse sets stay
the unit of state, of manual recording and of the Surahs tab.

*New-lane rounding (ayat pace).* With sets of uneven size (see F4) the day's portion is the run of
not-started sets whose total is **closest** to the target (ties → fewer; at least one set when nothing
was started today), instead of "sets that fit".

### F4 The ḥizb pace follows the muṣḥaf's rubʿ boundaries exactly

*Problem.* Sets were cut every 10 ayat, so a "quarter" ran to the next set boundary past the marker
(2:1–30 for a rubʿ that ends at 2:25), and the 20-ayah window split a rubʿ arbitrarily.

*Division.* Every surah is first cut at the rubʿ al-ḥizb starts inside it (Tanzil table), and each
piece is then split into equal parts no longer than the surah's set size (10 ayat for surahs over
50 ayat, 5 up to 50, the whole surah up to 10). 887 sets (was 798); Al-Baqarah starts 1–9, 10–17,
18–25 | 26–34, 35–43 | …; the 1-ayah sets of the old division are gone (73:20 remains one set: a
rubʿ starts at that ayah). Every rubʿ is therefore a union of whole sets and the ḥizb pace fills the
day's portion exactly to the marker.

*Window in rubʿ.* With the ḥizb pace the review group is measured in quarters:
`AppSettings.reviewWindowRubs` (1–4, default 1 «ربع حزب»): the window holds every started set of the
N most recently started rubʿ. Prior knowledge seeds the last N rubʿ before the starting point, spreads
the rest N rubʿ a day, and the reach-prompt repeat serves N rubʿ a day. (`reviewWindowVerses` keeps
its role for the ayat pace.)

*Stored ids.* `kottab.v1.sets`, backups and the legacy key lists may hold ids of the old division; on
load a set whose id no longer exists is remapped onto the new sets it overlaps (the state with the
largest overlap wins), so no progress is lost.

### Decisions taken without asking (say so if wrong)

| # | Decision |
|---|----------|
| D1 | Memorization days are weekdays (a set), not "every N days" or "N days a week" — that is how people plan (e.g. no new material on Friday), it needs no anchor date, and the projection stays exact. |
| D2 | Zero memorization days is a valid "review only" mode rather than an error. |
| D3 | Groups are cut at the review-group size only in the **old** lane of the ayat pace; the new and recent lanes are exactly the user's own amounts (daily target, review group) and are never sub-divided. |
| D4 | The ḥizb-pace review group defaults to **one** rubʿ; with the ayat defaults (10 a day, window 20) a set gets two recent reviews, with the ḥizb defaults a rubʿ gets one — the ḥizb units are already two to three times larger. |
| D5 | Set pieces inside a rubʿ segment are split **evenly** (25 → 9 + 8 + 8) instead of greedily (10 + 10 + 5), so day-to-day portions stay even; the ayat target is therefore approximate (about 8–9 a day for «١٠ آيات» in Al-Baqarah). Q4 of § 8.5 ("rounded up to whole verse sets") is superseded. |
| D6 | Session records (`setIds`, ranges) are left as written; only set *state* is remapped. |

### Tasks

| # | Task | Status |
|---|------|--------|
| U1 | `ForwardChevron`; wizard back button; every `chevron_left` affordance | ☑ |
| U2 | `memorizationDays` setting, engine gate, weekday toggles (onboarding + schedule), pace label | ☑ |
| U3 | Rubʿ-aligned division, id remap on load/import/legacy, division tests | ☑ |
| U4 | `PlannedTask` groups, `Scheduler` grouping + closest-fit new lane, UI cards/preview/modal, harness | ☑ |
| U5 | `reviewWindowRubs`: window, prior-knowledge seed/spread, repeat chunk, settings stepper, reach prompt text | ☑ |
| U6 | Tests rewritten for the new division and groups; goldens re-recorded; docs 07/05, FAQ, tutorial, README | ☑ |

## 8.8 Four engine rules and the redesign (decided and built 2026-12-22)

The owner chose from side-by-side screens and answered four open engine questions.

### Engine rules

| # | Question | Decision | How |
|---|----------|----------|-----|
| E1 | Do several reviews on one day all count? | "Count, with a low value" | The first session of a day counts 1; each further good one 1/4 (`MemorizationRules.repeatsPerReview = 4`, `VerseSet.repeatCount`). The day a set is started already has its session. A failure clears both. SM-2 takes one step a day; a failed repeat still resets it. |
| E2 | A target of 1–7 ayat when sets hold 5–10 | "Show the real minimum" | `Scheduler.realDailyVerses`: the average of the next ten portions, shown under the stepper when it differs from the target. Sets are unchanged. |
| E3 | First pass over 30 known juz (about ten months) | "Let the user choose" | Wizard summary: 30/60/90/180 days when shorter than the usual pace, with the ayat a day. Stored as `priorKnowledge.firstPassDays`; changing it schedules again only sets never reviewed. |
| E4 | After 14 days off, everything is due at once | "A daily cap" | `Scheduler.oldReviewCap` = 2 review groups + 3 daily targets + 1/20 of the ayat in the old lane (1/40 for prior knowledge) + the pace of a running first pass. Sets are taken by due date until the cap is reached; Home says how many ayat moved on. |

E4 in simulation (280 days, seven settings): a normal day never reaches the cap; after 14 days off the
backlog is gone in four to eight days, at about twice to three times the usual old review. The cap reads
nothing that recording changes, so the day's plan stays fixed.

### Look

The rich proposal, everywhere: the emerald header with an Islamic star lattice, white cards on ivory, gold
accents. The owner found the first thin-line icons too plain and asked for ChatGPT's own pictures: 33
icons on pale eight-pointed stars, 13 gold medals, the open book and the lattice (`Art`), kept light to
the eye: pale badges without outline, a low-contrast lattice. The ring on Home is 112 dp. Today's tasks come
right after it.

### Fixes

- Wizard: a partial surah without an amount is asked for (it used to be dropped silently); surahs of a
  single set cannot be partial; full names; Back goes to the previous step (also in onboarding).
- Count forms follow the last two digits («٢٠٩ آيات», «٠ من مهمة واحدة»).
- White notification icon; the + button leaves while scrolling down; the technical chips and the drawer
  entries that repeat the bottom tabs are gone.

## 8.9 Recitation mistakes (decided and built 2026-12-22)

Asked for by the owner: mark the word or letter where a mistake happened, pick the mistake from a list with
free text always possible, and see at the next repetition whether it came back or is corrected. The design as
built is docs/07 § 7.8.

| Question | Decision |
|---|---|
| Quran text in the app? | **Yes**, the Tanzil Uthmani text (Ḥafṣ, 1.1), verbatim, in Amiri; this reverses the earlier choice of no text |
| When is a mistake corrected? | After **3 correct repetitions on 3 different days** |
| Influence on plan or quality? | **None**; only the number is shown |
| "A letter can have 2 mistakes" | Two different kinds; how often each happened is written beside it |
| Earlier mistakes not marked again | **Asked** after «إنهاء», with «الباقي صحيح» for all the rest |
| Earlier marks before reciting | The number at once, the places when the text is uncovered («أخفِ النص») |
| Also (owner, same day) | **A replaced word**, with what was said instead, and **a part forgotten as a whole** (first word → last word, or the number of an ayah) |

The text was compared on 2026-12-22 with quran.com (same letters in all 6 236 ayat) and with a third-party
copy of the King Fahd Complex data (same letters in 6 232; the other four differ in spacing or in how the
hamza is encoded). Sukūn, madda and pause signs were not compared with the latter. The King Fahd font is not
used: its notice asks for written approval.

Taken without asking (say so if wrong): marks are kept per day and saved at once instead of with the
session; a letter-for-letter kind was added; no label جلي/خفي; Amiri rather than Amiri Quran; no checksum
at run time (Android already refuses a changed APK), only in the tests.

Later, if missed: a suggested quality, sharing the weak spots with a teacher.

## 8.10 A full test as a user (2026-12-22)

All features were tried in many combinations: order of recording, breaks, every weekday choice, screen sizes,
random taps. Fixed, each with a test that failed before:

| Found | Now |
|---|---|
| Ḥizb pace: recording a later surah planned up to 227 tasks for today; the second quarter first brought a third | The portion is measured from the first set not started this morning |
| Recording one old review could move another out of today (daily cap) | A set reviewed today keeps its place in the queue |
| Confirming the wizard again undid today's review and dropped a running repeat | Both stay; a surah whose range changed is still asked again |
| Weekly ring different from Home after a change of pace or prior knowledge | Today's entry follows the plan |
| Skipped days: wrong number during a repeat, missing after midnight with the app open or after an import | Closed first, with the plan they had |
| Badges of prior knowledge got a new date every day | The date is kept at once; the next session still announces them |
| Wizard search without «٣٦» or «الاعراف»; search history left after a reset; onboarding kept a name taken back and lost the pace on «تخطي»; «١ سور»; a 25-digit amount | Fixed |
| Overflow at 320 px, with the keyboard in the wizard, in split screen | Fixed; while searching, the wizard shows only the field and the results |

**Decided by the owner (what counts as memorized), same day:** (a) confirming the wizard again touches only the
surahs whose answer changed, so a forgotten prior set stays forgotten. (b) Marking a surah that is in progress
and unmarking it gives it back the progress it had; this replaces the reset to *not started* of § 8.1.

Left as they are: statistics count reviews by the label the user chose; a daily amount above the review
group leaves part of yesterday's material without a near review; a session cannot be edited.

---

# Before the store: four features (asked for on 2026-12-25)

## 8.11 A reminder only when something is left ☑

*Problem.* One notification repeated every day with a fixed text, also when the day was done or had no tasks.
A scheduled notification runs no code when it appears, so it cannot look.

*Rule.*

- Each of the next **14 days** (today included) whose plan has something left gets its own dated notification.
  Its text is that day's plan *if the app is not opened until then*, which can be computed exactly
  (`AppStore.planIfUntouched`, the same rule that fills in skipped days).
- Nothing left, or no tasks that day: no notification.
- Everything is written again after a session, a change of plan, day, settings or prior knowledge, an import, a
  reset, and whenever the app comes back to the front (clock and time zone).
- **After the last dated day**: one gentle reminder a week, without numbers, until the app is opened. None if no
  day would have a task (review only with nothing to review).
- On screen already: the last task takes it down; a part done changes its text silently; one swiped away
  stays away. It leaves by itself at midnight (one hour at least), so days away do not pile up.
- The repeating notification of 1.0.0+1 (id 1) is cancelled at the first start of the new version.

| Case | Text |
|---|---|
| Nothing recorded yet | «وردك اليوم: حفظ جديد ومراجعتان» |
| Only reviews left | «بقيت لك مراجعتان اليوم» |
| Only new material left | «بقي لك الحفظ الجديد اليوم» |
| Both left | «بقي لك اليوم الحفظ الجديد ومراجعتان» |
| Weekly | «وردك في انتظارك متى تيسّر لك. ابدأ ولو بالقليل.» |

*Known limits.* After an update from the store the old reminder still comes until the app is opened once.
A phone that was off for days shows the missed ones together when it starts. After a flight the hour is that of
the old time zone until the app is opened. On Android 7 and older the notification does not leave at midnight.

## 8.12 When will I finish? Forecast and encouragement ☑

Accepted by the owner on 2026-12-25 (`services/forecast_service.dart`, `services/milestones.dart`).

**Two forecasts, never mixed.** Both are about finishing the *first* memorization, not about «محفوظ».

- *By the plan*: a simulation set by set with the scheduler's own portions, in the chosen order, over the
  memorization days, after a running repeat. Not `remaining ÷ realDailyVerses`: that is the average of the next ten
  portions only. From the engine, every day a memorization day:

  | Amount | Al-Baqarah | Juz ʿAmma | Quran |
  |---|---|---|---|
  | 3 ayat | 36 days | 118 | 887 |
  | 5 ayat | 36 | 118 | 883 |
  | 10 ayat | 34 | 60 | 708 |
  | 15 ayat | 18 | 39 | 414 |
  | 20 ayat | 15 | 29 | 323 |
  | ¼ ḥizb | 20 | 8 | 240 |

- *By what I did*: ayat started for the first time in the last 28 days (prior knowledge aside) ÷ the calendar days,
  rest days included. Shown after 14 days of use with new material on at least 4 of them, else left out.
- Rounded, always with «نحو»: days up to 2 weeks, weeks up to 2 months, months up to 18, then half years. No dates.
- Review only, or new material paused: no forecast, a line says why.

**Where**: at the top of the plan page, where it follows every change of the settings below it; above the button of the
first-run pace step; before confirming an order; in the statistics (both forecasts); one line for the surah in progress
in the Surahs tab; one line once the day is done. Not in the header of Home. The past pace is shown in the statistics only.

**Milestones**, only the greatest one of a recording: Quran › juz › surah › ḥizb › half a surah (from 100 ayat) › rubʿ. In
the message after saving, and on the "day done" card (several short surahs of one day are named together); no system
notification. "Reached" means every set was memorized once, not «محفوظ». After three days or more away:
«أهلًا بعودتك! ابدأ بما تيسّر لك اليوم.», without the number of days.

**Quoted texts**: none without the owner's approval.

## 8.13 Where to start and in which order ☑

**Owner's decisions (2026-12-25):** all the recommendations accepted, with these precisions: what follows the chosen part
is *recommended* by the app (the rest of the muṣḥaf) and asked, not imposed; what is recorded today is never re-ordered;
changing the order in the middle of a surah asks whether to finish it first or to leave it now.

Choices: muṣḥaf order (default) · Al-Baqarah then Juz ʿAmma · Juz ʿAmma first (from An-Nas, or from An-Nabaʾ) · from a
surah, juz or ayah · chosen surahs in the user's order.

- An order (`models/memorization_order.dart`) is a *sequence of all 887 sets*; inside a surah the ayat always go up.
  What was not chosen follows in muṣḥaf order, so the plan never runs dry. "From ayah N" starts at the set that holds
  it; what comes before goes to the end.
- Only the new lane reads it. Window, old lane, cap, states and sessions do not.
- Stored in `settings` as `newOrder`; missing or unreadable = muṣḥaf order, so old data and backups behave as before.
- `startsOn` + `previous`: once new material of today is recorded the change begins tomorrow, and a day already gone is
  closed with the order it had. `finishFirst`: the surah in progress, put before the new order.

| Place that assumed muṣḥaf order | Now |
|---|---|
| `_newPortionStart`, `nextNewSets`, `realDailyVerses` | walk the sequence |
| `nextNewSetsToMarker` | counts quarters along the sequence (same result as before in muṣḥaf order, tested); outside it a surah of up to 30 ayat with a marker inside (Al-ʿAdiyat) is not cut |
| `buildPlan`, `buildWeek`, `planIfUntouched` | the order of the day planned; new tasks are listed in it |
| `PriorKnowledgeService.apply` (start, window seed) | first unknown set of the sequence; the seed walks back along it |
| `pendingReachPrompt`, `SessionProvider.startSession` | unchanged |

**Screens:** «خطة الحفظ» (first row of the schedule tab, and in the settings) now holds the order, the amount, the days and
the review settings that were at the bottom of the schedule tab. «ترتيب الحفظ» shows where the choice starts and where it
goes on before it is confirmed. First run: a third answer, «لا، وأختار من أين أبدأ».

**Second opinion (ChatGPT, on the mock-ups).** Taken: «ترتيب الحفظ» as the name, the actual next place before
confirming, a clearer من الناس / من النبأ control with a note that ayat always go up, the wording of the question in the
middle of a surah, the forecast by past pace only in the statistics. Refused: removing «أغيّر خطتي» from the station (the
owner asked for it), «ورد اليوم» for «مهام اليوم» (the word used everywhere else), «حفظت» for ayat only begun (they are
not «محفوظ» yet), «القرآن الكريم كاملًا» and other longer forms that do not fit at 1.3×.

## 8.14 The station at the end of a surah ☑

Accepted by the owner on 2026-12-25 (`widgets/plan/station_sheet.dart`, `AppStore.pauseNew/resumeNew`).

A sheet on Home: congratulation, then *go on* (default) · *review only for now* · *start elsewhere* · *change my plan*.

- «Finished» = the last set of the surah was recorded for the first time.
- Shown once; closing it means going on. Kept (`stationSurah`) until shown, so a killed app does not lose it. At most
  one a day (`stationShownOn`). Never over another page or the session sheet. Before the reach prompt of § 8.1.
- Short surahs (inside one quarter): only a line on the "day done" card. The station comes at the end of the chosen part,
  where the rest of the muṣḥaf is proposed and the user is asked.
- Setting «عند إتمام سورة»: ask me · go on (`askAfterSurah`).
- *Review only*: new material stops (`newPaused`) until the user resumes, on Home or on the plan page. The usual reviews
  go on, and the user may tick surahs to repeat whole (the finished one is ticked): `repeatQueue`, one review group a day,
  from tomorrow when something was recorded today (`repeatQueuedAt`). Resuming early drops what is left of the repeat.
- **Engine rule changed, with the owner's consent**: a review of the repeat queue takes a spaced-repetition step
  (`Scheduler.advancesSpacing`), also for the repeat of § 8.1. Before, everything repeated came due again right after. Sets
  in the window still take none.
- The one ayah shown (54:17) is read from the bundled Tanzil text. No hadith.

**One place for all of it**: the page «خطة الحفظ» (forecast, order, end of a surah, pause, amount, days), opened from the
top of the schedule tab, from the settings and from the station. The plan settings at the bottom of the
schedule tab move there.
