import 'package:flutter/material.dart';

/// Static definition of an achievement (id, copy, icon).
class AchievementDefinition {
  final String id;
  final String title;
  final String description;
  final IconData icon;

  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
  });
}

/// An achievement together with its unlock state for this user.
class Achievement {
  final AchievementDefinition definition;
  final DateTime? unlockedAt;

  /// 0.0 – 1.0 progress toward unlocking (1.0 once unlocked).
  final double progress;

  const Achievement({
    required this.definition,
    this.unlockedAt,
    this.progress = 0.0,
  });

  bool get isUnlocked => unlockedAt != null;

  String get id => definition.id;
  String get title => definition.title;
  String get description => definition.description;
  IconData get icon => definition.icon;
}
