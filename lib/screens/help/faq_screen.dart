import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  static const _sections = <(String, List<(String, String)>)>[
    (
      'أسئلة عامة',
      [
        (
          'ما هو تطبيق كتّاب؟',
          'كتّاب تطبيق لتنظيم حفظ القرآن الكريم ومراجعته. يقسّم المصحف إلى مجموعات صغيرة من الآيات، ويخطط لك كل يوم ما تحفظه وما تراجعه، ويتابع تقدمك. التطبيق لا يعرض نص المصحف؛ استخدمه مع مصحفك.',
        ),
        ('هل التطبيق مجاني؟', 'نعم، كتّاب مجاني بالكامل ومفتوح المصدر، وبياناتك تبقى على جهازك.'),
      ],
    ),
    (
      'الحفظ والمراجعة',
      [
        (
          'ما هي المهام الثلاث اليومية؟',
          '• حفظ جديد: مجموعات جديدة بترتيب المصحف بقدر "آيات جديدة يوميًا".\n'
              '• مراجعة قريبة: آخر ما حفظته — بحجم "حجم مجموعة المراجعة" — يُراجع كل يوم.\n'
              '• مراجعة بعيدة: ما خرج من نافذة المراجعة يعود وفق التكرار المتباعد.',
        ),
        (
          'كيف يعمل التكرار المتباعد؟',
          'كل مجموعة قديمة لها موعد مراجعة. تبدأ الفترة بـ "دورة المجموعة القديمة" (مثلًا ٥ أيام) وتطول مع كل مراجعة جيدة، وتعود قصيرة إذا ضعفت المراجعة. لا تتجاوز الفترة ٦٠ يومًا أبدًا.',
        ),
        (
          'متى تُعدّ المجموعة محفوظة؟',
          'بعد ثلاث مراجعات جيدة متتالية (٧٠٪ فأكثر). المراجعة الضعيفة (أقل من ٥٠٪) تعيد العدّ من البداية، والمجموعة المحفوظة التي تضعف تعود إلى "قيد الحفظ".',
        ),
        (
          'ماذا تعني نسبة الجودة؟',
          'تقديرك الذاتي لإتقان الجلسة: ٩٠٪ فأكثر ممتاز، ٧٠–٨٠٪ جيد ويُحتسب في التثبيت، ٥٠–٦٠٪ متوسط لا يُحتسب ولا يعيد العدّ، وأقل من ٥٠٪ ضعيف.',
        ),
        (
          'كيف أسجل جلسة؟',
          'اضغط على مهمة من الشاشة الرئيسية، أو على زر "+"، أو على أي مجموعة من تبويب السور. اختر النطاق (على حدود المجموعات)، وقيّم الجودة، ثم احفظ. يمكن للجلسة الواحدة أن تغطي عدة مجموعات متتالية.',
        ),
        (
          'هل يمكنني حفظ سورة من آخر المصحف؟',
          'نعم. الخطة التلقائية تسير بترتيب المصحف، لكن يمكنك تسجيل أي مجموعة من تبويب السور في أي وقت وستدخل في دورة المراجعة.',
        ),
        (
          'ما العدد المناسب للآيات الجديدة يوميًا؟',
          'للمبتدئين ننصح بـ ٥ آيات مع التركيز على الجودة. زد العدد تدريجيًا من تبويب الجدول عندما تصبح المراجعات مريحة.',
        ),
      ],
    ),
    (
      'أسئلة تقنية',
      [
        (
          'هل يمكنني نقل بياناتي إلى جهاز آخر؟',
          'نعم. من الإعدادات ← البيانات والنسخ الاحتياطي صدّر ملف JSON وشاركه مع نفسك، ثم استورده على الجهاز الآخر.',
        ),
        ('هل يعمل التطبيق بدون إنترنت؟', 'نعم، جميع الميزات تعمل دون اتصال.'),
        ('كيف أبلّغ عن مشكلة أو أقترح ميزة؟', 'افتح مشكلة على صفحة المشروع من شاشة "مساعدة ودعم" ← "تواصل معنا".'),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(title: const Text('الأسئلة الشائعة')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final section in _sections) ...[
              Padding(
                padding: const EdgeInsets.only(bottom: 8, top: 8),
                child: Text(section.$1,
                    style: text.titleMedium?.copyWith(color: AppColors.primary, fontWeight: FontWeight.bold)),
              ),
              for (final item in section.$2)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      title: Text(item.$1, style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.$2, style: text.bodyMedium?.copyWith(color: colors.textSecondary, height: 1.6)),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
