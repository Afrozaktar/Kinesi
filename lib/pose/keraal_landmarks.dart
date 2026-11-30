/// ML Kit pose → KERAAL tensor layout: joint order, 60-frame window helpers.
///
/// Coordinates are raw image pixels (not normalized). [kKeraalFrameCount] must
/// match the trained model's temporal depth.
library;

import 'dart:math' as math;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// MediaPipe / BlazePose joint order expected by the KERAAL TFLite models.
const List<PoseLandmarkType> kKeraalJointOrder = [
  PoseLandmarkType.nose,
  PoseLandmarkType.leftShoulder,
  PoseLandmarkType.rightShoulder,
  PoseLandmarkType.leftElbow,
  PoseLandmarkType.rightElbow,
  PoseLandmarkType.leftWrist,
  PoseLandmarkType.rightWrist,
  PoseLandmarkType.leftHip,
  PoseLandmarkType.rightHip,
  PoseLandmarkType.leftKnee,
  PoseLandmarkType.rightKnee,
  PoseLandmarkType.leftAnkle,
  PoseLandmarkType.rightAnkle,
  PoseLandmarkType.leftHeel,
  PoseLandmarkType.rightHeel,
  PoseLandmarkType.leftFootIndex,
  PoseLandmarkType.rightFootIndex,
];

const int kKeraalJointCount = 17;
const int kKeraalFrameCount = 60;

/// Extracts one frame as 17×2 pixel coordinates for the KERAAL models.
///
/// Missing heels / feet fall back to the ankle. Completely missing joints
/// fall back to hip midpoint so the buffer stays filled.
List<List<double>> extractKeraalFrame(Pose pose) {
  final landmarks = pose.landmarks;
  final leftHip = landmarks[PoseLandmarkType.leftHip];
  final rightHip = landmarks[PoseLandmarkType.rightHip];
  final fallbackX = ((leftHip?.x ?? 0) + (rightHip?.x ?? 0)) / 2;
  final fallbackY = ((leftHip?.y ?? 0) + (rightHip?.y ?? 0)) / 2;

  PoseLandmark? pick(PoseLandmarkType type, PoseLandmarkType? alt) {
    final primary = landmarks[type];
    if (primary != null && primary.likelihood >= 0.2) return primary;
    if (alt == null) return primary;
    final secondary = landmarks[alt];
    if (secondary != null && secondary.likelihood >= 0.2) return secondary;
    return primary ?? secondary;
  }

  final frame = <List<double>>[];
  for (final type in kKeraalJointOrder) {
    PoseLandmarkType? alt;
    switch (type) {
      case PoseLandmarkType.leftHeel:
      case PoseLandmarkType.leftFootIndex:
        alt = PoseLandmarkType.leftAnkle;
      case PoseLandmarkType.rightHeel:
      case PoseLandmarkType.rightFootIndex:
        alt = PoseLandmarkType.rightAnkle;
      default:
        alt = null;
    }
    final lm = pick(type, alt);
    frame.add([
      lm?.x ?? fallbackX,
      lm?.y ?? fallbackY,
    ]);
  }
  return frame;
}

/// Rough motion energy between two consecutive frames (pixel L1 distance).
double keraalMotionEnergy(List<List<double>> a, List<List<double>> b) {
  var sum = 0.0;
  final n = math.min(a.length, b.length);
  for (var i = 0; i < n; i++) {
    sum += (a[i][0] - b[i][0]).abs() + (a[i][1] - b[i][1]).abs();
  }
  return sum / n;
}

/// Quick gate before filling the buffer — core torso/limb points must be visible.
bool poseHasEnoughKeraalJoints(Pose pose) {
  const required = [
    PoseLandmarkType.leftShoulder,
    PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftHip,
    PoseLandmarkType.rightHip,
    PoseLandmarkType.leftWrist,
    PoseLandmarkType.rightWrist,
  ];
  var ok = 0;
  for (final t in required) {
    final lm = pose.landmarks[t];
    if (lm != null && lm.likelihood >= 0.25) ok++;
  }
  return ok >= 5;
}
