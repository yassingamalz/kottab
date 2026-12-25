import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/data/quran_divisions.dart';
import 'package:kottab/models/memorization_order.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/services/memorization_rules.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/plan/plan_widgets.dart';
import 'package:kottab/widgets/plan/surah_picker.dart';
import 'package:kottab/widgets/schedule/settings_item.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:kottab/widgets/shared/surface.dart';
import 'package:provider/provider.dart';

/// «ترتيب الحفظ»: where new memorization starts and how it goes on. What a
/// choice brings is shown before it is confirmed.
class OrderScreen extends StatefulWidget {
  const OrderScreen({super.key});

  /// True when an order was confirmed.
  static Future<bool> open(BuildContext context) async =>
      await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const OrderScreen())) ?? false;

  @override
  State<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends State<OrderScreen> {
  late OrderKind _kind;
  late bool _ammaFromNas;
  late int _surah;
  late int _ayah;
  late List<int> _surahs;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = context.read<AppStore>().settings.newOrder;
    _kind = current.kind;
    _ammaFromNas = current.ammaFromNas;
    _surah = current.kind == OrderKind.fromPlace ? current.startSurah : 2;
    _ayah = current.startAyah;
    _surahs = [...current.surahs];
  }

  /// What is chosen on the page; null while no surah is picked yet.
  MemorizationOrder? get _draft => _kind == OrderKind.surahs && _surahs.isEmpty
      ? null
      : MemorizationOrder(
          kind: _kind,
          ammaFromNas: _ammaFromNas,
          startSurah: _surah,
          startAyah: _ayah,
          surahs: List.unmodifiable(_surahs),
        );

  void _select(OrderKind kind) {
    Haptics.selection();
    setState(() => _kind = kind);
    if (kind == OrderKind.surahs && _surahs.isEmpty) _pickSurahs();
  }

  Future<void> _pickSurahs() async {
    final store = context.read<AppStore>();
    final picked = await pickSurahs(
      context,
      title: 'اختر السور',
      note: 'تُحفظ بترتيب اختيارك، ويمكنك تغييره بعد ذلك.',
      confirm: 'تم',
      surahs: [
        for (final s in store.surahs)
          if (_surahs.contains(s.id) || s.verseSets.any((v) => !v.isStarted)) s.id,
      ],
      selected: _surahs,
    );
    if (picked != null && mounted) setState(() => _surahs = picked);
  }

  Future<void> _confirm(MemorizationOrder order) async {
    final store = context.read<AppStore>();
    if (order.sameChoice(store.settings.newOrder)) return Navigator.of(context).pop(true);
    int? finishFirst;
    final left = store.surahLeftBy(order);
    if (left != null) {
      final finish = await _askToFinish(store, left);
      if (finish == null || !mounted) return;
      if (finish) finishFirst = left;
    }
    setState(() => _saving = true);
    await store.setNewOrder(order, finishFirst: finishFirst);
    if (mounted) Navigator.of(context).pop(true);
  }

  /// Leaving a surah half way is the user's decision.
  Future<bool?> _askToFinish(AppStore store, int surahId) {
    final surah = 'سورة ${QuranData.getSurahById(surahId).arabicName}';
    final today = MemorizationRules.isSameDay(store.orderStartDay, store.now);
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text('هل تُتمّ $surah أولًا؟'),
          content: Text(
            'أنت الآن في وسطها. يمكنك إتمامها ثم البدء بالترتيب الجديد، أو البدء به ${today ? 'الآن' : 'من الغد'}. '
            'ما حفظته منها يبقى في المراجعة في الحالتين.',
          ),
          actionsAlignment: MainAxisAlignment.center,
          actionsOverflowAlignment: OverflowBarAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(today ? 'أبدأ بالجديد الآن' : 'أبدأ بالجديد غدًا'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('أُتمّها أولًا'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('ترتيب الحفظ')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _option(OrderKind.mushaf, 'ترتيب المصحف', 'من حيث وصلت إلى سورة الناس'),
            _option(OrderKind.baqarahThenAmma, 'البقرة ثم جزء عمّ', 'ثم بقية السور بترتيب المصحف', extra: _direction()),
            _option(OrderKind.ammaFirst, 'جزء عمّ أولًا', 'ثم بقية السور بترتيب المصحف', extra: _direction()),
            _option(OrderKind.fromPlace, 'من موضع أختاره', 'سورة أو جزء أو آية', extra: _place()),
            _option(OrderKind.surahs, 'سور أختارها وأرتّبها', 'ثم بقية السور بترتيب المصحف', extra: _chosen()),
          ],
        ),
        bottomNavigationBar: _Summary(
          order: draft,
          onConfirm: draft == null || _saving ? null : () => _confirm(draft),
        ),
      ),
    );
  }

  Widget _option(OrderKind kind, String title, String subtitle, {Widget? extra}) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final on = _kind == kind;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: cardDecoration(
        context,
        border: on ? AppColors.primary : null,
        color: on ? Color.alphaBlend(colors.tint(AppColors.primary), colors.card) : null,
      ),
      child: Column(
        children: [
          Material(
            type: MaterialType.transparency,
            child: MergeSemantics(
              child: Semantics(
                checked: on,
                inMutuallyExclusiveGroup: true,
                child: InkWell(
                  onTap: () => _select(kind),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    child: Row(
                      children: [
                        Icon(
                          on ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: on ? colors.ink(AppColors.primary) : colors.textTertiary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                              Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (on && extra != null) Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 14), child: extra),
        ],
      ),
    );
  }

  /// The thirtieth juz from its end, as children learn it, or from its start.
  Widget _direction() {
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: true, label: Text('من الناس')),
              ButtonSegment(value: false, label: Text('من النبأ')),
            ],
            selected: {_ammaFromNas},
            showSelectedIcon: false,
            style: segmentedStyle(context),
            onSelectionChanged: (v) {
              Haptics.selection();
              setState(() => _ammaFromNas = v.first);
            },
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'آيات كل سورة تُحفظ دائمًا من أولها إلى آخرها.',
          style: text.bodySmall?.copyWith(color: context.kColors.textSecondary),
        ),
      ],
    );
  }

  Widget _place() {
    InputDecoration decoration(String label) => InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        );
    final juzStarts = [for (var j = 0; j < QuranDivisions.juzCount; j++) QuranDivisions.rubStarts[j * 8]];
    final juz = juzStarts.indexOf((_surah, _ayah));
    void go(int surah, int ayah) => setState(() {
          _surah = surah;
          _ayah = ayah;
        });
    return Column(
      children: [
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              flex: 3,
              child: DropdownButtonFormField<int>(
                value: _surah,
                isExpanded: true,
                decoration: decoration('السورة'),
                items: [
                  for (final s in QuranData.getAllSurahs())
                    DropdownMenuItem(
                      value: s.id,
                      child: Text('${ArabicNumbers.toArabicDigits(s.id)}. ${s.arabicName}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (v) => go(v!, 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: DropdownButtonFormField<int>(
                key: ValueKey(_surah),
                value: _ayah,
                isExpanded: true,
                decoration: decoration('الآية'),
                items: [
                  for (var a = 1; a <= QuranData.getSurahById(_surah).verseCount; a++)
                    DropdownMenuItem(value: a, child: Text(ArabicNumbers.toArabicDigits(a))),
                ],
                onChanged: (v) => go(_surah, v!),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: juz < 0 ? null : juz,
          isExpanded: true,
          decoration: decoration('أو من أول جزء'),
          items: [
            for (var j = 0; j < juzStarts.length; j++)
              DropdownMenuItem(
                value: j,
                child: Text(
                  'الجزء ${ArabicNumbers.toArabicDigits(j + 1)}: '
                  '${QuranData.getSurahById(juzStarts[j].$1).arabicName} ${ArabicNumbers.toArabicDigits(juzStarts[j].$2)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (j) => go(juzStarts[j!].$1, juzStarts[j].$2),
        ),
      ],
    );
  }

  Widget _chosen() {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Column(
      children: [
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (from, to) => setState(() {
            final id = _surahs.removeAt(from);
            _surahs.insert(to > from ? to - 1 : to, id);
          }),
          children: [
            for (final (i, id) in _surahs.indexed)
              Row(
                key: ValueKey(id),
                children: [
                  ReorderableDragStartListener(
                    index: i,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Icon(Icons.drag_handle, color: colors.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${ArabicNumbers.toArabicDigits(i + 1)}. ${QuranData.getSurahById(id).arabicName}',
                      style: text.titleSmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'إزالة ${QuranData.getSurahById(id).arabicName}',
                    icon: Icon(Icons.close, color: colors.textSecondary),
                    onPressed: () => setState(() => _surahs.remove(id)),
                  ),
                ],
              ),
          ],
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _pickSurahs,
            icon: const Icon(Icons.add),
            label: Text(_surahs.isEmpty ? 'اختر السور' : 'أضف أو أزل سورًا'),
          ),
        ),
      ],
    );
  }
}

/// What the choice brings, above the button that confirms it.
class _Summary extends StatelessWidget {
  final MemorizationOrder? order;
  final VoidCallback? onConfirm;

  const _Summary({required this.order, required this.onConfirm});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final order = this.order;
    final first = order == null ? null : store.nextNewSet(order);
    final then = order == null || order.chosenSurahs.isEmpty ? null : store.nextAfterChosen(order);
    final goal = order == null ? null : ForecastGoal.current(order, store.allSets);
    final days = goal == null
        ? null
        : store.forecastWith(store.settings.copyWith(newOrder: store.scheduleOrder(order!)))?.daysFor(goal);
    final tomorrow = !MemorizationRules.isSameDay(store.orderStartDay, store.now) &&
        !(order?.sameChoice(store.settings.newOrder) ?? true);
    return Container(
      decoration: BoxDecoration(color: colors.card, border: Border(top: BorderSide(color: colors.border))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (order == null)
                Text('اختر سورة واحدة على الأقل.', style: text.bodyMedium)
              else ...[
                if (first != null)
                  PlanLine(
                    tomorrow ? 'تبدأ غدًا من' : 'تبدأ من',
                    MemorizationOrder.placeLabel(first.surahId, first.startVerse),
                  ),
                if (goal != null && days != null)
                  PlanLine('تُتمّ ${goal.label} في', ArabicNumbers.formatEstimate(days)),
                if (then != null && then.id != first?.id)
                  PlanLine('ثم تتابع من', MemorizationOrder.placeLabel(then.surahId, then.startVerse)),
                const SizedBox(height: 2),
                Text(
                  tomorrow
                      ? 'سجّلت حفظ اليوم، فيبدأ الترتيب الجديد غدًا. ما حفظته ومراجعته كما هما.'
                      : 'ما حفظته ومراجعته كما هما.',
                  style: text.bodySmall?.copyWith(color: colors.textSecondary),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onConfirm,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                  icon: const Icon(AppIcons.check, size: 20),
                  label: const Text('اعتماد الترتيب'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
