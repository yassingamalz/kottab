import 'package:flutter/material.dart';

/// The illustrated icons, medals and pictures in `assets/art/`. They carry
/// their own colours and read the same on light and dark. The thin-line
/// `AppIcons` stay for small marks that follow the text colour.
class Art {
  Art._();

  static const String backup = 'assets/art/icons/backup.webp';
  static const String bell = 'assets/art/icons/bell.webp';
  static const String bookmark = 'assets/art/icons/bookmark.webp';
  static const String books = 'assets/art/icons/books.webp';
  static const String calendar = 'assets/art/icons/calendar.webp';
  static const String check = 'assets/art/icons/check.webp';
  static const String export = 'assets/art/icons/export.webp';
  static const String flag = 'assets/art/icons/flag.webp';
  static const String flame = 'assets/art/icons/flame.webp';
  static const String gauge = 'assets/art/icons/gauge.webp';
  static const String gear = 'assets/art/icons/gear.webp';
  static const String help = 'assets/art/icons/help.webp';
  static const String hourglass = 'assets/art/icons/hourglass.webp';
  static const String laneNew = 'assets/art/icons/lane_new.webp';
  static const String laneOld = 'assets/art/icons/lane_old.webp';
  static const String laneRecent = 'assets/art/icons/lane_recent.webp';
  static const String lantern = 'assets/art/icons/lantern.webp';
  static const String mail = 'assets/art/icons/mail.webp';
  static const String moon = 'assets/art/icons/moon.webp';
  static const String palette = 'assets/art/icons/palette.webp';
  static const String person = 'assets/art/icons/person.webp';
  static const String quran = 'assets/art/icons/quran.webp';
  static const String quranCheck = 'assets/art/icons/quran_check.webp';
  static const String scroll = 'assets/art/icons/scroll.webp';
  static const String shield = 'assets/art/icons/shield.webp';
  static const String sprout = 'assets/art/icons/sprout.webp';
  static const String sun = 'assets/art/icons/sun.webp';
  static const String sunMoon = 'assets/art/icons/sun_moon.webp';
  static const String target = 'assets/art/icons/target.webp';
  static const String trash = 'assets/art/icons/trash.webp';
  static const String trophy = 'assets/art/icons/trophy.webp';
  static const String vibrate = 'assets/art/icons/vibrate.webp';
  static const String warning = 'assets/art/icons/warning.webp';

  static const String medalBookmark = 'assets/art/medals/bookmark.webp';
  static const String medalBooks = 'assets/art/medals/books.webp';
  static const String medalFlag = 'assets/art/medals/flag.webp';
  static const String medalFlame = 'assets/art/medals/flame.webp';
  static const String medalLaurel = 'assets/art/medals/laurel.webp';
  static const String medalLibrary = 'assets/art/medals/library.webp';
  static const String medalQuran = 'assets/art/medals/quran.webp';
  static const String medalQuranCheck = 'assets/art/medals/quran_check.webp';
  static const String medalReview = 'assets/art/medals/review.webp';
  static const String medalReviews = 'assets/art/medals/reviews.webp';
  static const String medalSparkle = 'assets/art/medals/sparkle.webp';
  static const String medalStar = 'assets/art/medals/star.webp';
  static const String medalTrophy = 'assets/art/medals/trophy.webp';

  static const String openBook = 'assets/art/open_book.webp';
  static const String header = 'assets/art/header.webp';
}

/// One of the square pictures of [Art]. Decorative: the label next to it
/// says what it means.
class ArtIcon extends StatelessWidget {
  final String art;
  final double size;

  const ArtIcon(this.art, {super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => Image.asset(
        art,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
        excludeFromSemantics: true,
      );
}
