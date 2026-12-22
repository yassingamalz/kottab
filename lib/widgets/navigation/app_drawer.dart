import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/screens/achievements_screen.dart';
import 'package:kottab/screens/activity_detail_screen.dart';
import 'package:kottab/screens/help/about_screen.dart';
import 'package:kottab/screens/help/help_screen.dart';
import 'package:kottab/screens/settings/data_settings.dart';
import 'package:kottab/screens/settings/notification_settings.dart';
import 'package:kottab/screens/settings/settings_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:provider/provider.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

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
              child: Stack(
                children: [
                  const Positioned.fill(child: HeaderBackground()),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.white,
                          child: Text(
                            name.isEmpty ? 'ك' : name.characters.first,
                            style: text.headlineSmall?.copyWith(color: AppColors.fill(AppColors.primary), fontWeight: FontWeight.bold),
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
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _Item(art: Art.trophy, title: 'الإنجازات', onTap: () => push(const AchievementsScreen())),
                  _Item(art: Art.scroll, title: 'سجل النشاط', onTap: () => push(const ActivityDetailScreen())),
                  Divider(color: colors.divider),
                  _Item(art: Art.bell, title: 'الإشعارات', onTap: () => push(const NotificationSettings())),
                  _Item(art: Art.gear, title: 'الإعدادات', onTap: () => push(const SettingsScreen())),
                  _Item(art: Art.backup, title: 'النسخ الاحتياطي', onTap: () => push(const DataSettings())),
                  Divider(color: colors.divider),
                  _Item(art: Art.help, title: 'مساعدة ودعم', onTap: () => push(const HelpScreen())),
                  _Item(art: Art.lantern, title: 'عن التطبيق', onTap: () => push(const AboutScreen())),
                ],
              ),
            ),
            Divider(color: colors.divider, height: 1),
            SwitchListTile(
              secondary: ArtIcon(context.isDark ? Art.moon : Art.sun, size: 44),
              title: const Text('الوضع الداكن'),
              value: context.isDark,
              onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
            ),
          ],
        ),
      ),
    );
  }
}

class _Item extends StatelessWidget {
  final String art;
  final String title;
  final VoidCallback onTap;

  const _Item({required this.art, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: ArtIcon(art, size: 44),
      title: Text(title),
      onTap: onTap,
    );
  }
}
