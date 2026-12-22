import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';

/// One verse set: status chip, graduation progress, review count and last
/// session. Tapping opens the session modal pre-filled with this set.
class VerseSetCard extends StatelessWidget {
  final VerseSet verseSet;
  final int reviewsToGraduate;
  final VoidCallback onTap;

  /// The app's notion of "now" (relative dates are computed against it).
  final DateTime now;

  const VerseSetCard({
    super.key,
    required this.verseSet,
    required this.reviewsToGraduate,
    required this.onTap,
    required this.now,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final Color statusColor;
    switch (verseSet.status) {
      case MemorizationStatus.memorized:
        statusColor = AppColors.primary;
        break;
      case MemorizationStatus.inProgress:
        statusColor = AppColors.amber;
        break;
      case MemorizationStatus.notStarted:
        statusColor = colors.textTertiary;
        break;
    }
    final progress = verseSet.progress(reviewsToGraduate);
    final detail = verseSet.isStarted
        ? [
            verseSet.reviewCount == 0
                ? 'لم تُراجع بعد'
                : '${ArabicNumbers.toArabicDigits(verseSet.reviewCount)} ${verseSet.reviewCount == 1 ? 'مراجعة' : verseSet.reviewCount == 2 ? 'مراجعتان' : verseSet.reviewCount <= 10 ? 'مراجعات' : 'مراجعة'}',
            if (verseSet.lastReviewAt != null)
              'آخر جلسة: ${DateFormatter.getRelativeDateString(verseSet.lastReviewAt!, now: now)}',
            if (verseSet.status == MemorizationStatus.inProgress)
              'التثبيت: ${ArabicNumbers.toArabicDigits(verseSet.successStreak)}/${ArabicNumbers.toArabicDigits(reviewsToGraduate)}',
            if (verseSet.nextReviewAt != null && !verseSet.isMemorized)
              'المراجعة القادمة: ${DateFormatter.getRelativeDateString(verseSet.nextReviewAt!, now: now)}',
          ].join(' · ')
        : 'اضغط لبدء الحفظ';

    return Material(
      color: colors.subtleFill,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: statusColor.withValues(alpha: verseSet.isStarted ? 0.5 : 0.0)),
          ),
          child: Row(
            children: [
              CircleProgress(
                progress: progress,
                color: statusColor,
                backgroundColor: colors.border,
                size: 40,
                strokeWidth: 4,
                child: verseSet.isMemorized
                    ? Icon(Icons.check, size: 18, color: context.kColors.ink(statusColor))
                    : Text(
                        ArabicNumbers.toArabicDigits(verseSet.verseCount),
                        style: text.labelSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'الآيات ${ArabicNumbers.toArabicDigits(verseSet.startVerse)}-${ArabicNumbers.toArabicDigits(verseSet.endVerse)}',
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: colors.tint(statusColor),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            verseSet.priorKnowledge && verseSet.isMemorized ? 'محفوظ مسبقًا' : verseSet.status.label,
                            style: text.labelSmall?.copyWith(color: verseSet.isStarted ? colors.ink(statusColor) : colors.textSecondary, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      detail,
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              const ForwardChevron(),
            ],
          ),
        ),
      ),
    );
  }
}
