import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/data/app_repository.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:provider/provider.dart';

/// Shown instead of the app when the stored data cannot be read. Nothing is
/// written until the user decides; every way out swaps this screen for the
/// app (`KottabApp` follows `AppStore.loadError`).
class LoadErrorScreen extends StatefulWidget {
  const LoadErrorScreen({super.key});

  @override
  State<LoadErrorScreen> createState() => _LoadErrorScreenState();
}

class _LoadErrorScreenState extends State<LoadErrorScreen> {
  bool _busy = false;

  static const _names = {
    AppRepository.keyUser: 'الاسم وتقدم الأيام',
    AppRepository.keySettings: 'الإعدادات',
    AppRepository.keySets: 'تقدم الحفظ والمراجعة',
    AppRepository.keySessions: 'سجل الجلسات',
    AppRepository.keyAchievements: 'الإنجازات',
    AppRepository.keyPriorKnowledge: 'ما تحفظه من قبل',
  };

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _error(String message) =>
      showCustomSnackBar(context: context, message: message, type: SnackBarType.error);

  Future<void> _retry() => _run(() async {
        await context.read<AppStore>().load();
        if (mounted && context.read<AppStore>().loadError != null) _error('ما زالت القراءة متعذّرة');
      });

  Future<void> _import() => _run(() async {
        final settings = context.read<SettingsProvider>();
        final outcome = await settings.importData();
        if (outcome == ImportOutcome.invalid && mounted) _error(settings.lastImportError ?? 'الملف غير صالح');
      });

  Future<void> _share() => _run(() async {
        final ok = await context.read<SettingsProvider>().shareUnreadableData();
        if (!ok && mounted) _error('تعذّر إنشاء الملف');
      });

  Future<void> _continue(String names) => _run(() async {
        final store = context.read<AppStore>();
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => Directionality(
            textDirection: TextDirection.rtl,
            child: AlertDialog(
              title: const Text('المتابعة دون البيانات التالفة؟'),
              content: Text('لن يظهر في التطبيق ما تعذّرت قراءته من: $names. '
                  'تبقى نسخة منه على الجهاز، ويمكنك استيراد نسخة احتياطية لاحقًا.'),
              actions: [
                TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('إلغاء')),
                FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('متابعة')),
              ],
            ),
          ),
        );
        if (confirmed ?? false) await store.load(acceptUnreadable: true);
      });

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final error = context.watch<AppStore>().loadError;
    final names = error is UnreadableDataException
        ? error.documents.map((key) => _names[key] ?? key).join('، ')
        : null;
    const Widget gap = SizedBox(height: 12);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: ArtIcon(Art.warning, size: 88)),
                  const SizedBox(height: 16),
                  Text('تعذّرت قراءة بياناتك', style: text.headlineSmall, textAlign: TextAlign.center),
                  gap,
                  Text(
                    names == null
                        ? 'لم يتمكن التطبيق من فتح التخزين على الجهاز. لم يتغير شيء في بياناتك؛ أعد المحاولة، أو أعد تشغيل الهاتف.'
                        : 'تلف جزء من البيانات المحفوظة على الجهاز: $names. لم يُحذف شيء، واحتفظ التطبيق بنسخة مما تعذّرت قراءته.',
                    style: text.bodyMedium?.copyWith(color: colors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  if (names != null) ...[
                    FilledButton(onPressed: _busy ? null : _import, child: const Text('استيراد نسخة احتياطية')),
                    gap,
                  ],
                  OutlinedButton(onPressed: _busy ? null : _retry, child: const Text('إعادة المحاولة')),
                  if (names != null) ...[
                    gap,
                    OutlinedButton(
                      onPressed: _busy ? null : _share,
                      child: const Text('مشاركة نسخة من البيانات التالفة', textAlign: TextAlign.center),
                    ),
                    gap,
                    TextButton(
                      onPressed: _busy ? null : () => _continue(names),
                      child: const Text('المتابعة بما أمكن قراءته'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
