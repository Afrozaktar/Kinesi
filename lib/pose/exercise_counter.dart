/// Shared interface and HUD payload for all pose-based exercise counters.
library;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Generic result of evaluating one camera frame in an exercise counter.
class ExerciseUpdate {
  const ExerciseUpdate({
    required this.formOk,
    required this.message,
    this.repCounted = false,
    this.repRejected = false,
  });

  /// `false` when form needs correction, keypoints are missing, or thresholds are violated.
  final bool formOk;

  /// Short coaching feedback for the user on the HUD.
  final String message;

  /// `true` strictly on the single frame where a complete, valid repetition finished.
  final bool repCounted;

  /// `true` on the frame where an attempted rep was rejected (e.g. didn't reach target).
  final bool repRejected;
}

/// Common contract for all exercise rep counters.
abstract class ExerciseCounter {
  /// Total successfully counted repetitions.
  int get reps;

  /// Form accuracy score from 0 to 100.
  double get accuracy;

  /// Resets state and rep counters to beginning.
  void reset();

  /// Processes one pose detection frame and returns feedback and rep status.
  ExerciseUpdate update(Pose? pose);
}
