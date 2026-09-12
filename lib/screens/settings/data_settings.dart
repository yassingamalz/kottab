import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/providers/statistics_provider.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/utils/haptics.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

class DataSettings extends StatefulWidget {
  const DataSettings({super.key});

  @override
  State<DataSettings> createState() => _DataSettingsState();
}

class _DataSettingsState extends State<DataSettings> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
        final ok = await context.read<SettingsProvider>().exportData();
        if (!mounted) return;
        if (!ok) {
          showCustomSnackBar(
              context: context, message: 'تعذّر إنشاء ملف النسخة الاحتياطية', type: SnackBarType.error);
        }
      });

  Future<void> _import() => _run(() async {
        final confirmed = await _confirm(
          title: 'استيراد البيانات',
          body: 'سيتم استبدال جميع بياناتك الحالية بمحتوى النسخة الاحتياطية. هل تريد المتابعة؟',
          action: 'استيراد',
        );
        if (!confirmed || !mounted) return;
        final settings = context.read<SettingsProvider>();
        final outcome = await settings.importData();
        if (!mounted) return;
        switch (outcome) {
          case ImportOutcome.imported:
            showCustomSnackBar(context: context, message: 'تم استيراد البيانات بنجاح', type: SnackBarType.success);
            break;
          case ImportOutcome.cancelled:
            break;
          case ImportOutcome.invalid:
            showCustomSnackBar(
                context: context,
                message: settings.lastImportError ?? 'الملف غير صالح',
                type: SnackBarType.error);
            break;
        }
      });

  Future<void> _reset() => _run(() async {
        final confirmed = await _confirm(
          title: 'إعادة تعيين البيانات',
          body: 'سيتم حذف كل التقدم والجلسات والإعدادات نهائيًا. لا يمكن التراجع عن هذا الإجراء.',
          action: 'حذف كل شيء',
          destructive: true,
        );
        if (!confirmed || !mounted) return;
        await context.read<SettingsProvider>().resetAllData();
        if (!mounted) return;
        showCustomSnackBar(context: context, message: 'تمت إعادة تعيين البيانات', type: SnackBarType.info);
      });

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
    bool destructive = false,
  }) async {
    if (destructive) unawaited(Haptics.warning());
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('إلغاء')),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error)
                  : null,
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final stats = context.watch<StatisticsProvider>().statistics;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    Widget tile({
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: ListTile(
          enabled: !_busy,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          leading: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const ForwardChevron(),
          onTap: onTap,
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('البيانات والنسخ الاحتياطي')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.tint(AppColors.primary),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'بياناتك محفوظة على هذا الجهاز فقط: ${ArabicNumbers.toArabicDigits(stats.totalSessions)} جلسة، '
                '${ArabicNumbers.formatVerseCount(stats.memorizedVerses)} محفوظة. '
                'صدّر نسخة احتياطية قبل تغيير الجهاز.',
                style: text.bodyMedium?.copyWith(color: AppColors.primary, height: 1.5),
              ),
            ),
            tile(
              icon: Icons.upload_outlined,
              color: AppColors.blue,
              title: 'تصدير نسخة احتياطية',
              subtitle: 'ملف JSON يمكن حفظه أو مشاركته',
              onTap: _export,
            ),
            tile(
              icon: Icons.download_outlined,
              color: AppColors.purple,
              title: 'استيراد نسخة احتياطية',
              subtitle: 'يستبدل البيانات الحالية بمحتوى الملف',
              onTap: _import,
            ),
            const SizedBox(height: 8),
            tile(
              icon: Icons.delete_forever_outlined,
              color: const Color(0xFFDC2626),
              title: 'إعادة تعيين البيانات',
              subtitle: 'حذف كل التقدم والجلسات والإعدادات',
              onTap: _reset,
            ),
          ],
        ),
      ),
    );
  }
}
