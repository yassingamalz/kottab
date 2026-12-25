import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_icons.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/screens/help/help_screen.dart';
import 'package:kottab/utils/arabic_numbers.dart';
import 'package:kottab/widgets/shared/header_background.dart';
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
              '• كل ما تسجله (الجلسات، الأخطاء، التقدم، الإعدادات، الاسم) يُحفظ على جهازك.\n'
              '• إذا كان النسخ الاحتياطي في أندرويد مفعّلًا، فقد يحفظ النظام نسخة من بيانات التطبيق في حسابك على Google. تتحكم في ذلك من إعدادات الجهاز، ولا تصل إلينا هذه النسخة.\n'
              '• لا يوجد حساب، ولا تتبع، ولا إعلانات، ولا أدوات تحليل.\n'
              '• التطبيق لا يحتاج إلى الإنترنت.\n'
              '• النسخة الاحتياطية من داخل التطبيق ملف تنشئه أنت وتقرر أين تحفظه أو تشاركه.\n'
              '• الإشعارات تُجدول محليًا على الجهاز.\n\n'
              'حذف التطبيق أو "إعادة تعيين البيانات" يمحو بياناتك من الجهاز.',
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

    Widget tile(String art, String title, String subtitle, {VoidCallback? onTap}) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            leading: ArtIcon(art, size: 46),
            title: Text(title),
            subtitle: Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary, height: 1.5)),
            trailing: onTap == null ? null : Icon(AppIcons.externalLink, size: 18, color: colors.textTertiary),
            onTap: onTap,
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('عن التطبيق')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Column(
                children: [
                  const ArtIcon(Art.quran, size: 112),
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
            tile(Art.books, 'نبذة',
                'تطبيق مفتوح المصدر لتنظيم حفظ القرآن الكريم بأسلوب "المراجعة المتباعدة مع نافذة مراجعة متحركة".'),
            tile(Art.lantern, 'الفلسفة',
                'ورد صغير كل يوم، ومراجعة لا تنقطع، وتثبيت قبل الانتقال. التطبيق يخطط ويتابع، والحفظ من مصحفك.'),
            tile(Art.shield, 'سياسة الخصوصية', 'لا نجمع بياناتك ولا نرسلها. اضغط للتفاصيل.', onTap: _showPrivacy),
            tile(Art.quranCheck, 'بيانات المصحف',
                'علامات الأجزاء والأحزاب والأرباع من بيانات Tanzil.net الوصفية (رخصة CC-BY). الخطان "القاهرة" و"أميري" مرخصان بـ SIL OFL.'),
            tile(Art.bookmark, 'نص الآيات',
                'النص العثماني برواية حفص من مشروع تنزيل، الإصدار 1.1 (Tanzil Project، رخصة CC BY 3.0)، منقول كما هو دون تغيير. اضغط لزيارة tanzil.net.',
                onTap: () => openExternal(context, Uri.parse('https://tanzil.net'))),
            tile(Art.scroll, 'صفحة المشروع', kProjectUrl,
                onTap: () => openExternal(context, Uri.parse(kProjectUrl))),
            tile(Art.mail, 'الإبلاغ عن مشكلة', 'صفحة المشكلات على GitHub',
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
