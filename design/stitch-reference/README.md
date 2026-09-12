# Kottab — UI reference set for Google Stitch

Every screen of the current app, rendered from the golden-test scenarios at **3× (1080 px wide)**
instead of the 360 px goldens in `test/golden/goldens/`, so a design tool can actually read the
Arabic labels. Generated 2026-09-12 from `main` (`c31fd54`) with `_tools/stitch_export_test.dart.txt`.

- Logical size 360×640 (the golden phone), text scale 1.0, light theme unless the name says `_dark`.
- Data state: morning of day 4 of the canonical walkthrough (user ياسين, 3-day streak, one new set +
  two recent reviews) — except `12_…day8…` (all three lanes) and `42_…` (prior-knowledge popup).
- `_overview_contact_sheet.png` shows all 37 phone-sized shots on one sheet — use it to pick.
- `full-page-slices/` cuts the five tall full-page captures into 1080×1920 parts (160 px overlap).
  Upload the parts, not the tall originals: Stitch/Gemini downscale a 1080×9690 image until nothing
  is legible.

## Which images to use in Stitch (priority order)

Stitch takes image references only in **Experimental mode**, which has a small monthly quota
(third-party reviews in 2026 report ~50 generations/month vs 350 in Standard mode, and note that
designs generated *from images* may not export to Figma). Spend those on the screens that define the
product; describe the rest by text against the brief below.

| # | Screen | File(s) | Why it matters |
|---|---|---|---|
| 1 | Home (today) | `10_home_viewport`, `11_home_full` (+ slices) | The product. Hero ring, three lane counters, week strip, task cards, streak/memorized tiles, activity feed, achievements strip, FAB |
| 2 | Home with all three lanes | `12_home_full_day8_three_lanes` (+ slices) | Green / blue / purple cards together; this is the colour system in use |
| 3 | Home, day complete | `13_home_done_tomorrow` | The "all done" state and the «مهام الغد» (tomorrow) preview |
| 4 | Record-session modal | `24_session_modal_top`, `25_session_modal_bottom`, `26_session_modal_old_review` | The one form in the app: lane picker, surah + verse range dropdowns, set-snapping hint, quality slider, notes, حفظ/إلغاء |
| 5 | Schedule tab | `21_schedule_viewport`, `22_schedule_full` (slices 1–6) | 7-day plan, per-day task groups, the pace/window/cycle steppers, "how it works" explainer |
| 6 | Surahs tab | `15_surahs_viewport`, `16_surahs_full` | Surah accordion with set rows: status chips «قيد الحفظ» / «لم يبدأ بعد», progress rings |
| 7 | Stats tab | `18_stats_viewport`, `19_stats_full` | Overview ring, streak tiles, review stats, weekday bar chart |
| 8 | Onboarding | `01`–`05` | Tutorial, name, pace (ayat / ḥizb quarters), prior-knowledge question |
| 9 | Prior-knowledge wizard | `06`–`09` | Pick surahs (juz chips, search, checklist) → partial/complete → amounts → summary |
| 10 | Dark theme | `14`, `17`, `20`, `23`, `27`, `29` | One per tab + modal + drawer; enough for Stitch to derive the dark palette |
| 11 | Drawer | `28_drawer` | Green profile header, menu, dark-mode switch |
| 12 | Settings | `30`–`33` | Hub + appearance + notifications + data/backup |
| 13 | Secondary | `34_achievements`, `35_activity_history`, `36_weekly_detail` | Badge grid with locked/unlocked, history timeline, 7-day summary |
| 14 | Search | `37`, `38` | Empty state and results |
| 15 | Help | `39_help`, `40_faq`, `41_about` | Static content screens |
| 16 | Reach popup | `42_reach_prompt_dialog` | Dialog «وصلت إلى سورة آل عمران» with the two decisions |

Notes on what the captures show:
- `32_settings_notifications` shows an "unavailable on this device" banner — there is no notification
  plugin under `flutter test`; on a phone that banner is absent.
- `37_search_empty` / `02_onboarding_2_name` show a static text cursor (deterministic in tests).

## Brief to paste into Stitch (with the images)

Use this as the project/theme description so the generated screens keep the app's identity.

```
App: كُتّاب (Kottab) — an Arabic-only, right-to-left, offline Quran-memorization PLANNER for
Android (and iOS). No Quran text, no audio, no accounts. Every day has three lanes of tasks:
  • حفظ جديد (new memorization) — green  #059669 on tint #D1FAE5, icon: bolt
  • مراجعة قريبة (recent review) — blue   #0EA5E9 on tint #E0F7FF, icon: refresh
  • مراجعة بعيدة (old review)    — purple #8B5CF6 on tint #F3E8FF, icon: history
Accent for streak/warning: amber #F59E0B on #FEF3C7.

Layout language: Material 3, RTL. App bar: title centred, menu (hamburger) on the right,
search on the left. Bottom navigation, 4 tabs right-to-left: الرئيسية · السور · الإحصائيات · الجدول.
Floating action button (+) bottom-left, brand green, circular. Cards: white on #F9FAFB background,
radius 16, no elevation, 1 px border #E5E7EB. Buttons: filled brand green, radius 12; pill chips
radius 100. Text: Cairo (UI), Amiri only for Quranic text. Eastern Arabic digits (٠١٢٣٤٥٦٧٨٩).
Text colours #111827 / #6B7280 / #9CA3AF. Dark theme: background #111827, card #1F2937,
border #374151, text #F9FAFB / #D1D5DB.

Home screen sections (top to bottom): greeting + date + streak chip; progress ring "٪ of today's
tasks"; three lane counters; week strip (7 circles = the last seven days ending today, done days
ticked); «مهام اليوم» task
cards (lane icon, set label e.g. البقرة ٢١-٣٠, lane name + verse count, chevron); two tiles
«محفوظ» (memorized ayat) and «التتابع» (streak); «النشاط الأخير» timeline; «الإنجازات» strip.
A verse set is the unit everywhere: "سورة start-end" (10 ayat, 5 for short surahs, whole surah ≤10).

Keep: three-lane colour semantics, RTL, Cairo, all copy in Arabic, 360-px phone width, generous
touch targets, must survive 1.3× system font.
```

Per-screen prompt starters (attach the matching image):
- Home: "Redesign this home screen. Keep every section and its order; make the hero + lane counters
  one card; make the task cards clearly colour-coded by lane; leave room for a done/undone state."
- Modal: "Redesign this bottom sheet for recording a session: lane selector, surah + from/to ayah,
  quality slider 0–100 %, optional notes, primary حفظ button. Must fit 360×640 without scrolling
  the top half."
- Schedule: "Redesign this 7-day plan list: day header with task count, grouped task rows,
  the algorithm settings card with three steppers, and a short explainer."
- Surahs: "Redesign the surah accordion: 114 surahs, each expanding to its verse sets with a
  status chip and a progress ring; support long lists (Al-Baqarah has 29 sets)."

## Regenerating after a UI change

1. Copy `_tools/stitch_export_test.dart.txt` to `test/golden/stitch_export_test.dart` (the `.txt`
   suffix keeps `flutter analyze` away from it here) and run
   `flutter test test/golden/stitch_export_test.dart` (≈20 s, Windows, same fonts as the goldens).
2. Run `python _tools/slice_and_sheet.py` from the repo root for the slices and the contact sheet.
3. Delete the copy from `test/golden/` (it is not part of the suite) and
   `git checkout -- linux macos windows`.

This folder is not tracked by git; commit it, ignore it, or move it as you prefer.
