import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/screens/help/about_screen.dart';
import 'package:kottab/screens/help/faq_screen.dart';
import 'package:kottab/screens/help/tutorial_screen.dart';
import 'package:kottab/widgets/shared/custom_snackbar.dart';
import 'package:kottab/widgets/shared/header_background.dart';
import 'package:url_launcher/url_launcher.dart';

/// Project links used by help and about. Change here only.
const String kProjectUrl = 'https://github.com/yassingamalz/kottab';
const String kIssuesUrl = 'https://github.com/yassingamalz/kottab/issues';

Future<void> openExternal(BuildContext context, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    showCustomSnackBar(context: context, message: 'تعذّر فتح الرابط', type: SnackBarType.error);
  }
}

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;

    Widget card({
      required String art,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) {
      return Material(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ArtIcon(art, size: 52),
                const SizedBox(height: 12),
                Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(subtitle, style: text.bodySmall?.copyWith(color: colors.textSecondary), maxLines: 2),
              ],
            ),
          ),
        ),
      );
    }

    // Two cards side by side, as tall as the taller one: text never overflows
    // a fixed cell, whatever the font size.
    Widget pair(Widget first, Widget second) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: first),
              const SizedBox(width: 12),
              Expanded(child: second),
            ],
          ),
        );

    Widget tip(String art, String title, String body) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArtIcon(art, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                    Text(body, style: text.bodySmall?.copyWith(color: colors.textSecondary, height: 1.5)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(flexibleSpace: const HeaderBackground(), title: const Text('مساعدة ودعم')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            pair(
              card(
                art: Art.quran,
                title: 'شاهد التعليمات',
                subtitle: 'جولة سريعة في التطبيق',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const TutorialScreen()),
                ),
              ),
              card(
                art: Art.help,
                title: 'الأسئلة الشائعة',
                subtitle: 'كيف يعمل الحفظ والمراجعة',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const FaqScreen()),
                ),
              ),
            ),
            const SizedBox(height: 12),
            pair(
              card(
                art: Art.mail,
                title: 'تواصل معنا',
                subtitle: 'أبلغ عن مشكلة أو اقترح ميزة',
                onTap: () => openExternal(context, Uri.parse(kIssuesUrl)),
              ),
              card(
                art: Art.lantern,
                title: 'عن التطبيق',
                subtitle: 'الإصدار والخصوصية',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const AboutScreen()),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text('نصائح للحفظ', style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            tip(Art.flame, 'التتابع اليومي',
                'الاستمرار على ورد صغير كل يوم أفضل من جلسات طويلة متباعدة.'),
            tip(Art.laneRecent, 'راجع قبل أن تحفظ',
                'ابدأ بمراجعة القريب والبعيد ثم انتقل إلى الحفظ الجديد؛ التثبيت أهم من الكمية.'),
            tip(Art.target, 'اضبط الهدف على قدرك',
                'إن تراكمت المراجعات البعيدة فقلّل الآيات الجديدة أو وسّع دورة المجموعة القديمة من تبويب الجدول.'),
            tip(Art.bell, 'استخدم التذكير',
                'فعّل التذكير اليومي في وقت تكون فيه هادئ الذهن.'),
          ],
        ),
      ),
    );
  }
}
