/// A completed solo or match workout stored under the user's session history.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

/// One finished exercise run with reps, form score, duration, and optional match metadata.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.reps,
    required this.duration,
    required this.formAccuracy,
    required this.completedAt,
    this.points = 0,
    this.matchId,
    this.opponentName,
    this.matchOutcome,
  });

  final String id;
  final String exerciseId;
  final String exerciseName;
  final int reps;
  final Duration duration;
  final double formAccuracy;
  final DateTime completedAt;
  final int points;
  final String? matchId;
  final String? opponentName;
  /// `win`, `loss`, `tie`, or null for solo sessions.
  final String? matchOutcome;

  String get durationLabel {
    final m = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (duration.inHours > 0) {
      final h = duration.inHours.toString().padLeft(2, '0');
      return '$h:$m:$s';
    }
    return '$m:$s';
  }

  Map<String, dynamic> toMap() {
    return {
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'reps': reps,
      'durationMs': duration.inMilliseconds,
      'formAccuracy': formAccuracy,
      'completedAt': Timestamp.fromDate(completedAt),
      'points': points,
      if (matchId != null) 'matchId': matchId,
      if (opponentName != null) 'opponentName': opponentName,
      if (matchOutcome != null) 'matchOutcome': matchOutcome,
    };
  }

  factory WorkoutSession.fromMap(Map<String, dynamic> map) {
    return WorkoutSession(
      id: map['id'] as String? ?? '',
      exerciseId: map['exerciseId'] as String? ?? '',
      exerciseName: map['exerciseName'] as String? ?? '',
      reps: (map['reps'] as num?)?.toInt() ?? 0,
      duration: Duration(milliseconds: (map['durationMs'] as num?)?.toInt() ?? 0),
      formAccuracy: (map['formAccuracy'] as num?)?.toDouble() ?? 0,
      completedAt: _dateTime(map['completedAt']),
      points: (map['points'] as num?)?.toInt() ?? 0,
      matchId: map['matchId'] as String?,
      opponentName: map['opponentName'] as String?,
      matchOutcome: map['matchOutcome'] as String?,
    );
  }

  factory WorkoutSession.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Workout session ${doc.id} has no data.');
    }
    return WorkoutSession.fromMap({
      ...data,
      'id': doc.id,
    });
  }

  static DateTime _dateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.now();
  }
}
