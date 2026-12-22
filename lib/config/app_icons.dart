import 'package:flutter/widgets.dart';

/// The small thin-line icons, next to the illustrated ones of `Art`: Lucide (ISC licence, see
/// `assets/fonts/KottabIcons-LICENSE.txt`) at weight 300, cut down to the
/// glyphs below. Arrows, chevrons, search and +/− stay Material icons: those
/// follow the text direction (see `ForwardChevron`).
///
/// To add one: subset Lucide's `LucideVariable-w300.ttf` again with the code
/// points of this file plus the new one.
class AppIcons {
  AppIcons._();

  static const String fontFamily = 'KottabIcons';

  static const IconData bookOpen = IconData(0xe05f, fontFamily: fontFamily);
  static const IconData bookmarkCheck = IconData(0xe51f, fontFamily: fontFamily);
  static const IconData calendar = IconData(0xe063, fontFamily: fontFamily);
  static const IconData chartColumn = IconData(0xe2a3, fontFamily: fontFamily);
  static const IconData check = IconData(0xe06c, fontFamily: fontFamily);
  static const IconData chevronDown = IconData(0xe06d, fontFamily: fontFamily);
  static const IconData circleAlert = IconData(0xe077, fontFamily: fontFamily);
  static const IconData circleCheck = IconData(0xe226, fontFamily: fontFamily);
  static const IconData externalLink = IconData(0xe0b9, fontFamily: fontFamily);
  static const IconData flame = IconData(0xe0d2, fontFamily: fontFamily);
  static const IconData frown = IconData(0xe0db, fontFamily: fontFamily);
  static const IconData history = IconData(0xe1f5, fontFamily: fontFamily);
  static const IconData hourglass = IconData(0xe296, fontFamily: fontFamily);
  static const IconData house = IconData(0xe0f5, fontFamily: fontFamily);
  static const IconData info = IconData(0xe0f9, fontFamily: fontFamily);
  static const IconData listChecks = IconData(0xe1d0, fontFamily: fontFamily);
  static const IconData meh = IconData(0xe114, fontFamily: fontFamily);
  static const IconData rotateCcw = IconData(0xe148, fontFamily: fontFamily);
  static const IconData slidersHorizontal = IconData(0xe29a, fontFamily: fontFamily);
  static const IconData smile = IconData(0xe164, fontFamily: fontFamily);
  static const IconData sparkles = IconData(0xe412, fontFamily: fontFamily);
  static const IconData triangleAlert = IconData(0xe193, fontFamily: fontFamily);
}
