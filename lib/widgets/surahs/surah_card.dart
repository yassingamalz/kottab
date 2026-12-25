import 'package:flutter/material.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/circle_progress.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:kottab/widgets/surahs/verse_set_card.dart';

/// Expandable surah row with a progress ring; expands to its verse sets.
class SurahCard extends StatelessWidget {
  final Surah surah;
  final bool isExpanded;
  final int reviewsToGraduate;
  final ValueChanged<int> onToggle;
  final ValueChanged<VerseSet> onSetTap;
  final DateTime now;

  /// When the surah would be finished, for the one being memorized.
  final String? forecast;

  const SurahCard({
    super.key,
    required this.surah,
    required this.isExpanded,
    required this.reviewsToGraduate,
    required this.onToggle,
    required this.onSetTap,
    required this.now,
    this.forecast,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final memorized = surah.memorizedPercentage;
    final partial = surah.progressPercentage(reviewsToGraduate);
    final ringColor = surah.isMemorized
        ? AppColors.primary
        : surah.isStarted
            ? AppColors.amber
            : colors.textTertiary;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: cardDecoration(context, border: isExpanded ? AppColors.primary.withValues(alpha: 0.35) : null),
      child: Column(
        children: [
          InkWell(
            onTap: () => onToggle(surah.id),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: surah.isMemorized ? AppColors.fill(AppColors.primary) : colors.tint(AppColors.primary),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Text(
                        ArabicNumbers.toArabicDigits(surah.id),
                        style: text.titleMedium?.copyWith(
                          color: surah.isMemorized ? Colors.white : colors.ink(AppColors.primary),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(surah.arabicName, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                        Text(
                          '${ArabicNumbers.formatVerseCount(surah.verseCount)} · ${ArabicNumbers.formatSetCount(surah.verseSets.length)}',
                          style: text.bodySmall?.copyWith(color: colors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleProgress(
                    progress: partial,
                    color: ringColor,
                    backgroundColor: colors.track,
                    size: 44,
                    strokeWidth: 3.5,
                    child: Text(
                      ArabicNumbers.formatPercentage(memorized),
                      style: text.labelSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 250),
                    child: Icon(AppIcons.chevronDown, color: colors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: isExpanded
                ? Container(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      children: [
                        if (forecast != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: Text(forecast!, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                            ),
                          ),
                        for (final set in surah.verseSets)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: VerseSetCard(
                              verseSet: set,
                              reviewsToGraduate: reviewsToGraduate,
                              now: now,
                              onTap: () => onSetTap(set),
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
