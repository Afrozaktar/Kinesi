/// Exercise a doctor assigned to a patient, with optional coaching notes.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

class ExerciseAssignment {
  const ExerciseAssignment({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.assignedByUid,
    required this.assignedByName,
    required this.createdAt,
    this.instructions = '',
    this.targetReps,
    this.status = 'active',
    this.injuryTag,
  });

  final String id;
  final String exerciseId;
  final String exerciseName;
  final String assignedByUid;
  final String assignedByName;
  final Timestamp createdAt;
  final String instructions;
  final int? targetReps;
  final String status;
  final String? injuryTag;

  bool get isActive => status == 'active';

  Map<String, dynamic> toMap() => {
        'exerciseId': exerciseId,
        'exerciseName': exerciseName,
        'assignedByUid': assignedByUid,
        'assignedByName': assignedByName,
        'createdAt': createdAt,
        'instructions': instructions,
        'targetReps': targetReps,
        'status': status,
        'injuryTag': injuryTag,
      };

  factory ExerciseAssignment.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final map = doc.data() ?? const <String, dynamic>{};
    return ExerciseAssignment(
      id: doc.id,
      exerciseId: map['exerciseId'] as String? ?? '',
      exerciseName: map['exerciseName'] as String? ?? 'Exercise',
      assignedByUid: map['assignedByUid'] as String? ?? '',
      assignedByName: map['assignedByName'] as String? ?? 'Doctor',
      createdAt: map['createdAt'] is Timestamp
          ? map['createdAt'] as Timestamp
          : Timestamp.now(),
      instructions: map['instructions'] as String? ?? '',
      targetReps: (map['targetReps'] as num?)?.toInt(),
      status: map['status'] as String? ?? 'active',
      injuryTag: map['injuryTag'] as String?,
    );
  }
}
