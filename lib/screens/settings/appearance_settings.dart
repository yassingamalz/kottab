import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/shared/custom_switch.dart';
import 'package:provider/provider.dart';

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    Widget themeOption(ThemeMode mode, String title, String subtitle, IconData icon) {
      final selected = settings.themeMode == mode;
      final iconBg = selected ? colors.tint(AppColors.primary) : colors.subtleFill;
      final iconColor = selected ? colors.ink(AppColors.primary) : colors.textPrimary;
      final titleColor = selected ? colors.ink(AppColors.primary) : colors.textPrimary;

      return InkWell(
        onTap: () => settings.setThemeMode(mode),
        child: Container(
          color: selected ? colors.tint(AppColors.primary) : Colors.transparent,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
                child: Icon(icon, color: context.kColors.ink(iconColor), size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: text.bodyLarge?.copyWith(
                            fontWeight: selected ? FontWeight.bold : FontWeight.w600, color: titleColor)),
                    Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? AppColors.fill(AppColors.primary) : Colors.transparent,
                  border: Border.all(color: selected ? AppColors.fill(AppColors.primary) : colors.border, width: 2),
                ),
                child: selected ? const Icon(Icons.check, size: 16, color: Colors.white) : null,
              ),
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
            'المظهر',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          children: [
            Text('وضع السمة', style: text.labelMedium?.copyWith(color: colors.textSecondary)),
            const SizedBox(height: 10),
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
                    themeOption(ThemeMode.light, 'فاتح', 'خلفية فاتحة دائمًا', Icons.light_mode),
                    Divider(height: 1, color: colors.border),
                    themeOption(ThemeMode.dark, 'داكن', 'خلفية داكنة دائمًا', Icons.dark_mode),
                    Divider(height: 1, color: colors.border),
                    themeOption(ThemeMode.system, 'حسب النظام', 'يتبع إعداد الجهاز', Icons.settings_brightness),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('التفاعل', style: text.labelMedium?.copyWith(color: colors.textSecondary)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: colors.subtleFill, shape: BoxShape.circle),
                    child: Icon(Icons.vibration, color: colors.textPrimary, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('الاهتزاز عند التفاعل',
                            style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: colors.textPrimary)),
                        Text('اهتزاز خفيف عند الضغط وإتمام المهام',
                            style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                      ],
                    ),
                  ),
                  CustomSwitch(
                    label: 'الاهتزاز عند التفاعل',
                    value: settings.hapticsEnabled,
                    onChanged: (v) async {
                      await settings.setHapticsEnabled(v);
                      if (v) await Haptics.impact();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'إعدادات خوارزمية الحفظ موجودة في تبويب الجدول.',
              style: text.bodySmall?.copyWith(color: colors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

