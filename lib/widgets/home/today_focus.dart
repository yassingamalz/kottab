import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/session_type.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';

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
    return Container(
      width: double.infinity,
      color: colors.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('مهام اليوم',
                    style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 18)),
              ),
              if (!plan.isEmpty)
                Text(
                  '${ArabicNumbers.toArabicDigits(plan.doneTasks)}/${ArabicNumbers.toArabicDigits(plan.totalTasks)}',
                  style: text.titleSmall?.copyWith(color: colors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (plan.isEmpty)
            const _Message(
              icon: Icons.celebration,
              title: 'لا توجد مهام اليوم',
              body: 'أتممت كل ما هو مقرر. يمكنك تسجيل أي جلسة من تبويب السور.',
            )
          else if (plan.isComplete) ...[
            const _Message(
              icon: Icons.emoji_events,
              title: 'مبارك! أكملت جميع مهام اليوم',
              body: 'واصل التقدم غدًا للمزيد من حفظ القرآن الكريم',
            ),
            if (tomorrow != null && !tomorrow!.isEmpty) _TomorrowPreview(plan: tomorrow!),
          ] else
            for (final lane in SessionType.values)
              for (final task in plan.tasksFor(lane))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TaskCard(task: task, today: plan.date, onTap: () => onTaskTap(task)),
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

  const TaskCard({super.key, required this.task, this.onTap, this.today});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final color = task.lane.color;
    final surah = QuranData.getSurahById(task.surahId).arabicName;
    final overdue = today == null ? 0 : task.overdueDays(today!);

    return Material(
      color: task.done ? colors.tint(color) : colors.subtleFill,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: task.done ? color.withValues(alpha: 0.4) : colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
                child: Icon(task.done ? Icons.check : task.lane.icon, color: context.kColors.ink(color), size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$surah ${ArabicNumbers.toArabicDigits(task.startVerse)}-${ArabicNumbers.toArabicDigits(task.endVerse)}',
                      style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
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
              if (task.done)
                Text('تم', style: text.labelLarge?.copyWith(color: context.kColors.ink(color), fontWeight: FontWeight.bold))
              else
                const ForwardChevron(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _Message({required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.tint(AppColors.primary),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, color: context.kColors.ink(AppColors.primary), size: 48),
          const SizedBox(height: 12),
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
                Icon(task.lane.icon, size: 16, color: context.kColors.ink(task.lane.color)),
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
