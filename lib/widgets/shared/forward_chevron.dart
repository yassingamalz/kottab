import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';

/// The «opens this» chevron at the end of a tappable row. Material mirrors
/// `Icons.chevron_right` with the text direction, so in the app's RTL
/// layout it points left — towards where the row leads — like the chevron
/// of «مشاهدة الكل». (`chevron_left` would mirror into a back arrow.)
class ForwardChevron extends StatelessWidget {
  final Color? color;
  final double? size;

  const ForwardChevron({super.key, this.color, this.size});

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.chevron_right, color: context.kColors.ink(color ?? context.kColors.textTertiary), size: size);
  }
}
