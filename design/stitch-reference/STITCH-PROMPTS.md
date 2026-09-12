# Stitch prompts for the Kottab redesign

Paste **A** once as the project description (Stitch keeps it as context for every screen), set the
theme as in **B**, then generate screens one at a time with the prompts in **C**, attaching the
image named in each. All prompts are English (Stitch reads it best); the Arabic in quotes is the
real copy of the app and must be kept verbatim.

---

## A. Project prompt (mission + context)

```
PROJECT: كُتّاب (Kottab) — mobile app, Android first then iOS, phone portrait 360×640 logical px,
Arabic only, right-to-left. Redesign of an existing, fully working app: keep every screen, section,
label and flow; change the visual design only.

MISSION: "رفيقك في حفظ القرآن" — your companion for memorizing the Quran. Kottab is a memorization
PLANNER, not a mushaf: it shows no Quran text and plays no audio. The user memorizes from their own
mushaf; the app decides, every day, what to memorize and what to review, and adapts the review
schedule to how well each sitting went (spaced repetition with a moving review window). Philosophy,
in the app's own words: "ورد صغير كل يوم، ومراجعة لا تنقطع، وتثبيت قبل الانتقال" — a small portion
every day, review that never stops, consolidation before moving on. Offline, private (all data on
the device), no accounts, no ads, open source.

CORE MODEL: the Quran is split into 798 fixed verse sets ("سورة start–end", e.g. "البقرة ٢١-٣٠":
10 ayat, 5 for surahs ≤ 50 ayat, whole surah when ≤ 10). Every day has three lanes of tasks —
always shown in this order and always with these colours:
  • حفظ جديد (new memorization) — green #059669, light tint #D1FAE5, icon: bolt
  • مراجعة قريبة (recent review) — blue #0EA5E9, light tint #E0F7FF, icon: refresh/cycle
  • مراجعة بعيدة (old review) — purple #8B5CF6, light tint #F3E8FF, icon: history/clock
Streak and warnings use amber #F59E0B on #FEF3C7. A task is done when the user records a session
(quality 0–100 %). A set becomes "محفوظ" after three good reviews.

TONE: calm, focused, trustworthy, slightly warm; generous whitespace; no illustrations of people;
Islamic geometric hints are welcome but subtle. Never decorative Quran calligraphy as UI chrome.

DESIGN SYSTEM (current, keep unless the new design is clearly better):
Material 3, RTL. App bar: centred title, hamburger menu at the right edge, search icon at the left.
Bottom navigation with 4 tabs, right to left: "الرئيسية" (home) · "السور" (surahs) ·
"الإحصائيات" (stats) · "الجدول" (schedule). Circular green FAB "+" bottom-left (records a session).
Surfaces: background #F9FAFB, cards #FFFFFF, 1 px border #E5E7EB, radius 16, no shadows.
Buttons: filled brand green, radius 12; chips pill-shaped. Text #111827 / #6B7280 / #9CA3AF.
Dark theme: background #111827, card #1F2937, border #374151, text #F9FAFB / #D1D5DB.
Font: Cairo for all UI; Eastern Arabic digits everywhere (٠١٢٣٤٥٦٧٨٩). Must remain readable at
1.3× system font size; minimum touch target 48 px.

SCREENS IN THE APP (all exist today; reference PNGs are attached per screen):
Onboarding: welcome tutorial → name → pace ("كيف تريد أن تحفظ؟") → "هل تحفظ شيئًا من القرآن؟".
Prior-knowledge wizard (4 steps): pick surahs → complete/partial → up to which ayah → summary.
Main tabs: Home (today's plan), Surahs (accordion of 114 surahs and their sets), Stats, Schedule
(7-day plan + algorithm settings). Bottom sheet "تسجيل جلسة" to record a session. Drawer.
Settings (hub, appearance, notifications, data & backup). Achievements. Activity history. Weekly
detail. Search. Help / FAQ / About. Dialog "وصلت إلى سورة …" when the plan reaches a surah the user
partly knows.
```

## B. Theme settings in Stitch

- Primary colour `#059669`; secondary `#0EA5E9`; tertiary `#8B5CF6`.
- Font: **Cairo** (Google Fonts). If the picker lacks it, choose *Noto Sans Arabic* or
  *IBM Plex Sans Arabic* and mention "font family Cairo" in the prompt.
- Roundness: rounded (16 px cards, 12 px buttons, pill chips). No elevation.
- Mode: generate light first, then ask for the dark variant of the same screen (colours above).
- Device: mobile / phone, portrait. Language: Arabic, RTL.

