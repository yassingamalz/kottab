import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:flutter/services.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/arabic_search.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:provider/provider.dart';

enum _Step { pick, partial, amounts, summary }

/// «ما أحفظه بالفعل»: which surahs the user already memorizes (fully or up
/// to an ayah), confirmed into the engine through
/// [AppStore.applyPriorKnowledge]. Opened from onboarding and from the
/// settings (pre-filled with the current answers).
class PriorKnowledgeWizard extends StatefulWidget {
  /// Surah id → last known ayah, to pre-fill.
  final Map<int, int> initial;

  const PriorKnowledgeWizard({super.key, this.initial = const {}});

  /// Pushes the wizard. Resolves to true when answers were applied.
  static Future<bool> open(BuildContext context) async {
    final store = context.read<AppStore>();
    final applied = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PriorKnowledgeWizard(initial: store.priorKnowledge.knownUpTo),
      ),
    );
    return applied ?? false;
  }

  @override
  State<PriorKnowledgeWizard> createState() => _PriorKnowledgeWizardState();
}

class _PriorKnowledgeWizardState extends State<PriorKnowledgeWizard> {
  _Step _step = _Step.pick;
  final Set<int> _selected = {};
  final Set<int> _partial = {};
  final Map<int, int> _upTo = {};
  bool _saving = false;

  /// Set when the user tried to go on with a partial surah whose amount is
  /// missing (or too small to count): those cards then say so.
  bool _showMissing = false;

  /// Chosen length of the first review of everything; null = the usual pace.
  int? _firstPassDays;

  final Map<int, GlobalKey> _amountKeys = {};

  List<Surah> get _surahs => QuranData.getAllSurahs();

  @override
  void initState() {
    super.initState();
    _firstPassDays = context.read<AppStore>().priorKnowledge.firstPassDays;
    widget.initial.forEach((surah, upTo) {
      if (!QuranData.isValidSurahId(surah)) return;
      _selected.add(surah);
      if (upTo < QuranData.getSurahById(surah).verseCount) {
        _partial.add(surah);
        _upTo[surah] = upTo;
      }
    });
  }

  /// The answers as the engine takes them: surah id → last known ayah.
  Map<int, int> get _answers => {
        for (final id in _selected)
          id: _partial.contains(id) ? (_upTo[id] ?? 0) : QuranData.getSurahById(id).verseCount,
      };

  List<int> get _partialInOrder => (_partial.toList()..sort());

  void _toggle(int surah) {
    Haptics.selection();
    setState(() {
      if (!_selected.remove(surah)) {
        _selected.add(surah);
      } else {
        _partial.remove(surah);
      }
    });
  }

  void _toggleGroup(Iterable<int> ids) {
    Haptics.selection();
    setState(() {
      if (ids.every(_selected.contains)) {
        for (final id in ids) {
          _selected.remove(id);
          _partial.remove(id);
        }
      } else {
        _selected.addAll(ids);
      }
    });
  }

  void _setPartial(int surah, bool partial) {
    if (_partial.contains(surah) == partial) return;
    Haptics.selection();
    setState(() {
      if (partial) {
        _partial.add(surah);
      } else {
        _partial.remove(surah);
      }
    });
  }

