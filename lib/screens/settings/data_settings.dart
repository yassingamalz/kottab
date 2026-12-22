import 'dart:async';

import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/app_store.dart';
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

  Future<void> _shareUnreadable() => _run(() async {
        final ok = await context.read<SettingsProvider>().shareUnreadableData();
        if (!ok && mounted) {
          showCustomSnackBar(context: context, message: 'تعذّر إنشاء الملف', type: SnackBarType.error);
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
                  ? FilledButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.error,
                      foregroundColor: Theme.of(context).colorScheme.onError,
                    )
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

    Widget actionRow({
      required IconData icon,
      required Color iconColor,
      required Color bgColor,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      bool isDestructive = false,
    }) {
      return InkWell(
        onTap: _busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
                child: Icon(icon, color: context.kColors.ink(iconColor), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isDestructive ? Theme.of(context).colorScheme.error : colors.textPrimary),
                    ),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                    ),
                  ],
                ),
              ),
              _busy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : ForwardChevron(
                      color: isDestructive ? Theme.of(context).colorScheme.error.withValues(alpha: 0.7) : colors.textTertiary,
                    ),
            ],
          ),
        ),
      );
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: colors.card,
          scrolledUnderElevation: 0,
          elevation: 0,
          centerTitle: true,
          title: Text(
            'البيانات والنسخ الاحتياطي',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.tint(AppColors.primary),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(top: 2),
                    decoration: BoxDecoration(color: colors.tint(AppColors.primary), shape: BoxShape.circle),
                    child: Icon(Icons.verified_user, color: context.kColors.ink(AppColors.primary), size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'تخزين محلي آمن',
                          style: text.labelMedium?.copyWith(fontWeight: FontWeight.bold, color: context.kColors.ink(AppColors.primary)),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'بياناتك محفوظة على هذا الجهاز فقط: ${ArabicNumbers.toArabicDigits(stats.totalSessions)} جلسة، '
                          '${ArabicNumbers.formatVerseCount(stats.memorizedVerses)} محفوظة. '
                          'صدّر نسخة احتياطية قبل تغيير الجهاز.',
                          style: text.bodyMedium?.copyWith(color: colors.textPrimary, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.border),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  children: [
                    actionRow(
                      icon: Icons.upload_file,
                      iconColor: AppColors.secondary,
                      bgColor: colors.tint(AppColors.secondary),
                      title: 'تصدير نسخة احتياطية',
                      subtitle: 'ملف JSON يمكن حفظه أو مشاركته',
                      onTap: _export,
                    ),
                    Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    actionRow(
                      icon: Icons.download,
                      iconColor: AppColors.primary,
                      bgColor: colors.tint(AppColors.primary),
                      title: 'استيراد نسخة احتياطية',
                      subtitle: 'يستبدل البيانات الحالية بمحتوى الملف',
                      onTap: _import,
                    ),
                    Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    if (context.watch<AppStore>().unreadableCopies.isNotEmpty) ...[
                      actionRow(
                        icon: Icons.warning_amber_rounded,
                        iconColor: AppColors.amber,
                        bgColor: colors.tint(AppColors.amber),
                        title: 'مشاركة البيانات التالفة',
                        subtitle: 'نسخة محفوظة مما تعذّرت قراءته',
                        onTap: _shareUnreadable,
                      ),
                      Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    ],
                    actionRow(
                      icon: Icons.delete_sweep,
                      iconColor: Theme.of(context).colorScheme.error,
                      bgColor: Theme.of(context).colorScheme.error.withValues(alpha: 0.1),
                      title: 'إعادة تعيين البيانات',
                      subtitle: 'حذف كل التقدم والجلسات والإعدادات',
                      onTap: _reset,
                      isDestructive: true,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'إعدادات خوارزمية الحفظ موجودة في تبويب الجدول.',
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
