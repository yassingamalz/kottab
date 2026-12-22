import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/lane_styles.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/shared/see_all_button.dart';

/// Recent sessions, newest first.
class ActivityTimeline extends StatelessWidget {
  final List<MemorizationSession> sessions;
  final DateTime now;
  final VoidCallback? onViewAll;

  const ActivityTimeline({
    super.key,
    required this.sessions,
    required this.now,
    this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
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
                child: Text(
                  'النشاط الأخير',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SeeAllButton(onPressed: onViewAll),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < sessions.length; i++)
            SessionTile(
              session: sessions[i],
              now: now,
              showConnector: i < sessions.length - 1,
            ),
        ],
      ),
    );
  }
}

/// One session row with a lane icon and a timeline connector.
class SessionTile extends StatelessWidget {
  final MemorizationSession session;
  final DateTime now;
  final bool showConnector;
  final bool showDate;

  const SessionTile({
    super.key,
    required this.session,
    required this.now,
    this.showConnector = false,
    this.showDate = false,
  });

  static String describe(MemorizationSession s) {
    final verses = ArabicNumbers.formatVerseCount(s.verseCount);
    final quality = ArabicNumbers.formatPercentage(s.quality);
    switch (s.type.name) {
      case 'newMemorization':
        return 'حفظت $verses بجودة $quality';
      case 'recentReview':
        return 'راجعت $verses (مراجعة قريبة) بجودة $quality';
      default:
        return 'راجعت $verses (مراجعة بعيدة) بجودة $quality';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final color = session.type.color;
    final surah = QuranData.getSurahById(session.surahId).arabicName;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
                child: Icon(session.type.icon, size: 18, color: context.kColors.ink(color)),
              ),
              if (showConnector)
                Expanded(child: Container(width: 2, color: colors.divider)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showConnector ? 16 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '$surah ${ArabicNumbers.toArabicDigits(session.startVerse)}-${ArabicNumbers.toArabicDigits(session.endVerse)}',
                          style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        showDate
                            ? DateFormatter.formatArabicTime(session.date)
                            : DateFormatter.timeAgo(session.date, now: now),
                        style: text.bodySmall?.copyWith(color: colors.textTertiary),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(describe(session),
                      style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  if (session.notes.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      session.notes,
                      style: text.bodySmall?.copyWith(
                          color: colors.textTertiary, fontStyle: FontStyle.italic),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown on the home screen before the first session.
class EmptyActivityPlaceholder extends StatelessWidget {
  const EmptyActivityPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return Container(
      width: double.infinity,
      color: colors.card,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('النشاط الأخير',
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold, fontSize: 18)),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.subtleFill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Icon(Icons.history, size: 36, color: colors.textTertiary),
                const SizedBox(height: 8),
                Text('لا يوجد نشاط بعد. سجّل أول جلسة حفظ لتظهر هنا.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: colors.textSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