## C. Screen prompts (attach the named image; one screen per generation)

Each prompt starts with the same line so Stitch keeps the context:
`Redesign this existing screen of Kottab (see project description). Keep all content and Arabic
copy; RTL; phone 360×640.`

**1 · Home — `10_home_viewport.png` (+ `11_home_full.png` slices for the rest)**
```
Screen "الرئيسية" (home). App bar: title "كتّاب", menu right, search left. Sections top to bottom:
(1) greeting "مرحبًا ياسين" with the date "الأربعاء، ١٦ سبتمبر" and an amber streak chip "٣ أيام";
(2) hero: large progress ring "٪٠" with "٠ من ٣ مهام" inside, and under it three lane counters —
"حفظ جديد ٠/١" green, "مراجعة قريبة ٠/٢" blue, "مراجعة بعيدة —" purple — plus the line
"محفوظ من القرآن: ٪٠"; (3) "تقدم الأسبوع" with a "مشاهدة الكل" link and a strip of 7 day circles
(last seven days ending today, done days ticked in blue, today highlighted);
(4) "مهام اليوم" with a "٠/٣" counter and one task card per task: lane icon in a tinted circle,
set label "البقرة ٢١-٣٠", subtitle "حفظ جديد · ١٠ آيات", chevron; cards are colour-coded by lane
and get a "done" state (tick, muted) after a session is recorded;
(5) two tiles: "محفوظ" (memorized ayat "٠ آية", "٢٧ قيد الحفظ", progress bar) and "التتابع"
(streak "٣ أيام", "استمر في العمل!", bar); (6) "النشاط الأخير" timeline: lane icon, set,
"راجعت ١٠ آيات (مراجعة قريبة) بجودة ٨٠٪", relative time "منذ ٢٣ ساعة"; (7) "الإنجازات" horizontal
strip of badge rings (unlocked in amber, locked grey with %). Green FAB "+" bottom-left; bottom
navigation. Make the hero and lane counters one confident card; make lane colour instantly readable.
```

**2 · Home, all three lanes — `12_home_full_day8_three_lanes.png` slices**
```
Same home screen on a later day: "مهام اليوم" contains green, blue AND purple task cards together
(e.g. "البقرة ٧١-٨٠ · حفظ جديد", "البقرة ٦١-٧٠ · مراجعة قريبة", "الفاتحة ١-٧ · مراجعة بعيدة").
Show the three lanes distinctly without making the list noisy.
```

**3 · Home, day complete — `13_home_done_tomorrow.png`**
```
Home when every task is recorded: ring "٪١٠٠", counters "١/١ · ٢/٢", all task cards in the done
state, and an extra section "مهام الغد" previewing tomorrow's tasks in muted style. Celebrate
lightly (no confetti); the streak chip reads "٤ أيام".
```

**4 · Record a session (bottom sheet) — `24_session_modal_top.png`, `25_session_modal_bottom.png`**
```
Bottom sheet "تسجيل جلسة" with a close ✕. Fields in order: "نوع الجلسة" — three selectable cards
"حفظ جديد" (bolt), "مراجعة قريبة" (refresh), "مراجعة بعيدة" (history), the selected one tinted in
its lane colour; "نطاق الآيات" — dropdown "السورة" ("٢. البقرة") and two dropdowns "من الآية" /
"إلى الآية"; helper text "تُقسم السورة إلى مجموعات ثابتة: اختر بداية ونهاية على حدود المجموعات."
and an info pill "مجموعة واحدة · ١٠ آيات"; "جودة الحفظ/المراجعة" with the value "٪٨٠" and a
slider in 10 % steps, with a short verdict line under it ("جيد — تُحتسب في التثبيت");
"ملاحظات (اختياري)" text area; footer buttons "حفظ" (filled, coloured by the chosen lane) and
"إلغاء" (outlined). The upper half (type + range) must fit without scrolling on 360×640.
```

**5 · Same sheet, old-review lane — `26_session_modal_old_review.png`**
```
The same bottom sheet pre-filled from a purple task: "مراجعة بعيدة" selected, surah "١. الفاتحة",
range ١–٧, and the "حفظ" button in purple. Show how the lane colour carries through the form.
```

