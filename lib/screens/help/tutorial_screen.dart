import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

/// Five-page walkthrough. Calls [onFinished] when completed or skipped; when
/// no callback is given it simply pops (help-menu replay).
class TutorialScreen extends StatefulWidget {
  final VoidCallback? onFinished;

  const TutorialScreen({super.key, this.onFinished});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final PageController _controller = PageController();
  int _page = 0;

  static const _pages = [
    (
      icon: Icons.menu_book,
      color: AppColors.primary,
      title: 'مرحبًا بك في كتّاب',
      body: 'رفيقك في رحلة حفظ القرآن الكريم: خطة يومية واضحة، ومراجعة لا تُنسى.',
    ),
    (
      icon: Icons.view_agenda_outlined,
      color: AppColors.secondary,
      title: 'مهامك كل يوم',
      body: 'حفظ جديد بقدر هدفك في أيام الحفظ التي تختارها، ومراجعة قريبة لآخر ما حفظت، ومراجعة بعيدة لما ثبت في صدرك.',
    ),
    (
      icon: Icons.auto_awesome,
      color: AppColors.purple,
      title: 'المراجعة المتباعدة',
      body: 'قيّم كل جلسة؛ المجموعات الجيدة تعود على فترات أطول، والضعيفة تعود سريعًا. تُعدّ المجموعة محفوظة بعد ثلاث مراجعات جيدة متتالية.',
    ),
    (
      icon: Icons.library_add_check_outlined,
      color: AppColors.blue,
      title: 'ابدأ من حيث وصلت',
      body: 'تحفظ سورًا من قبل؟ أخبر التطبيق فيُحتسب لك ويُراجَع، ويبدأ الحفظ الجديد من أول ما لا تحفظه. واختر مقدارك اليومي بعدد الآيات أو بأرباع الحزب.',
    ),
    (
      icon: Icons.local_fire_department,
      color: AppColors.amber,
      title: 'الاستمرارية اليومية',
      body: 'حافظ على تتابعك اليومي، وتابع إحصائياتك وإنجازاتك، وفعّل التذكير اليومي حتى لا يفوتك ورد.',
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finish() {
    if (widget.onFinished != null) {
      widget.onFinished!();
    } else {
      Navigator.of(context).pop();
    }
  }

  void _next() {
    if (_page == _pages.length - 1) {
      _finish();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.kColors;
    final text = Theme.of(context).textTheme;
    final last = _page == _pages.length - 1;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: last ? null : _finish,
                  child: Text(last ? '' : 'تخطي'),
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _controller,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final p = _pages[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 140,
                            height: 140,
                            decoration: BoxDecoration(color: colors.tint(p.color), shape: BoxShape.circle),
                            child: Icon(p.icon, size: 64, color: context.kColors.ink(p.color)),
                          ),
                          const SizedBox(height: 32),
                          Text(p.title,
                              textAlign: TextAlign.center,
                              style: text.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Text(p.body,
                              textAlign: TextAlign.center,
                              style: text.bodyLarge?.copyWith(color: colors.textSecondary, height: 1.6)),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < _pages.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == _page ? 24 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page ? AppColors.primary : colors.border,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14)),
                        child: Text(last ? 'ابدأ' : 'التالي'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
