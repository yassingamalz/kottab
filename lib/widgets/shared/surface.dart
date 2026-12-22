import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

/// The app's card: white (or the dark card colour), a hairline and a very
/// soft shadow.
BoxDecoration cardDecoration(BuildContext context, {double radius = 20, Color? border, Color? color}) {
  final colors = context.kColors;
  return BoxDecoration(
    color: color ?? colors.card,
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: border ?? colors.border),
    boxShadow: context.isDark
        ? null
        : const [BoxShadow(color: Color(0x0A1F2A24), blurRadius: 12, offset: Offset(0, 3))],
  );
}

/// Title of a section of the home page.
class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}
