import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:flutter/services.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/app_settings.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/screens/help/tutorial_screen.dart';
import 'package:kottab/screens/main_screen.dart';
import 'package:kottab/screens/plan/order_screen.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';
import 'package:kottab/widgets/plan/forecast_card.dart';
import 'package:kottab/widgets/schedule/pace_settings.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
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
    final settings = context.read<SettingsProvider>();
    if (name != settings.user.name) await settings.setUserName(name);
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

  /// «لا، وأختار من أين أبدأ»: backing out stays on the question.
  Future<void> _chooseOrder() async {
    if (_saving) return;
    final chosen = await OrderScreen.open(context);
    if (!mounted || !chosen) return;
    await _next();
  }

  void _back() {
    if (_saving || _step == _Step.tutorial) return;
    setState(() => _step = _Step.values[_step.index - 1]);
  }

  /// Skips the remaining steps (what was entered so far is kept).
  Future<void> _skip() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (_step == _Step.name) await _saveName();
      if (_step == _Step.pace) await _savePace();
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
    // The phone's Back button goes to the previous step.
    return PopScope(
      canPop: _step == _Step.tutorial,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: _buildStep(),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _Step.tutorial:
        return TutorialScreen(onFinished: _next);
      case _Step.name:
        return _page(
          art: Art.person,
          title: 'ما اسمك؟',
          subtitle: 'اختياري — يُستخدم للترحيب بك فقط ولا يغادر جهازك.',
          body: Container(
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration(context, radius: 24),
            child: TextField(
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
          ),
          action: 'متابعة',
        );
      case _Step.pace:
        return _page(
          art: Art.gauge,
          title: 'كيف تريد أن تحفظ؟',
          subtitle: 'يمكنك تغيير المقدار والأيام لاحقًا من "خطة الحفظ".',
          body: _PaceCard(
            unit: _unit,
            dailyVerseTarget: _dailyVerseTarget,
            realDailyVerses: context.read<AppStore>().realDailyVerses(_dailyVerseTarget),
            rubPerDay: _rubPerDay,
            memorizationDays: _memorizationDays,
            onUnitChanged: (u) => setState(() => _unit = u),
            onDailyVerseTargetChanged: (v) => setState(() => _dailyVerseTarget = v),
            onRubPerDayChanged: (v) => setState(() => _rubPerDay = v),
            onMemorizationDaysChanged: (d) => setState(() => _memorizationDays = d),
          ),
          footer: _PaceResult(AppSettings(
            paceUnit: _unit,
            dailyVerseTarget: _dailyVerseTarget,
            rubPerDay: _rubPerDay,
            memorizationDays: _memorizationDays,
          )),
          action: 'متابعة',
        );
      case _Step.prior:
        return _page(
          image: Art.openBook,
          title: 'هل تحفظ شيئًا من القرآن؟',
          subtitle: 'إن كنت تحفظ سورًا أو أجزاءً من سور، أخبرنا لتُحتسب وتُراجَع، وليبدأ الحفظ الجديد من حيث وصلت.',
          body: Column(
            children: [
              _ChoiceCard(
                art: Art.quran,
                title: 'نعم، أحفظ بعض السور',
                subtitle: 'اختر السور وما وصلت إليه فيها',
                onTap: _saving ? null : _enterPriorKnowledge,
              ),
              const SizedBox(height: 12),
              _ChoiceCard(
                art: Art.sprout,
                title: 'لا، أبدأ من الفاتحة',
                subtitle: 'حفظ جديد بترتيب المصحف من أوله',
                onTap: _saving ? null : _next,
              ),
              const SizedBox(height: 12),
              _ChoiceCard(
                art: Art.bookmark,
                title: 'لا، وأختار من أين أبدأ',
                subtitle: 'جزء عمّ، أو سورة، أو ترتيب من عندي',
                onTap: _saving ? null : _chooseOrder,
              ),
            ],
          ),
        );
    }
  }

  /// Emerald header, content overlapping its lower edge, and (unless the
  /// content itself holds the choices) the buttons at the bottom.
  Widget _page({
    String? art,
    String? image,
    required String title,
    required String subtitle,
    required Widget body,
    Widget? footer,
    String? action,
  }) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    List<Widget> heading(Color main, Color soft) => [
          Text(title,
              textAlign: TextAlign.center,
              style: text.headlineSmall?.copyWith(color: main, fontWeight: FontWeight.bold, height: 1.4)),
          const SizedBox(height: 4),
          Text(subtitle, textAlign: TextAlign.center, style: text.bodyMedium?.copyWith(color: soft)),
        ];

    final header = Stack(
      children: [
        const Positioned.fill(child: HeaderBackground.aboveSeam()),
        SafeArea(
          bottom: false,
          child: Column(
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: BackButton(color: AppColors.onHeader, onPressed: _saving ? null : _back),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(
                  children: [
                    if (image != null)
                      Image.asset(image, height: 120, excludeFromSemantics: true)
                    else ...[
                      Transform.translate(
                        offset: const Offset(0, -16),
                        child: ArtIcon(art!, size: 72),
                      ),
                      ...heading(AppColors.onHeader, AppColors.onHeaderSoft),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      header,
                      Stack(
                        children: [
                          const Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: 40,
                            child: ClipRRect(
                              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
                              child: HeaderBackground.belowSeam(),
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.fromLTRB(16, image != null ? 48 : 0, 16, 12),
                            child: Column(
                              children: [
                                if (image != null) ...[
                                  ...heading(colors.textPrimary, colors.textSecondary),
                                  const SizedBox(height: 24),
                                ],
                                body,
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (action != null)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Column(
                      children: [
                        if (footer != null) footer,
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
            ],
          ),
        ),
      ),
    );
  }
}

/// A tappable option on the prior-knowledge question.
class _ChoiceCard extends StatelessWidget {
  final String art;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _ChoiceCard({required this.art, required this.title, required this.subtitle, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: cardDecoration(context),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ArtIcon(art, size: 56),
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
      ),
    );
  }
}

/// The pace in words and what it leads to, always in sight above the button.
class _PaceResult extends StatelessWidget {
  final AppSettings pace;

  const _PaceResult(this.pace);

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          pace.memorizationDays.isEmpty ? pace.paceLabel : 'هدفك: ${pace.paceLabel}',
          textAlign: TextAlign.center,
          style: text.titleSmall?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold),
        ),
        if (forecastSentence(context.read<AppStore>(), pace) case final sentence?)
          Text(
            sentence,
            textAlign: TextAlign.center,
            style: text.bodySmall?.copyWith(color: context.kColors.textSecondary),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// The pace controls in a card.
class _PaceCard extends StatelessWidget {
  final PaceUnit unit;
  final int dailyVerseTarget;
  final int realDailyVerses;
  final int rubPerDay;
  final Set<int> memorizationDays;
  final ValueChanged<PaceUnit> onUnitChanged;
  final ValueChanged<int> onDailyVerseTargetChanged;
  final ValueChanged<int> onRubPerDayChanged;
  final ValueChanged<Set<int>> onMemorizationDaysChanged;

  const _PaceCard({
    required this.unit,
    required this.dailyVerseTarget,
    required this.realDailyVerses,
    required this.rubPerDay,
    required this.memorizationDays,
    required this.onUnitChanged,
    required this.onDailyVerseTargetChanged,
    required this.onRubPerDayChanged,
    required this.onMemorizationDaysChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: cardDecoration(context, radius: 24),
      child: Column(
        children: [
          PaceSettings(
            unit: unit,
            dailyVerseTarget: dailyVerseTarget,
            realDailyVerses: realDailyVerses,
            compact: true,
            rubPerDay: rubPerDay,
            memorizationDays: memorizationDays,
            onUnitChanged: onUnitChanged,
            onDailyVerseTargetChanged: onDailyVerseTargetChanged,
            onRubPerDayChanged: onRubPerDayChanged,
            onMemorizationDaysChanged: onMemorizationDaysChanged,
          ),
        ],
      ),
    );
  }
}
