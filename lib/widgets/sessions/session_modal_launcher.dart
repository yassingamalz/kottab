import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kottab/models/daily_plan.dart';
import 'package:kottab/models/verse_set_model.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/session_provider.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/services/milestones.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/sessions/add_session_modal.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:provider/provider.dart';

/// Opens the session modal for the draft prepared on [SessionProvider] and
/// reports the outcome (snackbar, achievement toast). [context] must be a
/// context that stays mounted after the sheet closes (a screen, not the sheet).
Future<RecordResult?> showSessionModal(BuildContext context) async {
  final result = await showModalBottomSheet<RecordResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AddSessionModal(),
  );
  if (!context.mounted) return result;

  if (result != null) {
    final newly = result.newlyMemorized;
    final reached = result.milestone;
    final success = result.planCompleted || newly.isNotEmpty || reached != null || result.newlyUnlocked.isNotEmpty;
    unawaited(success ? Haptics.success() : Haptics.impact());
    final message = reached != null && (newly.isEmpty || reached.kind != MilestoneKind.rub)
        ? 'ما شاء الله! ${reached.text}'
        : newly.isEmpty
        ? 'تم تسجيل الجلسة بنجاح'
        : 'ما شاء الله! أتممت حفظ ${newly.length == 1 ? 'المجموعة' : ArabicNumbers.formatSetCount(newly.length)}';
    showCustomSnackBar(context: context, message: message, type: SnackBarType.success);

    final settings = context.read<SettingsProvider>();
    for (final a in result.newlyUnlocked) {
      settings.notifyAchievement(a.title, a.description);
    }
  }
  return result;
}

/// Prepares a draft for [set] and opens the modal.
Future<RecordResult?> startSessionForSet(BuildContext context, VerseSet set) {
  context.read<SessionProvider>().startSessionForSet(set);
  return showSessionModal(context);
}

/// Prepares a draft for a planned [task] and opens the modal.
Future<RecordResult?> startSessionForTask(BuildContext context, PlannedTask task) {
  context.read<SessionProvider>().startSessionForTask(task);
  return showSessionModal(context);
}

/// Prepares a draft for the next relevant set of [surahId] and opens the modal.
Future<RecordResult?> startSessionForSurah(BuildContext context, int surahId) {
  context.read<SessionProvider>().startSession(surahId: surahId);
  return showSessionModal(context);
}
