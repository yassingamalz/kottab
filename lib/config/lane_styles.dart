import 'package:flutter/material.dart';
import 'package:kottab/config/art.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/models/session_type.dart';

/// Colour and icon of each lane, shared by rings, cards and chips.
extension SessionTypeStyle on SessionType {
  Color get color {
    switch (this) {
      case SessionType.newMemorization:
        return LaneColors.newMemorization;
      case SessionType.recentReview:
        return LaneColors.recentReview;
      case SessionType.oldReview:
        return LaneColors.oldReview;
    }
  }

  /// The lane's illustrated icon.
  String get art {
    switch (this) {
      case SessionType.newMemorization:
        return Art.laneNew;
      case SessionType.recentReview:
        return Art.laneRecent;
      case SessionType.oldReview:
        return Art.laneOld;
    }
  }
}
