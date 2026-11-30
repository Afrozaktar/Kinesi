/// Maps backend exercise ids to live [ExerciseCounter] implementations.
library;

import 'arm_raise_counter.dart';
import 'exercise_counter.dart';
import 'keraal_classifier.dart';
import 'keraal_tracker.dart';
import 'push_up_counter.dart';

/// Builds the right pose tracker for an exercise id.
ExerciseCounter createExerciseCounter(String exerciseId) {
  final keraal = KeraalExerciseX.fromId(exerciseId);
  if (keraal != null) {
    return KeraalTracker(expected: keraal);
  }
  if (exerciseId == 'arm_raises') {
    return ArmRaiseCounter();
  }
  return PushUpCounter();
}

/// Human-readable label for UI and session metadata.
String exerciseDisplayName(String exerciseId) {
  final keraal = KeraalExerciseX.fromId(exerciseId);
  if (keraal != null) return keraal.displayName;
  if (exerciseId == 'arm_raises') return 'Arm Raise & Lower';
  if (exerciseId == 'pushups') return 'Push-Ups';
  return exerciseId;
}

/// Whether this id uses [KeraalTracker] instead of heuristic counters.
bool isKeraalExercise(String exerciseId) =>
    KeraalExerciseX.fromId(exerciseId) != null;
