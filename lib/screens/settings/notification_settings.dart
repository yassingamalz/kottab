import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

class NotificationSettings extends StatelessWidget {
  const NotificationSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final enabled = settings.notificationsEnabled;
    final time = settings.reminderTime;
    final timeLabel =
        '${ArabicNumbers.toArabicDigits(time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod)}:${ArabicNumbers.toArabicDigits(time.minute).padLeft(2, '٠')} ${time.period == DayPeriod.am ? 'ص' : 'م'}';

    Widget card(Widget child) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: child,
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الإشعارات')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (!settings.notificationsAvailable)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.tint(AppColors.amber),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'الإشعارات غير متاحة على هذا الجهاز.',
                  style: text.bodySmall?.copyWith(color: AppColors.amber),
                ),
              ),
            card(SwitchListTile(
              title: const Text('تفعيل الإشعارات'),
              subtitle: const Text('إيقاف هذا الخيار يمنع جميع الإشعارات'),
              value: enabled,
              activeColor: AppColors.primary,
              onChanged: (v) async {
                final ok = await settings.setNotificationsEnabled(v);
                if (!ok && context.mounted) {
                  showCustomSnackBar(
                    context: context,
                    message: 'لم يُسمح بالإشعارات. فعّلها من إعدادات النظام.',
                    type: SnackBarType.warning,
                  );
                }
              },
            )),
            card(SwitchListTile(
              title: const Text('تذكير يومي'),
              subtitle: const Text('تذكير في وقت محدد بموعد الحفظ والمراجعة'),
              value: settings.reminderEnabled,
              activeColor: AppColors.primary,
              onChanged: enabled ? settings.setReminderEnabled : null,
            )),
            card(ListTile(
              enabled: enabled && settings.reminderEnabled,
              leading: const Icon(Icons.schedule),
              title: const Text('وقت التذكير'),
              subtitle: Text(timeLabel),
              trailing: const ForwardChevron(),
              onTap: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                  helpText: 'اختر وقت التذكير',
                );
                if (picked != null) await settings.setReminderTime(picked);
              },
            )),
            card(SwitchListTile(
              title: const Text('إشعارات الإنجازات'),
              subtitle: const Text('إشعار عند فتح إنجاز جديد'),
              value: settings.achievementNotificationsEnabled,
              activeColor: AppColors.primary,
              onChanged: enabled ? settings.setAchievementNotificationsEnabled : null,
            )),
          ],
        ),
      ),
    );
  }
}