**6 · Schedule — `21_schedule_viewport.png` + `22_schedule_full.png` slices 1–6**
```
Tab "الجدول", title "جدول المراجعة". A vertical list of 7 day cards: header with the day name
and date ("الأربعاء، ١٦ سبتمبر"), a task counter "٣ مهام", and an "اليوم" pill on the first
card (today, green outline); inside, one row per task (lane icon, set label, "حفظ جديد · ١٠ آيات",
chevron). Old-review rows appear from day 5. After the days, a card "إعدادات الخوارزمية":
segmented control "بعدد الآيات | بأرباع الحزب", then three steppers with − / + buttons and a one-line
explanation each: "آيات جديدة يوميًا" (١٠), "حجم مجموعة المراجعة" (٢٠), "دورة المجموعة القديمة"
(٥). Finally an info card "كيف يعمل الجدول؟" with three bullets (new, recent, old lanes explained).
Keep the day cards scannable; today must stand out.
```

**7 · Surahs — `15_surahs_viewport.png` + `16_surahs_full.png`**
```
Tab "السور", title "سور القرآن". Accordion list of the 114 surahs: number badge (Arabic numeral in
a tinted square), surah name "البقرة", meta "٢٨٦ آية · ٢٩ مجموعات", a small progress ring "٪٠",
expand chevron. Expanded surah shows its verse sets as rows: "الآيات ١-١٠", status chip
"قيد الحفظ" (amber) / "لم يبدأ بعد" (grey) / "محفوظ" (green) / "محفوظ مسبقًا" (prior knowledge),
subtitle "١ مراجعة · آخر جلسة: أمس · التثبيت: ١/٣" or "اضغط لبدء الحفظ", a ring showing the
consolidation progress, chevron. Al-Fatiha is one row (7 ayat, one set). Long lists must stay light.
```

**8 · Stats — `18_stats_viewport.png` + `19_stats_full.png`**
```
Tab "الإحصائيات". Three cards with tinted headers: "نظرة عامة على التقدم" — big ring "٪٠ من
القرآن", rows "آيات محفوظة ٠ / ٦٢٣٦", "آيات قيد الحفظ ٢٧", "سور مكتملة ٠"; "الاستمرارية" — three
tiles "التتابع الحالي ٣ أيام" (amber flame), "أطول تتابع ٣ أيام" (purple trophy), "أيام النشاط
٣ أيام" (blue calendar); "إحصائيات المراجعة" — rows "إجمالي الجلسات ٦", "جلسات المراجعة ٣",
"متوسط الجودة ٪٨٠", "الأكثر مراجعة الفاتحة ١-٧ (٢)", "آخر نشاط أمس", then a bar chart
"الجلسات حسب اليوم" over the 7 weekdays (س ح ن ث ر خ ج). Numbers first, chart second.
```

**9 · Onboarding — `01`…`05`**
```
Four steps, each: icon in a green circle, title, subtitle, content, primary button, "تخطي" link,
page dots. (1) "مرحبًا بك في كتّاب" + "رفيقك في رحلة حفظ القرآن الكريم…", button "التالي";
(2) "ما اسمك؟" + "اختياري — يُستخدم للترحيب بك فقط ولا يغادر جهازك." with one text field "الاسم",
button "متابعة"; (3) "كيف تريد أن تحفظ؟" + "حدد مقدار الحفظ الجديد كل يوم…": a card with the
segmented control "بعدد الآيات | بأرباع الحزب", a stepper "آيات جديدة يوميًا" (١٠) or
"أرباع الحزب يوميًا" (ربع حزب), and the line "ستحفظ ١٠ آيات يوميًا"; (4) "هل تحفظ شيئًا من
القرآن؟" + explanation, with a highlighted option card "نعم، أحفظ بعض السور" and a full-width
button "لا، أبدأ من الفاتحة". Warm, minimal, one decision per screen.
```

**10 · Prior-knowledge wizard — `06`…`09`**
```
App bar "ما أحفظه بالفعل" with back arrow and step indicator "١ من ٤". Step 1 "اختر السور التي
تحفظها، كاملة أو جزئيًا": quick chips "جزء عمّ · جزء تبارك · الكل · مسح", search field
"ابحث عن سورة", checklist of surahs (number badge, name, "٧ آيات · الجزء ١", check circle; selected
rows tinted green), footer "اخترت ٣٩ سورة" + "متابعة". Step 2 "أي هذه السور لا تحفظها كاملة؟":
two groups "كاملة" and "جزئيًا" with a move button per row. Step 3 "إلى أي آية تحفظ؟": one row
per partial surah with a numeric field ("٢٠٥") and the hint that the value snaps down to a set
boundary ("تُحتسب حتى الآية ٢٠٠"). Step 4 "ملخص ما تحفظه": tiles (ayat memorized, complete surahs,
partial surahs), a green banner "سيبدأ الحفظ الجديد من: البقرة ٢٠١", chip lists of the surahs,
button "تأكيد". Progress across the four steps must be obvious.
```

