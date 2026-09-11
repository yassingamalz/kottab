import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/quran_provider.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/screens/home_screen.dart';
import 'package:kottab/screens/schedule_screen.dart';
import 'package:kottab/screens/search_screen.dart';
import 'package:kottab/screens/stats_screen.dart';
import 'package:kottab/screens/surahs_screen.dart';
import 'package:kottab/widgets/navigation/app_drawer.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:provider/provider.dart';

/// Tabbed shell: home / surahs / statistics / schedule.
class MainScreen extends StatefulWidget {
  static const int homeTab = 0;
  static const int surahsTab = 1;
  static const int statsTab = 2;
  static const int scheduleTab = 3;

  const MainScreen({super.key});

  /// Switches the enclosing [MainScreen] to [tab]; optionally expands a surah.
  static void switchTo(BuildContext context, int tab, {int? surahId}) {
    final state = context.findAncestorStateOfType<_MainScreenState>();
    state?._select(tab);
    if (surahId != null) context.read<QuranProvider>().expandSurah(surahId);
  }

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = MainScreen.homeTab;

  static const _titles = ['كتّاب', 'سور القرآن', 'الإحصائيات', 'جدول المراجعة'];

  void _select(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_titles[_currentIndex], style: Theme.of(context).textTheme.titleLarge),
          actions: [
            IconButton(
              tooltip: 'بحث',
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              ),
            ),
          ],
        ),
        drawer: AppDrawer(onSelectTab: _select),
        body: IndexedStack(
          index: _currentIndex,
          children: const [HomeScreen(), SurahsScreen(), StatsScreen(), ScheduleScreen()],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.menu_book_outlined), selectedIcon: Icon(Icons.menu_book), label: 'السور'),
            NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'الإحصائيات'),
            NavigationDestination(icon: Icon(Icons.calendar_today_outlined), selectedIcon: Icon(Icons.calendar_today), label: 'الجدول'),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: 'تسجيل جلسة',
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          onPressed: () {
            // Pre-fill with the first pending task of today, else the next new set.
            final plan = context.read<ScheduleProvider>().todayPlan;
            final pending = plan.allTasks.where((t) => !t.done).toList();
            if (pending.isNotEmpty) {
              startSessionForTask(context, pending.first);
            } else {
              startSessionForSurah(context, plan.newTasks.isNotEmpty ? plan.newTasks.first.set.surahId : 1);
            }
          },
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}
