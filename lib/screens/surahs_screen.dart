import 'package:flutter/material.dart';
import 'package:kottab/models/surah_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/quran_provider.dart';
import 'package:kottab/services/forecast_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/sessions/session_modal_launcher.dart';
import 'package:kottab/widgets/surahs/surah_card.dart';
import 'package:provider/provider.dart';

/// All 114 surahs with their sets; any set can be recorded from here.
class SurahsScreen extends StatefulWidget {
  const SurahsScreen({super.key});

  @override
  State<SurahsScreen> createState() => _SurahsScreenState();
}

class _SurahsScreenState extends State<SurahsScreen> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  int? _lastExpanded;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls the card of [surahId] (the [index]-th row) to the top of the
  /// list. Rows are built lazily, so a card far down the list may not exist
  /// yet: jump close to it first (all collapsed rows share one height),
  /// then align it precisely once it has been built.
  void _ensureVisible(int surahId, int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _keys[surahId]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx, alignment: 0.05, duration: const Duration(milliseconds: 300));
        return;
      }
      if (!_scroll.hasClients) return;
      final builtRow = _keys.values.map((k) => k.currentContext?.size?.height).whereType<double>();
      if (builtRow.isEmpty) return;
      final rowHeight = builtRow.first; // includes the card's bottom margin
      final estimate = 16 + index * rowHeight;
      _scroll.jumpTo(estimate.clamp(0.0, _scroll.position.maxScrollExtent));
      _ensureVisible(surahId, index);
    });
  }

  /// «بدأت ٦٧ من ٢٨٦ آية · تُتمّها في نحو ٤ أسابيع», for the surah in
  /// progress only.
  String? _forecast(Surah surah) {
    final store = context.read<AppStore>();
    if (store.surahInProgress != surah.id) return null;
    final days = store.forecast?.daysFor(ForecastGoal.surah(surah.id));
    if (days == null) return null;
    final begun = surah.memorizedVerseCount + surah.inProgressVerseCount;
    return 'بدأت ${ArabicNumbers.toArabicDigits(begun)} من ${ArabicNumbers.formatVerseCount(surah.verseCount)}'
        ' · تُتمّها في ${ArabicNumbers.formatEstimate(days)}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuranProvider>();
    final now = context.read<AppStore>().now;
    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    final expanded = provider.expandedSurahId;
    if (expanded != null && expanded != _lastExpanded) {
      _lastExpanded = expanded;
      _ensureVisible(expanded, provider.surahs.indexWhere((s) => s.id == expanded));
    } else if (expanded == null) {
      _lastExpanded = null;
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: provider.surahs.length,
        itemBuilder: (context, index) {
          final surah = provider.surahs[index];
          final key = _keys.putIfAbsent(surah.id, GlobalKey.new);
          return SurahCard(
            key: key,
            surah: surah,
            isExpanded: expanded == surah.id,
            reviewsToGraduate: provider.reviewsToGraduate,
            now: now,
            forecast: expanded == surah.id ? _forecast(surah) : null,
            onToggle: provider.toggleSurahExpanded,
            onSetTap: (set) => startSessionForSet(context, set),
          );
        },
      ),
    );
  }
}
