import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/plan/station_sheet.dart';
import 'package:provider/provider.dart';

/// Asks what has to be asked on Home, one thing at a time: the station of a
/// surah just finished, then «وصلت إلى سورة …», once, the day the new lane
/// reaches a surah the user already memorizes part of.
class ReachPromptHost extends StatefulWidget {
  final Widget child;
  const ReachPromptHost({super.key, required this.child});

  @override
  State<ReachPromptHost> createState() => _ReachPromptHostState();
}

class _ReachPromptHostState extends State<ReachPromptHost> {
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final pending = context.watch<ScheduleProvider>().pendingReachPrompt;
    final station = context.select<AppStore, int?>((s) => s.pendingStation);
    // Not over another page or the session sheet: closing that would close
    // the question instead.
    final onTop = ModalRoute.of(context)?.isCurrent ?? true;
    if (onTop && !_asking && (station != null || pending != null)) {
      _asking = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
          await (station != null ? showStation(context, station) : _ask(pending!));
        }
        if (mounted) setState(() => _asking = false);
      });
    }
    return widget.child;
  }

  Future<void> _ask(int surahId) async {
    if (!mounted) return;
    final schedule = context.read<ScheduleProvider>();
    final known = schedule.priorKnowledge.knownUpTo[surahId] ?? 0;
    final surah = QuranData.getSurahById(surahId);
    Haptics.impact();
    final repeatFirst = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          icon: const ArtIcon(Art.quran, size: 64),
          title: Text('وصلت إلى سورة ${surah.arabicName}'),
          content: Text(
            'ذكرت أنك تحفظ منها ${ArabicNumbers.formatVerseCount(known)}. '
            'هل تراجعها أولًا قبل متابعة الحفظ الجديد؟\n\n'
            'المراجعة تكون على أيام بحجم مجموعة المراجعة '
            '(${schedule.settings.reviewWindowLabel} يوميًا) '
            'ويتوقف الحفظ الجديد حتى تنتهي.',
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('تابع الحفظ الجديد'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('راجع ما أحفظه أولًا'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (repeatFirst != null) {
      await schedule.answerReachPrompt(surahId, repeatFirst: repeatFirst);
    }
  }
}
