import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:provider/provider.dart';

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    Widget option(ThemeMode mode, String title, String subtitle, IconData icon) {
      final selected = settings.themeMode == mode;
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.primary : colors.border, width: selected ? 2 : 1),
        ),
        child: ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Icon(icon, color: selected ? AppColors.primary : colors.textSecondary),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: selected ? const Icon(Icons.check_circle, color: AppColors.primary) : null,
          onTap: () => settings.setThemeMode(mode),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('المظهر')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('وضع السمة', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            option(ThemeMode.light, 'فاتح', 'خلفية فاتحة دائمًا', Icons.light_mode_outlined),
            option(ThemeMode.dark, 'داكن', 'خلفية داكنة دائمًا', Icons.dark_mode_outlined),
            option(ThemeMode.system, 'حسب النظام', 'يتبع إعداد الجهاز', Icons.phone_android_outlined),
            const SizedBox(height: 16),
            Text('التفاعل', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: SwitchListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                secondary: Icon(Icons.vibration, color: colors.textSecondary),
                title: const Text('الاهتزاز عند التفاعل'),
                subtitle: const Text('اهتزازة خفيفة عند الحفظ والاختيار وإتمام المهام'),
                value: settings.hapticsEnabled,
                activeColor: AppColors.primary,
                onChanged: (v) async {
                  await settings.setHapticsEnabled(v);
                  if (v) await Haptics.impact();
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'حجم الخط يتبع إعداد "حجم الخط" في نظام الجهاز.',
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
