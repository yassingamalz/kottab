import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/custom_switch.dart';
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

    Widget switchRow({
      required String title,
      required String subtitle,
      required bool value,
      required ValueChanged<bool>? onChanged,
    }) {
      final isEnabled = onChanged != null;
      return Container(
        // 6 instead of 16: the switch brings its own 48 px touch height.
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        constraints: const BoxConstraints(minHeight: 72),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isEnabled ? colors.textPrimary : colors.textSecondary),
                  ),
                  Text(
                    subtitle,
                    style: text.bodySmall?.copyWith(color: colors.textSecondary),
                  ),
                ],
              ),
            ),
            CustomSwitch(value: value, onChanged: onChanged, label: title),
          ],
        ),
      );
    }

    Widget timeRow({
      required String title,
      required String timeLabel,
      required VoidCallback onTap,
      required bool isEnabled,
    }) {
      return InkWell(
        onTap: isEnabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: text.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w600, color: isEnabled ? colors.textPrimary : colors.textSecondary),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isEnabled ? colors.tint(AppColors.primary) : colors.subtleFill,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: isEnabled ? AppColors.primary.withValues(alpha: 0.1) : colors.border.withValues(alpha: 0.5)),
                ),
                child: Text(
                  timeLabel,
                  style: text.bodyLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isEnabled ? colors.ink(AppColors.primary) : colors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ForwardChevron(color: isEnabled ? colors.textTertiary : colors.textTertiary.withValues(alpha: 0.5)),
            ],
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: colors.card,
          scrolledUnderElevation: 0,
          elevation: 0,
          centerTitle: true,
          title: Text(
            'الإشعارات',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          children: [
            if (!settings.notificationsAvailable || settings.notificationsBlocked)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.tint(AppColors.amber),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  settings.notificationsBlocked
                      ? 'النظام لا يسمح بإشعارات كتّاب، فلن يصلك التذكير. فعّلها من هنا، فإن لم يظهر السؤال فمن إعدادات النظام: التطبيقات، ثم كتّاب، ثم الإشعارات.'
                      : 'الإشعارات غير متاحة على هذا الجهاز.',
                  style: text.bodySmall?.copyWith(color: context.kColors.ink(AppColors.amber)),
                ),
              ),
            Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    switchRow(
                      title: 'تفعيل الإشعارات',
                      subtitle: 'إرسال تذكيرات وتنبيهات على هذا الجهاز',
                      value: enabled,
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
                    ),
                    Divider(height: 1, color: colors.border),
                    switchRow(
                      title: 'تذكير يومي',
                      subtitle: 'تنبيه بوقت محدد لموعد الحفظ والمراجعة',
                      value: settings.reminderEnabled,
                      onChanged: enabled ? settings.setReminderEnabled : null,
                    ),
                    Divider(height: 1, color: colors.border),
                    timeRow(
                      title: 'وقت التذكير',
                      timeLabel: timeLabel,
                      isEnabled: enabled && settings.reminderEnabled,
                      onTap: () async {
                        final picked = await showTimePicker(
                          context: context,
                          initialTime: time,
                          helpText: 'اختر وقت التذكير',
                        );
                        if (picked != null) await settings.setReminderTime(picked);
                      },
                    ),
                    Divider(height: 1, color: colors.border),
                    switchRow(
                      title: 'إشعارات الإنجازات',
                      subtitle: 'إشعار عند فتح إنجاز جديد',
                      value: settings.achievementNotificationsEnabled,
                      onChanged: enabled ? settings.setAchievementNotificationsEnabled : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'إعدادات خوارزمية الحفظ موجودة في تبويب الجدول.',
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
