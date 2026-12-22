
/// Static definition of an achievement (id, copy, icon).
class AchievementDefinition {
  final String id;
  final String title;
  final String description;
  /// The medal's picture (`Art`).
  final String art;

  const AchievementDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.art,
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
  String get art => definition.art;
}