  void _back() {
    if (_saving) return;
    if (_step == _Step.pick) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      switch (_step) {
        case _Step.pick:
          break;
        case _Step.partial:
          _step = _Step.pick;
        case _Step.amounts:
          _step = _Step.partial;
        case _Step.summary:
          _step = _selected.isEmpty
              ? _Step.pick
              : _partial.isEmpty
                  ? _Step.partial
                  : _Step.amounts;
      }
    });
  }

  Future<void> _next() async {
    switch (_step) {
      case _Step.pick:
        setState(() => _step = _selected.isEmpty ? _Step.summary : _Step.partial);
      case _Step.partial:
        setState(() => _step = _partial.isEmpty ? _Step.summary : _Step.amounts);
      case _Step.amounts:
        final missing = _partialInOrder.where(_isMissing);
        if (missing.isEmpty) {
          setState(() {
            _showMissing = false;
            _step = _Step.summary;
          });
          return;
        }
        Haptics.warning();
        setState(() => _showMissing = true);
        final card = _amountKeys[missing.first]?.currentContext;
        if (card != null) {
          await Scrollable.ensureVisible(card, alignment: 0.1, duration: const Duration(milliseconds: 300));
        }
      case _Step.summary:
        await _confirm();
    }
  }

  /// A partial surah counts only from its first whole set on.
  bool _isMissing(int surah) => PriorKnowledgeService.snapDown(surah, _upTo[surah] ?? 0) == 0;

  /// «لا أحفظ منها ما يكفي»: takes the surah out of the answers.
  void _remove(int surah) {
    Haptics.selection();
    setState(() {
      _selected.remove(surah);
      _partial.remove(surah);
      _upTo.remove(surah);
      if (_partial.isEmpty) _step = _selected.isEmpty ? _Step.pick : _Step.partial;
    });
  }

  Future<void> _confirm() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<AppStore>().applyPriorKnowledge(_answers, firstPassDays: _firstPassDays);
      Haptics.success();
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final stepIndex = _Step.values.indexOf(_step) + 1;
    final totalSteps = _Step.values.length;
    final Widget body;
    final String action;
    switch (_step) {
      case _Step.pick:
        body = _PickStep(
          surahs: _surahs,
          selected: _selected,
          onToggle: _toggle,
          onToggleGroup: _toggleGroup,
        );
        action = 'متابعة';
      case _Step.partial:
        body = _PartialStep(
          selected: (_selected.toList()..sort()),
          partial: _partial,
          onChanged: _setPartial,
        );
        action = 'متابعة';
      case _Step.amounts:
        body = _AmountsStep(
          surahs: _partialInOrder,
          upTo: _upTo,
          keyFor: (surah) => _amountKeys.putIfAbsent(surah, GlobalKey.new),
          showMissing: _showMissing,
          onChanged: (surah, value) => setState(() => _upTo[surah] = value),
          onRemove: _remove,
        );
        action = 'متابعة';
      case _Step.summary:
        body = _SummaryStep(
          answers: _answers,
          firstPassDays: _firstPassDays,
          onFirstPassChanged: (days) => setState(() => _firstPassDays = days),
        );
        action = 'تأكيد وبدء الخطة';
    }

    // The phone's Back button goes to the previous step, as the arrow does.
    return PopScope(
      canPop: _step == _Step.pick && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: colors.background,
          appBar: AppBar(
            flexibleSpace: const HeaderBackground(),
            leading: IconButton(
              icon: const BackButtonIcon(),
              onPressed: _saving ? null : _back,
              tooltip: 'الرجوع',
            ),
            centerTitle: true,
            title: Text(
              'ما أحفظه بالفعل',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: AppColors.onHeader),
            ),
            actions: [
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.onHeaderSoft.withValues(alpha: 0.5)),
                      borderRadius: BorderRadius.circular(100),
                    ),
                    child: Text(
                      '${ArabicNumbers.toArabicDigits(stepIndex)} من ${ArabicNumbers.toArabicDigits(totalSteps)}',
                      semanticsLabel:
                          'الخطوة ${ArabicNumbers.toArabicDigits(stepIndex)} من ${ArabicNumbers.toArabicDigits(totalSteps)}',
                      style: text.labelSmall?.copyWith(
                        color: AppColors.onHeader,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(12),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    for (var i = 1; i <= totalSteps; i++)
                      Expanded(
                        child: Container(
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          decoration: BoxDecoration(
                            color: i <= stepIndex ? AppColors.gold : Colors.white.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(child: body),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: colors.card,
                  border: Border(top: BorderSide(color: colors.border)),
                ),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      if (_step == _Step.pick || _step == _Step.summary) ...[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_step == _Step.pick) ...[
                                Text(
                                  _selected.isEmpty
                                      ? 'لم تختر أي سورة'
                                      : 'اخترت ${ArabicNumbers.formatSurahCount(_selected.length, genitive: true)}',
                                  style: text.titleMedium?.copyWith(
                                    color: context.kColors.ink(AppColors.primary),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ] else ...[
                                Text(
                                  'إجمالي ما تحفظه',
                                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                                ),
                                Text(
                                  _selected.isEmpty ? 'لا شيء بعد' : ArabicNumbers.formatSurahCount(_selected.length),
                                  style: text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ]
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: _step == _Step.pick || _step == _Step.summary ? 0 : 1,
                        child: FilledButton(
                          onPressed: _saving ? null : _next,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            backgroundColor: AppColors.fill(AppColors.primary),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(action,
                                  style: text.titleSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
                              if (_step != _Step.summary) ...[
                                const SizedBox(width: 8),
                                const Icon(Icons.arrow_forward, size: 20),
                              ] else ...[
                                const SizedBox(width: 8),
                                const Icon(AppIcons.circleCheck, size: 20),
                              ],
                            ],
                          ),
                        ),
                      ),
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

/// Whether [surah] answers the search [query]: its name or its number.
bool _matches(Surah surah, String query) {
  final q = normalizeForSearch(query);
  return normalizeForSearch(surah.arabicName).contains(q) || surah.name.toLowerCase().contains(q) || '${surah.id}' == q;
}

// ------------------------------------------------------------------ step 1

class _PickStep extends StatefulWidget {
  final List<Surah> surahs;
  final Set<int> selected;
  final ValueChanged<int> onToggle;
  final ValueChanged<Iterable<int>> onToggleGroup;

  const _PickStep({
    required this.surahs,
    required this.selected,
    required this.onToggle,
    required this.onToggleGroup,
  });

  @override
  State<_PickStep> createState() => _PickStepState();
}

class _PickStepState extends State<_PickStep> {
  final GlobalKey _field = GlobalKey();
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static final List<int> _juzAmma = [for (var i = 78; i <= 114; i++) i];
  static final List<int> _juzTabarak = [for (var i = 67; i <= 77; i++) i];

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final q = _search.text.trim();
    final shown = widget.surahs.where((s) => _matches(s, q)).toList();
    final all = widget.surahs.map((s) => s.id);
    // One scroll view, so the keyboard cannot push the list off the screen.
    // While searching only the field and what it found are shown.
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (q.isEmpty) ...[
                Text(
                  'اختر السور التي تحفظها، كاملة أو جزئيًا',
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  'حدد السور التي أتممت حفظها أو تحفظ أجزاءً منها لنبني لك جدول مراجعة دقيق.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
                const SizedBox(height: 16),
              ],
              TextField(
                key: _field,
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث عن سورة...',
                  prefixIcon: Icon(Icons.search, color: colors.textTertiary),
                  filled: true,
                  fillColor: colors.card,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: colors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary),
                  ),
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          icon: Icon(Icons.close, color: colors.textTertiary),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              if (q.isEmpty) ...[
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _QuickPick(
                        label: 'جزء عمّ',
                        icon: AppIcons.bookmarkCheck,
                        active: _juzAmma.every(widget.selected.contains),
                        onTap: () => widget.onToggleGroup(_juzAmma),
                      ),
                      const SizedBox(width: 8),
                      _QuickPick(
                        label: 'جزء تبارك',
                        icon: null,
                        active: _juzTabarak.every(widget.selected.contains),
                        onTap: () => widget.onToggleGroup(_juzTabarak),
                      ),
                      const SizedBox(width: 8),
                      _QuickPick(
                        label: 'الكل',
                        icon: AppIcons.listChecks,
                        active: all.every(widget.selected.contains),
                        onTap: () => widget.onToggleGroup(all),
                      ),
                      if (widget.selected.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        _QuickPick(
                          label: 'مسح',
                          icon: AppIcons.rotateCcw,
                          active: false,
                          isDestructive: true,
                          onTap: () => widget.onToggleGroup(widget.selected.toList()),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'قائمة السور المتاحة',
                    style: text.labelSmall?.copyWith(color: colors.textSecondary),
                  ),
                  Text(
                    '${ArabicNumbers.toArabicDigits(shown.length)} من ١١٤ معروضة',
                    style: text.labelSmall
                        ?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          )),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.builder(
            itemCount: shown.length,
            itemBuilder: (context, i) {
              final surah = shown[i];
              final selected = widget.selected.contains(surah.id);
              return _SurahRow(
                surah: surah,
                selected: selected,
                onTap: () => widget.onToggle(surah.id),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _QuickPick extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool active;
  final bool isDestructive;
  final VoidCallback onTap;

  const _QuickPick({
    required this.label,
    this.icon,
    required this.active,
    this.isDestructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final Color bgColor = active ? colors.tint(AppColors.primary) : colors.card;
    final Color borderColor = active ? AppColors.primary : colors.border;
    final Color textColor = active
        ? AppColors.primary
        : (isDestructive ? AppColors.tertiary : colors.textSecondary); // using tertiary for clear/error if not defined

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(100),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(100),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(100),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16, color: context.kColors.ink(textColor)),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: text.labelMedium?.copyWith(color: context.kColors.ink(textColor), fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SurahRow extends StatelessWidget {
  final Surah surah;
  final bool selected;
  final VoidCallback onTap;
  const _SurahRow({required this.surah, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected ? colors.tint(AppColors.primary) : colors.card,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? AppColors.primary : colors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.fill(AppColors.primary) : colors.subtleFill,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Center(
                    child: Text(
                      ArabicNumbers.toArabicDigits(surah.id),
                      style: text.titleMedium?.copyWith(
                        color: selected ? Colors.white : colors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(surah.arabicName, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      Text(
                        '${ArabicNumbers.formatVerseCount(surah.verseCount)} · الجزء ${ArabicNumbers.toArabicDigits(QuranDivisions.juzOf(surah.id, 1))}',
                        style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: AppColors.fill(AppColors.primary),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(AppIcons.check, size: 18, color: Colors.white),
                  )
                else
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      border: Border.all(color: colors.border, width: 2),
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ step 2

class _PartialStep extends StatefulWidget {
  final List<int> selected;
  final Set<int> partial;
  final void Function(int surah, bool partial) onChanged;

  const _PartialStep({required this.selected, required this.partial, required this.onChanged});

  @override
  State<_PartialStep> createState() => _PartialStepState();
}

class _PartialStepState extends State<_PartialStep> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final q = _search.text.trim();

    final full = widget.selected.where((s) => !widget.partial.contains(s));
    final part = widget.selected.where(widget.partial.contains).toList();

    final shownFull = q.isEmpty ? full.toList() : full.where((id) => _matches(QuranData.getSurahById(id), q)).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('أي هذه السور لا تحفظها كاملة؟', style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(
          'انقل السور التي تحفظ بعض آياتها فقط إلى قسم «جزئيًا» لتحديد المدى لاحقًا بدقة وسهولة.',
          style: text.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 24),

        // Partial Surahs Container (Visual Emphasis Lane)
        DragTarget<int>(
          onWillAcceptWithDetails: (d) => !widget.partial.contains(d.data),
          onAcceptWithDetails: (d) {
            Haptics.selection();
            widget.onChanged(d.data, true);
          },
          builder: (context, candidates, _) {
            final hovering = candidates.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: hovering
                    ? colors.tint(AppColors.secondary)
                    : colors.tint(AppColors.secondary).withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: hovering ? AppColors.secondary : colors.border),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: AppColors.secondary.withValues(alpha: 0.15),
                                shape: BoxShape.circle,
                              ),
                              child:
                                  Icon(AppIcons.hourglass, size: 16, color: context.kColors.ink(AppColors.secondary)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('سور جزئيًا', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                                  Text('ستحدد نطاق آياتها في الخطوة التالية',
                                      style: text.bodySmall?.copyWith(color: context.kColors.ink(AppColors.secondary))),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          part.isEmpty ? '٠' : ArabicNumbers.formatSurahCount(part.length),
                          style: text.labelMedium
                              ?.copyWith(color: context.kColors.ink(AppColors.secondary), fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  if (part.isNotEmpty) const SizedBox(height: 12),
                  for (final id in part) ...[
                    _SurahMoveCard(
                      surahId: id,
                      isPartial: true,
                      onMove: () {
                        Haptics.selection();
                        widget.onChanged(id, false);
                      },
                    ),
                    if (id != part.last) const SizedBox(height: 8),
                  ],
                ],
              ),
            );
          },
        ),

        const SizedBox(height: 24),

        // Complete Surahs Section
        DragTarget<int>(
          onWillAcceptWithDetails: (d) => widget.partial.contains(d.data),
          onAcceptWithDetails: (d) {
            Haptics.selection();
            widget.onChanged(d.data, false);
          },
          builder: (context, candidates, _) {
            final hovering = candidates.isNotEmpty;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: hovering ? Border.all(color: AppColors.primary, width: 2) : null,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: colors.tint(AppColors.primary),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(AppIcons.circleCheck, size: 16, color: context.kColors.ink(AppColors.primary)),
                          ),
                          const SizedBox(width: 8),
                          Text('سور كاملة', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: colors.card,
                          borderRadius: BorderRadius.circular(100),
                          border: Border.all(color: colors.border),
                        ),
                        child: Text(
                          full.isEmpty ? '٠' : ArabicNumbers.formatSurahCount(full.length),
                          style: text.labelMedium
                              ?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'البحث في السور الكاملة...',
                      prefixIcon: Icon(Icons.search, color: colors.textTertiary),
                      filled: true,
                      fillColor: colors.card,
                      contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: colors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.primary),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final id in shownFull) ...[
                    _SurahMoveCard(
                      surahId: id,
                      isPartial: false,
                      onMove: () {
                        Haptics.selection();
                        widget.onChanged(id, true);
                      },
                    ),
                    if (id != shownFull.last) const SizedBox(height: 8),
                  ],
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _SurahMoveCard extends StatelessWidget {
  final int surahId;
  final bool isPartial;
  final VoidCallback onMove;

  const _SurahMoveCard({
    required this.surahId,
    required this.isPartial,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final surah = QuranData.getSurahById(surahId);
    final canBePartial = QuranData.setsForSurah(surahId).length > 1;

    Widget cardContent = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isPartial ? AppColors.secondary.withValues(alpha: 0.15) : colors.subtleFill,
              shape: BoxShape.circle,
              border: isPartial ? null : Border.all(color: colors.border),
            ),
            child: Center(
              child: Text(
                ArabicNumbers.toArabicDigits(surah.id),
                style: text.titleMedium?.copyWith(
                  color: isPartial ? colors.ink(AppColors.secondary) : colors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(surah.arabicName, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text(
                  '${ArabicNumbers.formatVerseCount(surah.verseCount)} · الجزء ${ArabicNumbers.toArabicDigits(QuranDivisions.juzOf(surah.id, 1))}',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          // A surah of a single set is known whole or not at all.
          if (canBePartial) ...[
            const SizedBox(width: 8),
            InkWell(
              onTap: onMove,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                constraints: const BoxConstraints(minHeight: 44),
                alignment: Alignment.center,
                child: Text(
                  isPartial ? 'إرجاع لكاملة' : 'تحويل لجزئي',
                  style: text.labelMedium?.copyWith(color: colors.ink(AppColors.primary), fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!canBePartial) return cardContent;
    return LongPressDraggable<int>(
      data: surahId,
      onDragStarted: Haptics.selection,
      feedback: Material(
        color: Colors.transparent,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(width: MediaQuery.sizeOf(context).width - 32, child: cardContent),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: cardContent),
      child: cardContent,
    );
  }
}

// ------------------------------------------------------------------ step 3

class _AmountsStep extends StatelessWidget {
  final List<int> surahs;
  final Map<int, int> upTo;
  final GlobalKey Function(int surah) keyFor;
  final bool showMissing;
  final void Function(int surah, int value) onChanged;
  final ValueChanged<int> onRemove;

  const _AmountsStep({
    required this.surahs,
    required this.upTo,
    required this.keyFor,
    required this.showMissing,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    // Not a lazy list: «متابعة» scrolls to a card that may be far below.
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('إلى أي آية تحفظ؟', style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(
            'يُحتسب الحفظ بمجموعات كاملة، فيُقرَّب الرقم إلى نهاية آخر مجموعة تحفظها.',
            style: text.bodyMedium?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 24),
          for (final id in surahs)
            _AmountCard(
              key: keyFor(id),
              surahId: id,
              value: upTo[id] ?? 0,
              showMissing: showMissing,
              onChanged: (v) => onChanged(id, v),
              onRemove: () => onRemove(id),
            ),
        ],
      ),
    );
  }
}

class _AmountCard extends StatefulWidget {
  final int surahId;
  final int value;
  final bool showMissing;
  final ValueChanged<int> onChanged;
  final VoidCallback onRemove;
  const _AmountCard({
    super.key,
    required this.surahId,
    required this.value,
    required this.showMissing,
    required this.onChanged,
    required this.onRemove,
  });

  @override
  State<_AmountCard> createState() => _AmountCardState();
}

class _AmountCardState extends State<_AmountCard> {
  late final TextEditingController _controller = TextEditingController(text: _format(widget.value));

  static String _format(int value) => value == 0 ? '' : ArabicNumbers.toArabicDigits(value);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Accepts Western and Arabic-Indic digits.
  static int _parse(String raw) {
    final western = raw.replaceAllMapped(RegExp('[٠-٩]'), (m) => (m[0]!.codeUnitAt(0) - 0x660).toString());
    final digits = western.replaceAll(RegExp('[^0-9]'), '');
    // More digits than any surah has ayat: "all of it", cut by the caller.
    return digits.length > 6 ? 999999 : int.tryParse(digits) ?? 0;
  }

  void _updateValue(int newValue) {
    final surah = QuranData.getSurahById(widget.surahId);
    final clamped = newValue.clamp(0, surah.verseCount);
    final shown = _format(clamped);
    _controller.value = TextEditingValue(text: shown, selection: TextSelection.collapsed(offset: shown.length));
    widget.onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final surah = QuranData.getSurahById(widget.surahId);
    final snapped = PriorKnowledgeService.snapDown(widget.surahId, widget.value);
    final firstSetEnd = QuranData.setsForSurah(widget.surahId).first.endVerse;
    final quarter = (surah.verseCount / 4).round();
    final half = (surah.verseCount / 2).round();
    final missing = widget.showMissing && snapped == 0;

    final String hint;
    final Color hintColor;
    final Color hintBgColor;
    final IconData hintIcon;

    if (widget.value <= 0) {
      hint = 'أدخل رقم آخر آية تحفظها من السورة';
      hintColor = widget.showMissing ? AppColors.danger : colors.textSecondary;
      hintBgColor = widget.showMissing ? colors.tint(AppColors.danger) : colors.subtleFill;
      hintIcon = AppIcons.info;
    } else if (snapped == 0) {
      hint = 'أول مجموعة تنتهي عند الآية ${ArabicNumbers.toArabicDigits(firstSetEnd)}، وما دونها لا يُحتسب';
      hintColor = widget.showMissing ? AppColors.danger : AppColors.amber;
      hintBgColor = colors.tint(hintColor);
      hintIcon = AppIcons.triangleAlert;
    } else if (snapped == surah.verseCount) {
      hint = 'هذه السورة كاملة — ستُحتسب محفوظة كلها';
      hintColor = AppColors.primary;
      hintBgColor = colors.tint(AppColors.primary);
      hintIcon = AppIcons.circleCheck;
    } else {
      hint =
          'تُحتسب ${ArabicNumbers.formatVerseCount(snapped)} (حتى الآية ${ArabicNumbers.toArabicDigits(snapped)})، وستبدأ الحفظ الجديد من الآية ${ArabicNumbers.toArabicDigits(snapped + 1)}';
      hintColor = AppColors.primary;
      hintBgColor = colors.tint(AppColors.primary);
      hintIcon = AppIcons.circleCheck;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(context, border: missing ? AppColors.danger : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(surah.arabicName, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          Text(
            '${ArabicNumbers.formatVerseCount(surah.verseCount)} · الجزء ${ArabicNumbers.toArabicDigits(QuranDivisions.juzOf(surah.id, 1))}',
            style: text.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _AmountButton(
                icon: Icons.remove,
                label: 'أنقص آية',
                onTap: widget.value > 0 ? () => _updateValue(widget.value - 1) : null,
              ),
              Expanded(
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]'))],
                  style: text.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.ink(AppColors.primary),
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 4),
                    hintText: '؟',
                    hintStyle: text.displaySmall?.copyWith(color: colors.textTertiary),
                  ),
                  onChanged: (v) => _updateValue(_parse(v)),
                ),
              ),
              _AmountButton(
                icon: Icons.add,
                label: 'زد آية',
                onTap: widget.value < surah.verseCount ? () => _updateValue(widget.value + 1) : null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (quarter >= firstSetEnd) _PresetButton(label: 'الربع الأول', onTap: () => _updateValue(quarter)),
              if (half >= firstSetEnd) _PresetButton(label: 'النصف', onTap: () => _updateValue(half)),
              if (surah.verseCount >= 20) ...[
                _PresetButton(label: '+١٠', onTap: () => _updateValue(widget.value + 10)),
                _PresetButton(label: '−١٠', onTap: () => _updateValue(widget.value - 10)),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: hintBgColor,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(hintIcon, size: 18, color: context.kColors.ink(hintColor)),
                const SizedBox(width: 8),
                Expanded(
                  child:
                      Text(hint, style: text.bodySmall?.copyWith(color: context.kColors.ink(hintColor), height: 1.4)),
                ),
              ],
            ),
          ),
          if (missing)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: widget.onRemove, child: const Text('إزالة السورة من القائمة')),
            ),
        ],
      ),
    );
  }
}

/// The large − and + beside the amount.
class _AmountButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _AmountButton({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final color = onTap == null ? colors.textTertiary : colors.ink(AppColors.primary);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: onTap == null ? colors.subtleFill : colors.tint(AppColors.primary),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(width: 52, height: 52, child: Icon(icon, color: color)),
        ),
      ),
    );
  }
}

class _PresetButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _PresetButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          label,
          style: text.labelMedium?.copyWith(color: colors.textSecondary, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ step 4

class _SummaryStep extends StatelessWidget {
  final Map<int, int> answers;
  final int? firstPassDays;
  final ValueChanged<int?> onFirstPassChanged;

  const _SummaryStep({
    required this.answers,
    required this.firstPassDays,
    required this.onFirstPassChanged,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final store = context.read<AppStore>();
    final known = PriorKnowledgeService.knownSetIds(answers);
    final verses = PriorKnowledgeService.knownVerseCount(answers);
    final full = <int>[];
    final partial = <int, int>{};
    answers.forEach((surah, upTo) {
      final snapped = PriorKnowledgeService.snapDown(surah, upTo);
      if (snapped == 0) return;
      if (snapped == QuranData.getSurahById(surah).verseCount) {
        full.add(surah);
      } else {
        partial[surah] = snapped;
      }
    });
    full.sort();
    // The first set that will be neither known nor already worked on.
    VerseSet? start;
    for (final s in store.settings.newOrder.apply(store.allSets)) {
      if (!known.contains(s.id) && !(s.isStarted && !s.priorKnowledge)) {
        start = s;
        break;
      }
    }
    final startLabel = start == null
        ? 'لا يوجد — كل القرآن محفوظ'
        : '${QuranData.getSurahById(start.surahId).arabicName} ${ArabicNumbers.toArabicDigits(start.startVerse)}';

    Widget stat(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
            decoration: BoxDecoration(
              color: colors.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                Text(value,
                    style: text.headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold, color: context.kColors.ink(AppColors.primary))),
                const SizedBox(height: 4),
                Text(label, style: text.labelSmall?.copyWith(color: colors.textSecondary), textAlign: TextAlign.center),
              ],
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('ملخص ما تحفظه', style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Text(
          'راجع تفاصيل حفظك السابق قبل اعتماد الخطة النهائية.',
          style: text.bodyMedium?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            stat(ArabicNumbers.toArabicDigits(verses), '${ArabicNumbers.verseUnit(verses)} محفوظة'),
            const SizedBox(width: 12),
            stat(ArabicNumbers.formatPercentage(verses / QuranDivisions.totalVerses), 'من القرآن'),
            const SizedBox(width: 12),
            stat(ArabicNumbers.toArabicDigits(full.length), 'سور كاملة'),
          ],
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.tint(AppColors.primary).withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
          ),
          child: Row(
            children: [
              const ArtIcon(Art.flag, size: 54),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('سيبدأ الحفظ الجديد من:',
                        style: text.bodySmall?.copyWith(color: context.kColors.ink(AppColors.primary))),
                    Text(
                      startLabel,
                      style: text.titleMedium
                          ?.copyWith(color: context.kColors.ink(AppColors.primary), fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        _FirstPassChoice(answers: answers, days: firstPassDays, onChanged: onFirstPassChanged),
        if (full.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.subtleFill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(ArabicNumbers.toArabicDigits(full.length),
                    style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 8),
              Text('سور كاملة', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final id in full)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(100),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(AppIcons.circleCheck, size: 16, color: context.kColors.ink(AppColors.primary)),
                      const SizedBox(width: 6),
                      Text(
                        QuranData.getSurahById(id).arabicName,
                        style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (partial.isNotEmpty) ...[
          const SizedBox(height: 24),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.subtleFill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(ArabicNumbers.toArabicDigits(partial.length),
                    style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 8),
              Text('سور جزئية', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 12),
          for (final e in (partial.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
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
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.15),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        ArabicNumbers.toArabicDigits(e.key),
                        style: text.titleSmall
                            ?.copyWith(color: context.kColors.ink(AppColors.secondary), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(QuranData.getSurahById(e.key).arabicName,
                            style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                        Text('حتى الآية ${ArabicNumbers.toArabicDigits(e.value)}',
                            style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.subtleFill,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(AppIcons.info, size: 20, color: colors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  answers.isEmpty
                      ? 'لن يُحتسب أي حفظ سابق وستبدأ من ${start == null ? 'الفاتحة' : QuranData.getSurahById(start.surahId).arabicName}.'
                      : 'سيُحتسب ما تحفظه محفوظًا من الآن، وتُراجَع آخر ${ArabicNumbers.formatVerseCount(store.settings.reviewWindowVerses)} قبل نقطة البداية من اليوم الأول، ويُوزَّع الباقي على الأيام التالية ضمن المراجعة البعيدة. يمكنك تصحيح ذلك في أي وقت من الإعدادات.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary, height: 1.5),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// «كم يستغرق أول مرور؟»: how fast everything already known gets its first
/// review. Shown only when the usual pace would take longer than a month.
class _FirstPassChoice extends StatelessWidget {
  final Map<int, int> answers;
  final int? days;
  final ValueChanged<int?> onChanged;

  const _FirstPassChoice({required this.answers, required this.days, required this.onChanged});

  static const List<int> _lengths = [30, 60, 90, 180];

  @override
  Widget build(BuildContext context) {
    final store = context.read<AppStore>();
    final usual = store.firstPass(answers);
    if (usual.days <= _lengths.first) return const SizedBox.shrink();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final chosen = days == null || days! >= usual.days ? null : days;
    final result = chosen == null ? usual : store.firstPass(answers, days: chosen);
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('كم يستغرق أول مرور على محفوظك؟', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            'كلما قصرت المدة زادت المراجعة اليومية.',
            style: text.bodySmall?.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final d in [..._lengths.where((d) => d < usual.days), null])
                ChoiceChip(
                  label: Text(
                    d == null
                        ? '${ArabicNumbers.formatDayCount(usual.days)} (المعتاد)'
                        : ArabicNumbers.formatDayCount(d),
                  ),
                  selected: chosen == d,
                  showCheckmark: false,
                  selectedColor: AppColors.fill(AppColors.primary),
                  backgroundColor: colors.card,
                  side: BorderSide(color: chosen == d ? AppColors.primary : colors.border),
                  labelStyle: text.labelLarge?.copyWith(color: chosen == d ? Colors.white : colors.textPrimary),
                  onSelected: (_) {
                    Haptics.selection();
                    onChanged(d);
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'نحو ${ArabicNumbers.formatVerseCount(result.dailyVerses)} مراجعةً كل يوم',
            style: text.bodyMedium?.copyWith(color: colors.ink(AppColors.primary), fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
