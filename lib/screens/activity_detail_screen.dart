import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/memorization_session.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/home/activity_timeline.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:provider/provider.dart';

/// Full session history grouped by day, newest first.
class ActivityDetailScreen extends StatelessWidget {
  const ActivityDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sessions = context.watch<StatisticsProvider>().recentSessions;
    final now = context.read<AppStore>().now;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    final groups = <DateTime, List<MemorizationSession>>{};
    for (final s in sessions) {
      groups.putIfAbsent(MemorizationRules.dateOnly(s.date), () => []).add(s);
    }
    final days = groups.keys.toList()..sort((a, b) => b.compareTo(a));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('سجل النشاط')),
        body: sessions.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const ArtIcon(Art.scroll, size: 80),
                      const SizedBox(height: 12),
                      Text('لا توجد جلسات مسجلة بعد',
                          style: text.titleMedium?.copyWith(color: colors.textSecondary)),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: days.length,
                itemBuilder: (context, index) {
                  final day = days[index];
                  final items = groups[day]!;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(AppIcons.calendar, size: 16, color: context.kColors.ink(AppColors.primary)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '${DateFormatter.getRelativeDateString(day, now: now)} · ${DateFormatter.formatArabicDate(day)}',
                                style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (var i = 0; i < items.length; i++)
                          SessionTile(
                            session: items[i],
                            now: now,
                            showDate: true,
                            showConnector: i < items.length - 1,
                          ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }
}
