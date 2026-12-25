import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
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
                : ArabicNumbers.formatReviewCount(verseSet.reviewCount),
            if (verseSet.lastReviewAt != null)
              'آخر جلسة: ${DateFormatter.getRelativeDateString(verseSet.lastReviewAt!, now: now)}',
          ].join(' · ')
        : 'اضغط لبدء الحفظ';
    final soft = text.bodySmall?.copyWith(color: colors.textSecondary);

    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: verseSet.isStarted ? statusColor.withValues(alpha: 0.35) : colors.border),
          ),
          child: Row(
            children: [
              CircleProgress(
                progress: progress,
                color: statusColor,
                backgroundColor: colors.track,
                size: 42,
                strokeWidth: 3,
                child: verseSet.isMemorized
                    ? Icon(AppIcons.check, size: 18, color: context.kColors.ink(statusColor))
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(detail, style: soft),
                        ),
                        if (verseSet.status == MemorizationStatus.inProgress) ...[
                          const SizedBox(width: 8),
                          GraduationDashes(points: verseSet.graduationPoints, total: reviewsToGraduate),
                        ],
                      ],
                    ),
                    // On a line of its own: beside the dashes it was cut off.
                    if (verseSet.isStarted && verseSet.nextReviewAt != null && !verseSet.isMemorized)
                      Text(
                        'المراجعة القادمة: ${DateFormatter.getRelativeDateString(verseSet.nextReviewAt!, now: now)}',
                        style: soft,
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

/// The good reviews still to go before a set is memorized, one dash each.
/// Reviews repeated on the same day fill part of a dash.
class GraduationDashes extends StatelessWidget {
  final double points;
  final int total;

  const GraduationDashes({super.key, required this.points, required this.total});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Semantics(
      label: 'التثبيت: ${ArabicNumbers.toArabicDigits(points.floor())} من ${ArabicNumbers.toArabicDigits(total)}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 16,
              height: 4,
              margin: const EdgeInsetsDirectional.only(start: 4),
              alignment: AlignmentDirectional.centerStart,
              decoration: BoxDecoration(color: colors.track, borderRadius: BorderRadius.circular(2)),
              child: FractionallySizedBox(
                widthFactor: (points - i).clamp(0.0, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.amber, borderRadius: BorderRadius.circular(2)),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
