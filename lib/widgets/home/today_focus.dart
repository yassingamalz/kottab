import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/milestones.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/mistakes/mistake_parts.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// Today's tasks grouped by lane, or the congratulation card with a
/// preview of tomorrow once everything is done.
class TodayFocus extends StatelessWidget {
  final DailyPlan plan;
  final DailyPlan? tomorrow;
  final ValueChanged<PlannedTask> onTaskTap;

  const TodayFocus({
    super.key,
    required this.plan,
    required this.onTaskTap,
    this.tomorrow,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(
            'مهام اليوم',
            trailing: plan.isEmpty
                ? null
                : Text(
                    '${ArabicNumbers.toArabicDigits(plan.doneTasks)}/${ArabicNumbers.toArabicDigits(plan.totalTasks)}',
                    style: text.titleSmall?.copyWith(color: colors.textSecondary),
                  ),
          ),
          const SizedBox(height: 12),
          if (!plan.isEmpty && context.watch<AppStore>().isBackAfterBreak) const _WelcomeBack(),
          if (plan.isEmpty)
            const _Message(
              art: Art.lantern,
              title: 'لا توجد مهام اليوم',
              body: 'أتممت كل ما هو مقرر. يمكنك تسجيل أي جلسة من تبويب السور.',
            )
          else if (plan.isComplete) ...[
            _Message(
              art: Art.trophy,
              title: 'مبارك! أكملت جميع مهام اليوم',
              body: _dayDone(context.watch<AppStore>()),
            ),
            if (tomorrow != null && !tomorrow!.isEmpty) _TomorrowPreview(plan: tomorrow!),
          ] else ...[
            for (final lane in SessionType.values)
              for (final task in plan.tasksFor(lane))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TaskCard(
                    task: task,
                    today: plan.date,
                    mistakes: task.done
                        ? 0
                        : context.watch<AppStore>().openMistakesIn(task.surahId, task.startVerse, task.endVerse),
                    onTap: () => onTaskTap(task),
                  ),
                ),
            if (plan.deferredVerses > 0)
              Text(
                'وُزّعت المراجعات المتأخرة الباقية (${ArabicNumbers.formatVerseCount(plan.deferredVerses)}) على الأيام القادمة، الأقدم أولًا.',
                style: text.bodySmall?.copyWith(color: colors.textSecondary),
              ),
          ],
        ],
      ),
    );
  }
}

/// Under the congratulation: what today completed, and how far the goal at
/// hand is if the plan goes on like this.
String _dayDone(AppStore store) {
  final goal = store.currentGoal;
  final days = goal == null ? null : store.forecast?.daysFor(goal);
  final lines = [
    if (_reachedToday(store) case final reached?) '$reached.',
    if (days != null) 'إن سرت على خطتك تُتمّ ${goal!.label} في ${ArabicNumbers.formatEstimate(days)}.',
  ];
  return lines.isEmpty ? 'واصل التقدم غدًا للمزيد من حفظ القرآن الكريم' : lines.join('\n');
}

String? _reachedToday(AppStore store) {
  final reached = store.milestonesToday;
  if (reached.isEmpty) return null;
  final surahs = [for (final m in reached) if (m.kind == MilestoneKind.surah) m.number];
  if (reached.first.kind.index < MilestoneKind.surah.index || surahs.length < 2) return reached.first.text;
  final names = [for (final id in surahs) QuranData.getSurahById(id).arabicName];
  if (names.length == 2) return 'أتممت سورتي ${names.first} و${names.last}';
  final count = ArabicNumbers.formatSurahCount(names.length);
  return names.length > 4 ? 'أتممت $count' : 'أتممت $count: ${names.join('، ')}';
}

/// After some days away: a welcome, without counting them.
class _WelcomeBack extends StatelessWidget {
  const _WelcomeBack();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: cardDecoration(context),
      child: Row(
        children: [
          const ArtIcon(Art.lantern),
          const SizedBox(width: 12),
          Expanded(
            child: Text('أهلًا بعودتك! ابدأ بما تيسّر لك اليوم.', style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// One planned task — a continuous range of one surah — with lane chip,
/// range, verse count and status.
class TaskCard extends StatelessWidget {
  final PlannedTask task;
  final VoidCallback? onTap;
  final DateTime? today;

  /// A plain row, for lists that already sit on a card.
  final bool flat;

  /// Recitation mistakes in its ayat that are not corrected yet.
  final int mistakes;

  const TaskCard({super.key, required this.task, this.onTap, this.today, this.flat = false, this.mistakes = 0});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final color = task.lane.color;
    final surah = QuranData.getSurahById(task.surahId).arabicName;
    final overdue = today == null ? 0 : task.overdueDays(today!);

    return DecoratedBox(
      decoration: flat
          ? const BoxDecoration()
          : cardDecoration(
              context,
              color: task.done ? Color.alphaBlend(colors.tint(color), colors.card) : null,
              border: task.done ? color.withValues(alpha: 0.3) : null,
            ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: flat ? 4 : 14, vertical: 11),
            child: Row(
              children: [
                ArtIcon(task.done ? Art.check : task.lane.art),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$surah ${ArabicNumbers.toArabicDigits(task.startVerse)}-${ArabicNumbers.toArabicDigits(task.endVerse)}',
                        style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold, height: 1.3),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        [
                          task.lane.label,
                          ArabicNumbers.formatVerseCount(task.verseCount),
                          if (overdue > 0) 'متأخر ${ArabicNumbers.formatDayCount(overdue)}',
                        ].join(' · '),
                        style: text.bodySmall?.copyWith(
                          color: overdue > 0 ? colors.ink(AppColors.danger) : colors.textSecondary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (mistakes > 0)
                  Semantics(
                    label: ArabicNumbers.formatMistakeCount(mistakes),
                    excludeSemantics: true,
                    child: MistakeBadge(ArabicNumbers.toArabicDigits(mistakes), color: AppColors.amber),
                  ),
                if (task.done)
                  Text('تم', style: text.labelLarge?.copyWith(color: context.kColors.ink(color), fontWeight: FontWeight.bold))
                else
                  const ForwardChevron(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String art;
  final String title;
  final String body;
  const _Message({required this.art, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.tint(AppColors.primary),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          ArtIcon(art, size: 64),
          const SizedBox(height: 8),
          Text(title,
              textAlign: TextAlign.center,
              style: text.titleMedium?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
        ],
      ),
    );
  }
}

class _TomorrowPreview extends StatelessWidget {
  final DailyPlan plan;
  const _TomorrowPreview({required this.plan});

  /// "ومهمة أخرى" / "ومهمتان أخريان" / "و٣ مهام أخرى".
  static String _andMore(int count) {
    if (count == 1) return 'ومهمة أخرى';
    if (count == 2) return 'ومهمتان أخريان';
    return 'و${ArabicNumbers.formatTaskCount(count)} أخرى';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final tasks = plan.allTasks;
    final shown = tasks.take(4).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('مهام الغد', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        for (final task in shown)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                ArtIcon(task.lane.art, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${task.lane.label}: ${QuranData.getSurahById(task.surahId).arabicName} ${ArabicNumbers.toArabicDigits(task.startVerse)}-${ArabicNumbers.toArabicDigits(task.endVerse)}',
                    style: text.bodyMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        if (tasks.length > shown.length)
          Text(
            _andMore(tasks.length - shown.length),
            style: text.bodySmall?.copyWith(color: colors.textTertiary),
          ),
      ],
    );
  }
}
