import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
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

  List<Surah> get _surahs => QuranData.getAllSurahs();

  @override
  void initState() {
    super.initState();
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
    setState(() {
      switch (_step) {
        case _Step.pick:
          Navigator.of(context).pop(false);
        case _Step.partial:
          _step = _Step.pick;
        case _Step.amounts:
          _step = _Step.partial;
        case _Step.summary:
          _step = _partial.isEmpty ? _Step.partial : _Step.amounts;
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
        setState(() => _step = _Step.summary);
      case _Step.summary:
        await _confirm();
    }
  }

  Future<void> _confirm() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<AppStore>().applyPriorKnowledge(_answers);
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
          onChanged: (surah, value) => setState(() => _upTo[surah] = value),
        );
        action = 'متابعة';
      case _Step.summary:
        body = _SummaryStep(answers: _answers);
        action = 'تأكيد';
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('ما أحفظه بالفعل'),
          leading: IconButton(
            tooltip: 'رجوع',
            icon: const Icon(Icons.arrow_forward),
            onPressed: _saving ? null : _back,
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: Text(
                  '${ArabicNumbers.toArabicDigits(stepIndex)} من ${ArabicNumbers.toArabicDigits(_Step.values.length)}',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(child: body),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: colors.card,
                border: Border(top: BorderSide(color: colors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _selected.isEmpty ? 'لم تختر أي سورة' : 'اخترت ${_countLabel(_selected.length)}',
                        style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      ),
                    ),
                    FilledButton(
                      onPressed: _saving ? null : _next,
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12)),
                      child: Text(action),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _countLabel(int n) {
    if (n == 1) return 'سورة واحدة';
    if (n == 2) return 'سورتين';
    if (n <= 10) return '${ArabicNumbers.toArabicDigits(n)} سور';
    return '${ArabicNumbers.toArabicDigits(n)} سورة';
  }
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
    final shown = q.isEmpty
        ? widget.surahs
        : widget.surahs
            .where((s) => s.arabicName.contains(q) || s.name.toLowerCase().contains(q.toLowerCase()) || '${s.id}' == q)
            .toList();
    final all = widget.surahs.map((s) => s.id);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('اختر السور التي تحفظها، كاملة أو جزئيًا',
                  style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('في الخطوة التالية تحدد ما لم تكمله منها.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _QuickPick(
                      label: 'جزء عمّ',
                      active: _juzAmma.every(widget.selected.contains),
                      onTap: () => widget.onToggleGroup(_juzAmma)),
                  _QuickPick(
                      label: 'جزء تبارك',
                      active: _juzTabarak.every(widget.selected.contains),
                      onTap: () => widget.onToggleGroup(_juzTabarak)),
                  _QuickPick(
                      label: 'الكل',
                      active: all.every(widget.selected.contains),
                      onTap: () => widget.onToggleGroup(all)),
                  if (widget.selected.isNotEmpty)
                    _QuickPick(
                        label: 'مسح', active: false, onTap: () => widget.onToggleGroup(widget.selected.toList())),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث عن سورة',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  suffixIcon: q.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
  final bool active;
  final VoidCallback onTap;
  const _QuickPick({required this.label, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: active,
      showCheckmark: false,
      selectedColor: context.kColors.tint(AppColors.primary),
      onSelected: (_) => onTap(),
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
    return Material(
      color: selected ? colors.tint(AppColors.primary) : colors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? AppColors.primary.withValues(alpha: 0.5) : colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : colors.subtleFill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    ArabicNumbers.toArabicDigits(surah.id),
                    style: text.labelLarge?.copyWith(
                      color: selected ? Colors.white : colors.textSecondary,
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
                    Text(surah.arabicName, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(
                      '${ArabicNumbers.formatVerseCount(surah.verseCount)} · الجزء ${ArabicNumbers.toArabicDigits(QuranDivisions.juzOf(surah.id, 1))}',
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.check_circle : Icons.circle_outlined,
                color: selected ? AppColors.primary : colors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ step 2

class _PartialStep extends StatelessWidget {
  final List<int> selected;
  final Set<int> partial;
  final void Function(int surah, bool partial) onChanged;

  const _PartialStep({required this.selected, required this.partial, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final full = selected.where((s) => !partial.contains(s)).toList();
    final part = selected.where(partial.contains).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('أي هذه السور لا تحفظها كاملة؟', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
          'اضغط مطوّلًا على السورة واسحبها إلى «جزئيًا»، أو اضغط زر النقل بجانبها.',
          style: text.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 16),
        _DropSection(
          title: 'كاملة',
          icon: Icons.check_circle_outline,
          color: AppColors.primary,
          surahs: full,
          emptyHint: 'اسحب إلى هنا السور التي تحفظها كاملة',
          onAccept: (s) => onChanged(s, false),
          onMove: (s) => onChanged(s, true),
          moveTooltip: 'نقل إلى جزئيًا',
        ),
        const SizedBox(height: 16),
        _DropSection(
          title: 'جزئيًا',
          icon: Icons.hourglass_bottom,
          color: AppColors.amber,
          surahs: part,
          emptyHint: 'اسحب إلى هنا السور التي تحفظ جزءًا منها',
          onAccept: (s) => onChanged(s, true),
          onMove: (s) => onChanged(s, false),
          moveTooltip: 'نقل إلى كاملة',
        ),
      ],
    );
  }
}

class _DropSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<int> surahs;
  final String emptyHint;
  final ValueChanged<int> onAccept;
  final ValueChanged<int> onMove;
  final String moveTooltip;

  const _DropSection({
    required this.title,
    required this.icon,
    required this.color,
    required this.surahs,
    required this.emptyHint,
    required this.onAccept,
    required this.onMove,
    required this.moveTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return DragTarget<int>(
      onWillAcceptWithDetails: (d) => !surahs.contains(d.data),
      onAcceptWithDetails: (d) {
        Haptics.selection();
        onAccept(d.data);
      },
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: hovering ? colors.tint(color) : colors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: hovering ? color : colors.border, width: hovering ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 20),
                  const SizedBox(width: 8),
                  Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold, color: color)),
                  const Spacer(),
                  Text(ArabicNumbers.toArabicDigits(surahs.length),
                      style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                ],
              ),
              const SizedBox(height: 8),
              if (surahs.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(emptyHint,
                      textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: colors.textTertiary)),
                )
              else
                for (final id in surahs)
                  _DraggableSurah(
                    surahId: id,
                    color: color,
                    moveTooltip: moveTooltip,
                    onMove: () {
                      Haptics.selection();
                      onMove(id);
                    },
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _DraggableSurah extends StatelessWidget {
  final int surahId;
  final Color color;
  final String moveTooltip;
  final VoidCallback onMove;

  const _DraggableSurah({
    required this.surahId,
    required this.color,
    required this.moveTooltip,
    required this.onMove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final surah = QuranData.getSurahById(surahId);
    Widget chip({bool dragging = false}) => Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: dragging ? colors.tint(color) : colors.subtleFill,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: dragging ? color : colors.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.drag_indicator, size: 18, color: colors.textTertiary),
              const SizedBox(width: 6),
              Text(surah.arabicName, style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(width: 6),
              Text(ArabicNumbers.formatVerseCount(surah.verseCount),
                  style: text.bodySmall?.copyWith(color: colors.textSecondary)),
              const Spacer(),
              IconButton(
                tooltip: moveTooltip,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.swap_vert, color: color),
                onPressed: dragging ? null : onMove,
              ),
            ],
          ),
        );
    return LongPressDraggable<int>(
      data: surahId,
      onDragStarted: Haptics.selection,
      feedback: Material(
        color: Colors.transparent,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(width: MediaQuery.sizeOf(context).width - 56, child: chip(dragging: true)),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.3, child: chip()),
      child: chip(),
    );
  }
}

// ------------------------------------------------------------------ step 3

class _AmountsStep extends StatelessWidget {
  final List<int> surahs;
  final Map<int, int> upTo;
  final void Function(int surah, int value) onChanged;

  const _AmountsStep({required this.surahs, required this.upTo, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('إلى أي آية تحفظ؟', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(
          'يُحتسب الحفظ بمجموعات كاملة، فيُقرَّب الرقم إلى نهاية آخر مجموعة تحفظها.',
          style: text.bodySmall?.copyWith(color: colors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final id in surahs)
          _AmountCard(
            key: ValueKey('amount-$id'),
            surahId: id,
            value: upTo[id] ?? 0,
            onChanged: (v) => onChanged(id, v),
          ),
      ],
    );
  }
}

class _AmountCard extends StatefulWidget {
  final int surahId;
  final int value;
  final ValueChanged<int> onChanged;
  const _AmountCard({super.key, required this.surahId, required this.value, required this.onChanged});

  @override
  State<_AmountCard> createState() => _AmountCardState();
}

class _AmountCardState extends State<_AmountCard> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.value == 0 ? '' : ArabicNumbers.toArabicDigits(widget.value));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Accepts Western and Arabic-Indic digits.
  static int _parse(String raw) {
    final western = raw.replaceAllMapped(RegExp('[٠-٩]'), (m) => (m[0]!.codeUnitAt(0) - 0x660).toString());
    return int.tryParse(western.trim()) ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final surah = QuranData.getSurahById(widget.surahId);
    final snapped = PriorKnowledgeService.snapDown(widget.surahId, widget.value);
    final String hint;
    final Color hintColor;
    if (widget.value <= 0) {
      hint = 'أدخل رقم آخر آية تحفظها من السورة';
      hintColor = colors.textTertiary;
    } else if (snapped == 0) {
      hint = 'لم تكتمل أي مجموعة بعد — أدخل رقمًا أكبر أو انقل السورة إلى «كاملة»';
      hintColor = AppColors.amber;
    } else if (snapped == surah.verseCount) {
      hint = 'هذه السورة كاملة — ستُحتسب محفوظة كلها';
      hintColor = AppColors.primary;
    } else {
      hint =
          'تُحتسب ${ArabicNumbers.formatVerseCount(snapped)} (حتى الآية ${ArabicNumbers.toArabicDigits(snapped)})، وستبدأ الحفظ الجديد من الآية ${ArabicNumbers.toArabicDigits(snapped + 1)}';
      hintColor = AppColors.primary;
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(surah.arabicName, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(ArabicNumbers.formatVerseCount(surah.verseCount),
                        style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                  ],
                ),
              ),
              SizedBox(
                width: 120,
                child: TextField(
                  controller: _controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9٠-٩]'))],
                  decoration: const InputDecoration(labelText: 'حتى الآية', isDense: true),
                  onChanged: (v) => widget.onChanged(_parse(v).clamp(0, surah.verseCount)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(hint, style: text.bodySmall?.copyWith(color: hintColor)),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------------ step 4

class _SummaryStep extends StatelessWidget {
  final Map<int, int> answers;
  const _SummaryStep({required this.answers});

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
    for (final s in store.allSets) {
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
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: colors.subtleFill, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                Text(value, style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                Text(label, style: text.bodySmall?.copyWith(color: colors.textSecondary), textAlign: TextAlign.center),
              ],
            ),
          ),
        );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('ملخص ما تحفظه', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(
          children: [
            stat(ArabicNumbers.toArabicDigits(verses), 'آية محفوظة'),
            const SizedBox(width: 8),
            stat(ArabicNumbers.formatPercentage(verses / QuranDivisions.totalVerses), 'من القرآن'),
            const SizedBox(width: 8),
            stat(ArabicNumbers.toArabicDigits(full.length), 'سور كاملة'),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: colors.tint(AppColors.primary),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              const Icon(Icons.play_circle_outline, color: AppColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'سيبدأ الحفظ الجديد من: $startLabel',
                  style: text.titleSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
        if (partial.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('سور جزئية', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          for (final e in (partial.entries.toList()..sort((a, b) => a.key.compareTo(b.key))))
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• ${QuranData.getSurahById(e.key).arabicName}: حتى الآية ${ArabicNumbers.toArabicDigits(e.value)}',
                style: text.bodyMedium,
              ),
            ),
        ],
        if (full.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('سور كاملة', style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final id in full)
                Chip(
                  label: Text(QuranData.getSurahById(id).arabicName),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
        ],
        const SizedBox(height: 16),
        Text(
          answers.isEmpty
              ? 'لن يُحتسب أي حفظ سابق وستبدأ من الفاتحة.'
              : 'سيُحتسب ما تحفظه محفوظًا من الآن، وتُراجَع آخر ${ArabicNumbers.formatVerseCount(store.settings.reviewWindowVerses)} قبل نقطة البداية من اليوم الأول، ويُراجَع الباقي على أيام ضمن المراجعة البعيدة. يمكنك تصحيح ذلك في أي وقت من الإعدادات.',
          style: text.bodySmall?.copyWith(color: colors.textSecondary),
        ),
      ],
    );
  }
}
