import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/app_theme.dart';
import 'package:kottab/data/quran_text.dart';
import 'package:kottab/models/mistake.dart';

extension MistakeStateStyle on MistakeState {
  Color get color => switch (this) {
        MistakeState.fresh => AppColors.amber,
        MistakeState.repeating => AppColors.danger,
        MistakeState.improving || MistakeState.corrected => AppColors.primary,
      };
}

/// The state that asks for attention first.
MistakeState worstOf(Iterable<Mistake> mistakes) {
  const order = [MistakeState.repeating, MistakeState.fresh, MistakeState.improving, MistakeState.corrected];
  final states = {for (final m in mistakes) m.state};
  return order.firstWhere(states.contains);
}

/// «يتكرر», «يتحسن»…
class MistakeTag extends StatelessWidget {
  final MistakeState state;
  const MistakeTag(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(color: context.kColors.tint(state.color), borderRadius: BorderRadius.circular(20)),
      child: Text(
        state.label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: context.kColors.ink(state.color)),
      ),
    );
  }
}

/// Number on a coloured disc.
class MistakeBadge extends StatelessWidget {
  final String text;
  final Color color;
  const MistakeBadge(this.text, {super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.fill(color), shape: BoxShape.circle),
      child: Text(
        text,
        textScaler: TextScaler.noScaling,
        style: const TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w700, color: Colors.white),
      ),
    );
  }
}

/// Words of the Quran, verbatim.
class QuranWords extends StatelessWidget {
  final String text;
  final double size;
  final int? maxLines;
  const QuranWords(this.text, {super.key, this.size = 24, this.maxLines});

  @override
  Widget build(BuildContext context) => Text(
        text,
        textAlign: TextAlign.center,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
            fontFamily: AppTheme.quranFontFamily, fontSize: size, height: 1.8, color: context.kColors.textPrimary),
      );
}

/// Reads the text the first time a page needs it.
class QuranTextBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, QuranText text) builder;
  const QuranTextBuilder({super.key, required this.builder});

  @override
  State<QuranTextBuilder> createState() => _QuranTextBuilderState();
}

class _QuranTextBuilderState extends State<QuranTextBuilder> {
  late final Future<QuranText> _text = QuranText.load();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<QuranText>(
      initialData: QuranText.instance,
      future: _text,
      builder: (context, snapshot) {
        final text = snapshot.data;
        if (text != null) return widget.builder(context, text);
        if (snapshot.hasError) return const Center(child: Text('تعذّر فتح نص الآيات'));
        return const Center(child: CircularProgressIndicator());
      },
    );
  }
}

/// White bar with the page's buttons.
class PageActions extends StatelessWidget {
  final Widget child;
  const PageActions({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.kColors.card,
        border: Border(top: BorderSide(color: context.kColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12), child: child),
      ),
    );
  }
}
