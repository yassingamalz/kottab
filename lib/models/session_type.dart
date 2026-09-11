/// The three daily lanes of the memorization method.
///
/// * [newMemorization] — حفظ جديد: first pass over a verse set.
/// * [recentReview]    — مراجعة قريبة: daily review of everything inside the
///   rolling window of recently memorized ayat.
/// * [oldReview]       — مراجعة بعيدة: spaced (SM-2) review of everything that
///   has left the window.
enum SessionType {
  newMemorization,
  recentReview,
  oldReview;

  /// Arabic label used across the UI.
  String get label {
    switch (this) {
      case SessionType.newMemorization:
        return 'حفظ جديد';
      case SessionType.recentReview:
        return 'مراجعة قريبة';
      case SessionType.oldReview:
        return 'مراجعة بعيدة';
    }
  }

  /// Verb used on action buttons.
  String get actionLabel {
    switch (this) {
      case SessionType.newMemorization:
        return 'بدء الحفظ';
      case SessionType.recentReview:
      case SessionType.oldReview:
        return 'بدء المراجعة';
    }
  }

  bool get isReview => this != SessionType.newMemorization;

  static SessionType fromName(String? name) {
    return SessionType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => SessionType.newMemorization,
    );
  }
}
