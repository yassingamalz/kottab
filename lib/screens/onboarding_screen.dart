import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/screens/help/tutorial_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/widgets/schedule/pace_settings.dart';
import 'package:provider/provider.dart';

enum _Step { tutorial, name, pace }

/// First run: tutorial → optional name → daily pace → main screen.
/// «تخطي» on any step finishes onboarding with the defaults.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  _Step _step = _Step.tutorial;
  final TextEditingController _name = TextEditingController();
  bool _saving = false;

  // Pace draft, saved when the step is confirmed.
  PaceUnit _unit = const AppSettings().paceUnit;
  int _dailyVerseTarget = const AppSettings().dailyVerseTarget;
  int _rubPerDay = const AppSettings().rubPerDay;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _name.text.trim();
    if (name.isNotEmpty) {
      await context.read<SettingsProvider>().setUserName(name);
    }
  }

  Future<void> _savePace() async {
    final schedule = context.read<ScheduleProvider>();
    await schedule.setPaceUnit(_unit);
    await schedule.setDailyVerseTarget(_dailyVerseTarget);
    await schedule.setRubPerDay(_rubPerDay);
  }

  /// Moves to the next step; the last step lands on the main screen.
  Future<void> _next() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      switch (_step) {
        case _Step.tutorial:
          setState(() => _step = _Step.name);
        case _Step.name:
          await _saveName();
          if (!mounted) return;
          setState(() => _step = _Step.pace);
        case _Step.pace:
          await _savePace();
          if (!mounted) return;
          await _finish();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Skips the remaining steps (what was entered so far is kept).
  Future<void> _skip() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (_step == _Step.name) await _saveName();
      if (!mounted) return;
      await _finish();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _finish() async {
    await context.read<AppStore>().repository.setOnboardingDone(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    switch (_step) {
      case _Step.tutorial:
        return TutorialScreen(onFinished: _next);
      case _Step.name:
        return _page(
          icon: Icons.person_outline,
          title: 'ما اسمك؟',
          subtitle: 'اختياري — يُستخدم للترحيب بك فقط ولا يغادر جهازك.',
          body: TextField(
            controller: _name,
            maxLength: 30,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _next(),
            decoration: InputDecoration(
              hintText: 'الاسم',
              counterText: '',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          action: 'متابعة',
        );
      case _Step.pace:
        return _page(
          icon: Icons.speed,
          title: 'كيف تريد أن تحفظ؟',
          subtitle: 'حدد مقدار الحفظ الجديد كل يوم. يمكنك تغييره لاحقًا من تبويب الجدول.',
          body: _PaceCard(
            unit: _unit,
            dailyVerseTarget: _dailyVerseTarget,
            rubPerDay: _rubPerDay,
            onUnitChanged: (u) => setState(() => _unit = u),
            onDailyVerseTargetChanged: (v) => setState(() => _dailyVerseTarget = v),
            onRubPerDayChanged: (v) => setState(() => _rubPerDay = v),
          ),
          action: 'ابدأ الحفظ',
        );
    }
  }

  Widget _page({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget body,
    required String action,
  }) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(color: colors.tint(AppColors.primary), shape: BoxShape.circle),
                          child: Icon(icon, size: 40, color: AppColors.primary),
                        ),
                        const SizedBox(height: 16),
                        Text(title,
                            textAlign: TextAlign.center,
                            style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                        ),
                        const SizedBox(height: 24),
                        body,
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving ? null : _next,
                    style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: Text(action),
                  ),
                ),
                TextButton(onPressed: _saving ? null : _skip, child: const Text('تخطي')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The pace controls in a card, with the resulting pace spelled out.
class _PaceCard extends StatelessWidget {
  final PaceUnit unit;
  final int dailyVerseTarget;
  final int rubPerDay;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;

  const _PaceCard({
    required this.unit,
    required this.dailyVerseTarget,
    required this.rubPerDay,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final preview = AppSettings(paceUnit: unit, dailyVerseTarget: dailyVerseTarget, rubPerDay: rubPerDay);
    return Container(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          PaceSettings(
            unit: unit,
            dailyVerseTarget: dailyVerseTarget,
            rubPerDay: rubPerDay,
            onUnitChanged: onUnitChanged,
            onDailyVerseTargetChanged: onDailyVerseTargetChanged,
            onRubPerDayChanged: onRubPerDayChanged,
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'ستحفظ ${preview.paceLabel}',
              style: text.titleSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