**11 · Drawer — `28_drawer.png`**
```
Navigation drawer opening from the right: green header with a circular avatar showing the initial
"ي", the name "ياسين", and "٠ آيات محفوظة · تتابع ٣ أيام". Items with tinted icons: "الإحصائيات",
"الجدول", "الإنجازات", "سجل النشاط", divider, "الإشعارات", "الإعدادات", "النسخ الاحتياطي",
"مساعدة ودعم", "عن التطبيق". Pinned footer row "الوضع الداكن" with a switch.
```

**12 · Settings — `30`…`33`**
```
"الإعدادات" hub: rows with icon, title, one-line description, chevron — "الاسم", "ما أحفظه
بالفعل", "المظهر", "الإشعارات", "البيانات والنسخ الاحتياطي" — and a footnote that the algorithm
settings live in the schedule tab. "المظهر": radio cards "فاتح / داكن / حسب النظام" under
"وضع السمة", then "التفاعل" with the switch "الاهتزاز عند التفاعل". "الإشعارات": switches
"تفعيل الإشعارات", "تذكير يومي", a row "وقت التذكير ٢٠:٠٠", switch "إشعارات الإنجازات".
"البيانات والنسخ الاحتياطي": info banner "بياناتك محفوظة على هذا الجهاز فقط…", rows "تصدير نسخة
احتياطية", "استيراد نسخة احتياطية", and a red "إعادة تعيين البيانات".
```

**13 · Achievements / history / week — `34`, `35`, `36`**
```
"الإنجازات": amber banner "فتحت ١ من ١٣ إنجازات", section "الإنجازات المفتوحة" (badge with date
"فُتح في ١٣ سبتمبر"), section "الإنجازات القادمة" with a progress ring and "٪" per badge.
"سجل النشاط": timeline grouped by day headers ("أمس - الثلاثاء ١٥ سبتمبر"), rows with lane icon,
set label, "راجعت ٧ آيات بجودة ٨٠٪", time "٩:١٥". "تقدم الأسبوع" detail: "ملخص آخر ٧ أيام" with
three tiles (ayat, tasks "٦/١", days "٣/٧") and a list "آخر ٧ أيام" — one row per day with a
completion circle and "٣ مهام · ٣ مكتملة".
```

**14 · Search — `37`, `38`**
```
Full-screen search: back arrow, text field "ابحث عن سورة أو آيات أو جلسة…" with clear ✕. Empty
state: large search icon and "ابحث باسم السورة، أو رقمها، أو نطاق الآيات مثل ٢:١-١٠". Results for
"البقرة": rows with a typed icon — surah result "البقرة · ٢٨٦ آية · ٢٩ مجموعات", task results
"مراجعة قريبة: البقرة ١-١٠", "حفظ جديد: البقرة ٢١-٣٠", session results "جلسة سابقة" — each
tappable.
```

**15 · Help / FAQ / About — `39`, `40`, `41`**
```
"مساعدة ودعم": 2×2 grid of cards "شاهد التعليمات", "الأسئلة الشائعة", "تواصل معنا", "عن التطبيق",
then "نصائح للحفظ" list with icons. "الأسئلة الشائعة": grouped expandable questions ("أسئلة عامة",
"الحفظ والمراجعة"). "عن التطبيق": logo, "كتّاب", "رفيقك في حفظ القرآن", rows "نبذة", "الفلسفة",
"سياسة الخصوصية", "بيانات المصحف", GitHub link, version.
```

**16 · Reach dialog — `42_reach_prompt_dialog.png`**
```
Alert dialog over the home screen: icon, title "وصلت إلى سورة آل عمران", body explaining the user
said they know ٥٠ آية of it and asking whether to review that part first, primary button
"راجع ما أحفظه أولًا", text button "تابع الحفظ الجديد". Friendly, non-blocking tone.
```

**Dark variants — `14`, `17`, `20`, `23`, `27`, `29`**
```
Generate the dark version of the screen above with background #111827, cards #1F2937, borders
#374151, text #F9FAFB / #D1D5DB; keep lane colours as they are (they are already legible on dark).
```
