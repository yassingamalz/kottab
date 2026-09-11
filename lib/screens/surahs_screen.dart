import 'package:flutter/material.dart';
import 'package:kottab/providers/quran_provider.dart';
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

  void _ensureVisible(int surahId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[surahId]?.currentContext;
      if (ctx != null && mounted) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.05,
          duration: const Duration(milliseconds: 300),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<QuranProvider>();
    if (provider.isLoading) return const Center(child: CircularProgressIndicator());

    final expanded = provider.expandedSurahId;
    if (expanded != null && expanded != _lastExpanded) {
      _lastExpanded = expanded;
      _ensureVisible(expanded);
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
            onToggle: provider.toggleSurahExpanded,
            onSetTap: (set) => startSessionForSet(context, set),
          );
        },
      ),
    );
  }
}
