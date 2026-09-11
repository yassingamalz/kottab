import 'package:kottab/models/session_type.dart';

/// One recorded sitting: a contiguous range of ayat in one surah, covering
/// one or more whole verse sets, rated with a single quality.
///
/// Sessions are append-only and are the source of truth for the activity
/// timeline, streaks, "days active" and per-weekday statistics.
class MemorizationSession {
  final String id;
  final DateTime date;
  final int surahId;
  final int startVerse;
  final int endVerse;

  /// IDs of the verse sets covered by this session, in mushaf order.
  final List<String> setIds;
  final SessionType type;

  /// 0.0 – 1.0
  final double quality;
  final String notes;

  const MemorizationSession({
    required this.id,
    required this.date,
    required this.surahId,
    required this.startVerse,
    required this.endVerse,
    required this.setIds,
    required this.type,
    required this.quality,
    this.notes = '',
  });

  int get verseCount => endVerse - startVerse + 1;

  String get verseRange => '$startVerse-$endVerse';

  MemorizationSession copyWith({
    String? id,
    DateTime? date,
    int? surahId,
    int? startVerse,
    int? endVerse,
    List<String>? setIds,
    SessionType? type,
    double? quality,
    String? notes,
  }) {
    return MemorizationSession(
      id: id ?? this.id,
      date: date ?? this.date,
      surahId: surahId ?? this.surahId,
      startVerse: startVerse ?? this.startVerse,
      endVerse: endVerse ?? this.endVerse,
      setIds: setIds ?? this.setIds,
      type: type ?? this.type,
      quality: quality ?? this.quality,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date.toIso8601String(),
        'surahId': surahId,
        'startVerse': startVerse,
        'endVerse': endVerse,
        'setIds': setIds,
        'type': type.name,
        'quality': quality,
        'notes': notes,
      };

  factory MemorizationSession.fromJson(Map<String, dynamic> json) {
    return MemorizationSession(
      id: json['id'] as String,
      date: DateTime.parse(json['date'] as String),
      surahId: json['surahId'] as int,
      startVerse: json['startVerse'] as int,
      endVerse: json['endVerse'] as int,
      setIds: (json['setIds'] as List?)?.cast<String>() ?? const [],
      type: SessionType.fromName(json['type'] as String?),
      quality: (json['quality'] as num).toDouble(),
      notes: json['notes'] as String? ?? '',
    );
  }
}
