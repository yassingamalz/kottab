import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/quran_data.dart';
import 'package:kottab/providers/schedule_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:provider/provider.dart';

/// Shows «وصلت إلى سورة …» once, the day the new lane reaches a surah the
/// user already memorizes part of, and records the answer.
class ReachPromptHost extends StatefulWidget {
  final Widget child;
  const ReachPromptHost({super.key, required this.child});

  @override
  State<ReachPromptHost> createState() => _ReachPromptHostState();
}

class _ReachPromptHostState extends State<ReachPromptHost> {
  int? _asking;

  @override
  Widget build(BuildContext context) {
    final pending = context.watch<ScheduleProvider>().pendingReachPrompt;
    if (pending != null && _asking != pending) {
      _asking = pending;
      WidgetsBinding.instance.addPostFrameCallback((_) => _ask(pending));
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
          icon: const Icon(Icons.auto_stories, color: AppColors.primary, size: 36),
          title: Text('وصلت إلى سورة ${surah.arabicName}'),
          content: Text(
            'ذكرت أنك تحفظ منها ${ArabicNumbers.formatVerseCount(known)}. '
            'هل تراجعها أولًا قبل متابعة الحفظ الجديد؟\n\n'
            'المراجعة تكون على أيام بحجم مجموعة المراجعة '
            '(${ArabicNumbers.formatVerseCount(schedule.reviewWindowVerses)} يوميًا) '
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
    _asking = null;
  }
}
