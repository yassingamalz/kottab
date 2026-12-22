import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/screens/help/tutorial_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';
import 'package:kottab/widgets/schedule/pace_settings.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

enum _Step { tutorial, name, pace, prior }

/// First run: tutorial → optional name → daily pace → «هل تحفظ شيئًا من
/// القرآن؟» (→ the prior-knowledge wizard) → main screen. «تخطي» on any
/// step finishes onboarding with the defaults.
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
  Set<int> _memorizationDays = const AppSettings().memorizationDays;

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
    await schedule.setMemorizationDays(_memorizationDays);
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
          setState(() => _step = _Step.prior);
        case _Step.prior:
          await _finish();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// «نعم»: run the wizard; finishing it lands on the main screen, backing
  /// out of it stays on the question.
  Future<void> _enterPriorKnowledge() async {
    if (_saving) return;
    final applied = await PriorKnowledgeWizard.open(context);
    if (!mounted || !applied) return;
    await _next();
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
    final settings = context.read<SettingsProvider>();
    await context.read<AppStore>().repository.setOnboardingDone(true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
    unawaited(settings.askPermission());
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
          subtitle: 'حدد مقدار الحفظ الجديد وأيامه. يمكنك تغييرهما لاحقًا من تبويب الجدول.',
          body: _PaceCard(
            unit: _unit,
            dailyVerseTarget: _dailyVerseTarget,
            rubPerDay: _rubPerDay,
            memorizationDays: _memorizationDays,
            onUnitChanged: (u) => setState(() => _unit = u),
            onDailyVerseTargetChanged: (v) => setState(() => _dailyVerseTarget = v),
            onRubPerDayChanged: (v) => setState(() => _rubPerDay = v),
            onMemorizationDaysChanged: (d) => setState(() => _memorizationDays = d),
          ),
          action: 'متابعة',
        );
      case _Step.prior:
        return _page(
          icon: Icons.library_add_check_outlined,
          title: 'هل تحفظ شيئًا من القرآن؟',
          subtitle: 'إن كنت تحفظ سورًا أو أجزاءً من سور، أخبرنا لتُحتسب وتُراجَع، وليبدأ الحفظ الجديد من حيث وصلت.',
          body: _ChoiceCard(
            icon: Icons.menu_book,
            title: 'نعم، أحفظ بعض السور',
            subtitle: 'اختر السور وما وصلت إليه فيها',
            onTap: _enterPriorKnowledge,
          ),
          action: 'لا، أبدأ من الفاتحة',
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
                          child: Icon(icon, size: 40, color: context.kColors.ink(AppColors.primary)),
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

/// A tappable option on the prior-knowledge question.
class _ChoiceCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ChoiceCard({required this.icon, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Material(
      color: colors.card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.5), width: 2),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: colors.tint(AppColors.primary), shape: BoxShape.circle),
                child: Icon(icon, color: context.kColors.ink(AppColors.primary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              const ForwardChevron(),
            ],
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
  final Set<int> memorizationDays;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;
  final ValueChanged<Set<int>> onMemorizationDaysChanged;

  const _PaceCard({
    required this.unit,
    required this.dailyVerseTarget,
    required this.rubPerDay,
    required this.memorizationDays,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
    required this.onMemorizationDaysChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final preview = AppSettings(
      paceUnit: unit,
      dailyVerseTarget: dailyVerseTarget,
      rubPerDay: rubPerDay,
      memorizationDays: memorizationDays,
    );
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
            memorizationDays: memorizationDays,
            onUnitChanged: onUnitChanged,
            onDailyVerseTargetChanged: onDailyVerseTargetChanged,
            onRubPerDayChanged: onRubPerDayChanged,
            onMemorizationDaysChanged: onMemorizationDaysChanged,
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              memorizationDays.isEmpty ? preview.paceLabel : 'ستحفظ ${preview.paceLabel}',
              style: text.titleSmall?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
