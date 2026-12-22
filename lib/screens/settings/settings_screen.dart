import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/providers/app_store.dart';
import 'package:kottab/providers/settings_provider.dart';
import 'package:kottab/screens/prior_knowledge/prior_knowledge_wizard.dart';
import 'package:kottab/screens/settings/appearance_settings.dart';
import 'package:kottab/screens/settings/data_settings.dart';
import 'package:kottab/screens/settings/notification_settings.dart';
import 'package:kottab/services/prior_knowledge_service.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/forward_chevron.dart';
import 'package:provider/provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final prior = context.watch<AppStore>().priorKnowledge;
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final knownVerses = PriorKnowledgeService.knownVerseCount(prior.knownUpTo);

    Widget tile({
      required IconData icon,
      required Color color,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: colors.tint(color), shape: BoxShape.circle),
                child: Icon(icon, color: context.kColors.ink(color), size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600, color: colors.textPrimary),
                    ),
                    Text(
                      subtitle,
                      style: text.bodySmall?.copyWith(color: colors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const ForwardChevron(),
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
            'الإعدادات',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          children: [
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
                    tile(
                      icon: Icons.person,
                      color: AppColors.primary,
                      title: 'الاسم',
                      subtitle: settings.user.name.isEmpty ? 'لم يُحدَّد بعد' : settings.user.name,
                      onTap: () => showEditNameDialog(context),
                    ),
                    Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    tile(
                      icon: Icons.library_add_check,
                      color: AppColors.secondary,
                      title: 'ما أحفظه بالفعل',
                      subtitle: prior.isEmpty
                          ? 'أدخل ما تحفظه من قبل ليُحتسب ويُراجَع'
                          : '${ArabicNumbers.formatVerseCount(knownVerses)} في ${ArabicNumbers.toArabicDigits(prior.knownUpTo.length)} ${prior.knownUpTo.length <= 10 ? 'سور' : 'سورة'}',
                      onTap: () async {
                        final applied = await PriorKnowledgeWizard.open(context);
                        if (applied && context.mounted) {
                          showCustomSnackBar(
                              context: context, message: 'تم تحديث ما تحفظه', type: SnackBarType.success);
                        }
                      },
                    ),
                  ],
                ),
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
                    tile(
                      icon: Icons.palette,
                      color: AppColors.purple,
                      title: 'المظهر',
                      subtitle: 'الوضع الفاتح والداكن والتفاعل',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const AppearanceSettings()),
                      ),
                    ),
                    Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    tile(
                      icon: Icons.notifications,
                      color: AppColors.amber,
                      title: 'الإشعارات',
                      subtitle: 'التذكير اليومي وإشعارات الإنجازات',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const NotificationSettings()),
                      ),
                    ),
                    Divider(height: 1, color: colors.border, indent: 16, endIndent: 16),
                    tile(
                      icon: Icons.storage,
                      color: AppColors.blue,
                      title: 'البيانات والنسخ الاحتياطي',
                      subtitle: 'تصدير، استيراد، إعادة تعيين',
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const DataSettings()),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            Text(
              'إعدادات خوارزمية الحفظ موجودة في تبويب الجدول.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: colors.textTertiary),
            ),
          ],
        ),
      ),
    );
  }
}

/// Name editor shared by settings and the drawer.
Future<void> showEditNameDialog(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _NameDialog(initial: settings.user.name),
  );
  if (result != null) await settings.setUserName(result);
}

/// Owns its text controller so it outlives the dialog's exit animation
/// (the field is still on screen while the route animates out).
class _NameDialog extends StatefulWidget {
  final String initial;
  const _NameDialog({required this.initial});

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('الاسم'),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLength: 30,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(hintText: 'اكتب اسمك'),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_controller.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }
}

