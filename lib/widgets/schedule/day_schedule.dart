import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/utils/date_formatter.dart';
import 'package:kottab/widgets/schedule/session_card.dart';
import '../../providers/schedule_provider.dart' as ScheduleProvider;

class DaySchedule extends StatelessWidget {
  final ScheduleProvider.DaySchedule day;

  const DaySchedule({
    super.key,
    required this.day,
  });

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormatter.formatArabicDate(day.date);
    final shortFormattedDate = '${day.date.day} ${DateFormatter.getArabicMonthName(day.date.month)}';
    final dayName = DateFormatter.getArabicDayName(day.date.weekday);

    // SAFETY: Enforce display limits based on the day
    final bool isTomorrow = !day.isToday && _isDateTomorrow(day.date);
    final sessionLimit = isTomorrow ? 2 : 5; // Stricter limit for tomorrow
    final displaySessions = day.sessions.take(sessionLimit).toList();

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      decoration: BoxDecoration(
        color: day.isToday 
            ? const Color(0xFFF0FDF9)
            : Colors.white,
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFE2E8F0),
            width: 1,
          ),
        ),
        boxShadow: day.isToday ? [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Day header with date
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Day name with indicator
              Row(
                children: [
                  // Today indicator
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: day.isToday 
                        ? AppColors.primary
                        : (isTomorrow ? Colors.amber : const Color(0xFFE2E8F0)),
                      boxShadow: day.isToday ? [
                        BoxShadow(
                          color: AppColors.primary.withOpacity(0.2),
                          blurRadius: 4,
                          spreadRadius: 1,
                        ),
                      ] : null,
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Day name
                  Text(
                    day.isToday ? 'اليوم' : (isTomorrow ? 'غدًا' : dayName),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: day.isToday 
                        ? AppColors.primary
                        : (isTomorrow ? Colors.amber.shade800 : const Color(0xFF0F172A)),
                      fontWeight: day.isToday || isTomorrow ? FontWeight.bold : FontWeight.w600,
                    ),
                  ),
                ],
              ),

              // Date
              Text(
                shortFormattedDate,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF64748B),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Sessions grid
          if (displaySessions.isNotEmpty)
            Column(
              children: displaySessions.map((session) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SessionCard(session: session),
              )).toList(),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'لا توجد جلسات مجدولة',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: const Color(0xFF64748B),
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
            
          // Add "more sessions" indicator if sessions were limited
          if (day.sessions.length > displaySessions.length)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Center(
                child: Text(
                  '+ ${day.sessions.length - displaySessions.length} جلسات أخرى',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
  
  // Helper method to check if a date is tomorrow
  bool _isDateTomorrow(DateTime date) {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    return date.year == tomorrow.year && 
           date.month == tomorrow.month && 
           date.day == tomorrow.day;
  }
}
