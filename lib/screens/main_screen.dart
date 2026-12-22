import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/quran_provider.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/screens/home_screen.dart';
import 'package:kottab/widgets/home/reach_prompt.dart';
import 'package:kottab/screens/schedule_screen.dart';
import 'package:kottab/screens/search_screen.dart';
import 'package:kottab/screens/stats_screen.dart';
import 'package:kottab/screens/surahs_screen.dart';
import 'package:kottab/widgets/navigation/app_drawer.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:provider/provider.dart';

/// Tabbed shell: home / surahs / statistics / schedule.
class MainScreen extends StatefulWidget {
  static const int homeTab = 0;
  static const int surahsTab = 1;
  static const int statsTab = 2;
  static const int scheduleTab = 3;

  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = MainScreen.homeTab;

  /// The + button leaves while the page scrolls down, so it never sits on
  /// the row being read, and comes back on the way up.
  bool _showAdd = true;

  static const _titles = ['كتّاب', 'سور القرآن', 'الإحصائيات', 'جدول المراجعة'];

  void _select(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _showAdd = true;
    });
  }

  bool _onScroll(UserScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || n.direction == ScrollDirection.idle) return false;
    final show = n.direction == ScrollDirection.forward;
    if (show != _showAdd) setState(() => _showAdd = show);
    return false;
  }

  /// Search is a separate route; when it closes on a surah, this screen
  /// (not the closed route) switches the tab and expands the surah.
  Future<void> _openSearch() async {
    final surahId = await Navigator.of(context).push<int>(
      MaterialPageRoute<int>(builder: (_) => const SearchScreen()),
    );
    if (surahId == null || !mounted) return;
    _select(MainScreen.surahsTab);
    context.read<QuranProvider>().expandSurah(surahId);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          flexibleSpace: const HeaderBackground(),
          title: Text(_titles[_currentIndex]),
          actions: [
            IconButton(
              tooltip: 'بحث',
              icon: const Icon(Icons.search),
              onPressed: _openSearch,
            ),
          ],
        ),
        drawer: const AppDrawer(),
        body: NotificationListener<UserScrollNotification>(
          onNotification: _onScroll,
          child: IndexedStack(
            index: _currentIndex,
            children: const [
              ReachPromptHost(child: HomeScreen()),
              HeaderScroll(child: SurahsScreen()),
              HeaderScroll(depth: 96, child: StatsScreen()),
              HeaderScroll(child: ScheduleScreen()),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: _select,
          destinations: const [
            NavigationDestination(icon: Icon(AppIcons.house), selectedIcon: Icon(AppIcons.house), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(AppIcons.bookOpen), selectedIcon: Icon(AppIcons.bookOpen), label: 'السور'),
            NavigationDestination(icon: Icon(AppIcons.chartColumn), selectedIcon: Icon(AppIcons.chartColumn), label: 'الإحصائيات'),
            NavigationDestination(icon: Icon(AppIcons.calendar), selectedIcon: Icon(AppIcons.calendar), label: 'الجدول'),
          ],
        ),
        floatingActionButton: !_showAdd || _currentIndex == MainScreen.statsTab ? null : FloatingActionButton(
          tooltip: 'تسجيل جلسة',
          backgroundColor: AppColors.fill(AppColors.primary),
          foregroundColor: Colors.white,
          onPressed: () {
            // Pre-fill with the first pending task of today, else the next new set.
            final plan = context.read<ScheduleProvider>().todayPlan;
            final pending = plan.allTasks.where((t) => !t.done).toList();
            if (pending.isNotEmpty) {
              startSessionForTask(context, pending.first);
            } else {
              startSessionForSurah(context, plan.newTasks.isNotEmpty ? plan.newTasks.first.surahId : 1);
            }
          },
          child: const Icon(Icons.add),
        ),
      ),
    );
  }
}
