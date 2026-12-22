import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/screens/help/help_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key});

  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _version = '${info.version} (${info.buildNumber})');
    }).catchError((_) {});
  }

  void _showPrivacy() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: const Text('سياسة الخصوصية'),
          content: const SingleChildScrollView(
            child: Text(
              'كتّاب لا يجمع أي بيانات شخصية ولا يرسلها إلى أي خادم.\n\n'
              '• كل ما تسجله (الجلسات، التقدم، الإعدادات، الاسم) يُحفظ محليًا على جهازك فقط.\n'
              '• لا يوجد حساب، ولا تتبع، ولا إعلانات، ولا أدوات تحليل.\n'
              '• التطبيق لا يحتاج إلى الإنترنت.\n'
              '• النسخة الاحتياطية ملف تنشئه أنت وتقرر أين تحفظه أو تشاركه.\n'
              '• الإشعارات تُجدول محليًا على الجهاز.\n\n'
              'حذف التطبيق أو "إعادة تعيين البيانات" يمحو كل شيء نهائيًا.',
              style: TextStyle(height: 1.6),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('حسنًا')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    Widget tile(IconData icon, String title, String subtitle, {VoidCallback? onTap}) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            leading: Icon(icon, color: context.kColors.ink(AppColors.primary)),
            title: Text(title),
            subtitle: Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary, height: 1.5)),
            trailing: onTap == null ? null : Icon(Icons.open_in_new, size: 18, color: colors.textTertiary),
            onTap: onTap,
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('عن التطبيق')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(color: AppColors.fill(AppColors.primary), borderRadius: BorderRadius.circular(24)),
                    child: const Icon(Icons.menu_book, size: 44, color: Colors.white),
                  ),
                  const SizedBox(height: 12),
                  Text('كتّاب', style: text.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  Text('رفيقك في حفظ القرآن', style: text.bodyMedium?.copyWith(color: colors.textSecondary)),
                  if (_version.isNotEmpty)
                    Text('الإصدار ${ArabicNumbers.convertDigits(_version)}',
                        style: text.bodySmall?.copyWith(color: colors.textTertiary)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            tile(Icons.info_outline, 'نبذة',
                'تطبيق مفتوح المصدر لتنظيم حفظ القرآن الكريم بأسلوب "المراجعة المتباعدة مع نافذة مراجعة متحركة".'),
            tile(Icons.lightbulb_outline, 'الفلسفة',
                'ورد صغير كل يوم، ومراجعة لا تنقطع، وتثبيت قبل الانتقال. التطبيق يخطط ويتابع، والحفظ من مصحفك.'),
            tile(Icons.privacy_tip_outlined, 'سياسة الخصوصية', 'بياناتك على جهازك فقط. اضغط للتفاصيل.', onTap: _showPrivacy),
            tile(Icons.dataset_outlined, 'بيانات المصحف',
                'علامات الأجزاء والأحزاب والأرباع من بيانات Tanzil.net الوصفية (رخصة CC-BY). الخطان "القاهرة" و"أميري" مرخصان بـ SIL OFL.'),
            tile(Icons.code, 'صفحة المشروع', kProjectUrl,
                onTap: () => openExternal(context, Uri.parse(kProjectUrl))),
            tile(Icons.bug_report_outlined, 'الإبلاغ عن مشكلة', 'صفحة المشكلات على GitHub',
                onTap: () => openExternal(context, Uri.parse(kIssuesUrl))),
            const SizedBox(height: 16),
            Text('صُنع بحب لخدمة كتاب الله',
                textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: colors.textTertiary)),
          ],
        ),
      ),
    );
  }
}
