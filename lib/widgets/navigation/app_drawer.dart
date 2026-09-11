import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/screens/achievements_screen.dart';
import 'package:kottab/screens/activity_detail_screen.dart';
import 'package:kottab/screens/help/about_screen.dart';
import 'package:kottab/screens/help/help_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/settings/data_settings.dart';
import 'package:kottab/screens/settings/notification_settings.dart';
import 'package:kottab/screens/settings/settings_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:provider/provider.dart';

class AppDrawer extends StatelessWidget {
  final ValueChanged<int> onSelectTab;

  const AppDrawer({super.key, required this.onSelectTab});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final stats = context.watch<StatisticsProvider>().statistics;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final name = settings.user.name;

    void push(Widget screen) {
      Navigator.of(context).pop();
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    }

    void tab(int index) {
      Navigator.of(context).pop();
      onSelectTab(index);
    }

    return Drawer(
      backgroundColor: colors.card,
      child: SafeArea(
        child: Column(
          children: [
            InkWell(
              onTap: () {
                Navigator.of(context).pop();
                showEditNameDialog(context);
              },
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, Color(0xFF10B981)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: Colors.white,
                      child: Text(
                        name.isEmpty ? 'ك' : name.characters.first,
                        style: text.headlineSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name.isEmpty ? 'مرحبًا بك في كتّاب' : name,
                      style: text.titleLarge?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${ArabicNumbers.formatVerseCount(stats.memorizedVerses)} محفوظة · تتابع ${ArabicNumbers.formatDayCount(stats.currentStreak)}',
                      style: text.bodySmall?.copyWith(color: Colors.white.withValues(alpha: 0.9)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _Item(icon: Icons.bar_chart, color: AppColors.blue, title: 'الإحصائيات', onTap: () => tab(MainScreen.statsTab)),
                  _Item(icon: Icons.calendar_today, color: AppColors.secondary, title: 'الجدول', onTap: () => tab(MainScreen.scheduleTab)),
                  _Item(icon: Icons.emoji_events, color: AppColors.amber, title: 'الإنجازات', onTap: () => push(const AchievementsScreen())),
                  _Item(icon: Icons.history, color: AppColors.purple, title: 'سجل النشاط', onTap: () => push(const ActivityDetailScreen())),
                  Divider(color: colors.divider),
                  _Item(icon: Icons.notifications_outlined, color: AppColors.amber, title: 'الإشعارات', onTap: () => push(const NotificationSettings())),
                  _Item(icon: Icons.settings_outlined, color: AppColors.primary, title: 'الإعدادات', onTap: () => push(const SettingsScreen())),
                  _Item(icon: Icons.storage_outlined, color: AppColors.blue, title: 'النسخ الاحتياطي', onTap: () => push(const DataSettings())),
                  Divider(color: colors.divider),
                  _Item(icon: Icons.help_outline, color: AppColors.secondary, title: 'مساعدة ودعم', onTap: () => push(const HelpScreen())),
                  _Item(icon: Icons.info_outline, color: AppColors.purple, title: 'عن التطبيق', onTap: () => push(const AboutScreen())),
                ],
              ),
            ),
            Divider(color: colors.divider, height: 1),
            SwitchListTile(
              secondary: Icon(context.isDark ? Icons.dark_mode : Icons.light_mode, color: colors.textSecondary),
              title: const Text('الوضع الداكن'),
              value: context.isDark,
              activeColor: AppColors.primary,
              onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final VoidCallback onTap;

  const _Item({required this.icon, required this.color, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    return ListTile(
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: colors.tint(color), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(title),
      onTap: onTap,
    );
  }
}
