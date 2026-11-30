import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:formfit_ai/pose/arm_raise_counter.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Builds a Pose with mathematically exact landmark angles and elbow bending.
Pose makePoseWithAngles({
  required double leftAngleDeg,
  required double rightAngleDeg,
  double leftElbowDeg = 180.0,
  double rightElbowDeg = 180.0,
  double likelihood = 0.9,
  bool includeLeft = true,
  bool includeRight = true,
}) {
  final landmarks = <PoseLandmarkType, PoseLandmark>{};

  if (includeLeft) {
    landmarks[PoseLandmarkType.leftShoulder] = PoseLandmark(
      type: PoseLandmarkType.leftShoulder,
      x: 100.0,
      y: 100.0,
      z: 0.0,
      likelihood: likelihood,
    );
    landmarks[PoseLandmarkType.leftHip] = PoseLandmark(
      type: PoseLandmarkType.leftHip,
      x: 100.0,
      y: 200.0,
      z: 0.0,
      likelihood: likelihood,
    );

    final rad = leftAngleDeg * math.pi / 180.0;
    const armLen = 80.0;
    final wx = 100.0 - armLen * math.sin(rad);
    final wy = 100.0 + armLen * math.cos(rad);

    final dx = wx - 100.0;
    final dy = wy - 100.0;
    final len = math.sqrt(dx * dx + dy * dy);
    final perpX = len > 0 ? -dy / len : 0.0;
    final perpY = len > 0 ? dx / len : 0.0;

    final bend = leftElbowDeg < 120.0 ? 35.0 : 0.0;
    final ex = (100.0 + wx) / 2 + perpX * bend;
    final ey = (100.0 + wy) / 2 + perpY * bend;

    landmarks[PoseLandmarkType.leftElbow] = PoseLandmark(
      type: PoseLandmarkType.leftElbow,
      x: ex,
      y: ey,
      z: 0.0,
      likelihood: likelihood,
    );
    landmarks[PoseLandmarkType.leftWrist] = PoseLandmark(
      type: PoseLandmarkType.leftWrist,
      x: wx,
      y: wy,
      z: 0.0,
      likelihood: likelihood,
    );
  }

  if (includeRight) {
    landmarks[PoseLandmarkType.rightShoulder] = PoseLandmark(
      type: PoseLandmarkType.rightShoulder,
      x: 200.0,
      y: 100.0,
      z: 0.0,
      likelihood: likelihood,
    );
    landmarks[PoseLandmarkType.rightHip] = PoseLandmark(
      type: PoseLandmarkType.rightHip,
      x: 200.0,
      y: 200.0,
      z: 0.0,
      likelihood: likelihood,
    );

    final rad = rightAngleDeg * math.pi / 180.0;
    const armLen = 80.0;
    final wx = 200.0 + armLen * math.sin(rad);
    final wy = 100.0 + armLen * math.cos(rad);

    final dx = wx - 200.0;
    final dy = wy - 100.0;
    final len = math.sqrt(dx * dx + dy * dy);
    final perpX = len > 0 ? dy / len : 0.0;
    final perpY = len > 0 ? -dx / len : 0.0;

    final bend = rightElbowDeg < 120.0 ? 35.0 : 0.0;
    final ex = (200.0 + wx) / 2 + perpX * bend;
    final ey = (100.0 + wy) / 2 + perpY * bend;

    landmarks[PoseLandmarkType.rightElbow] = PoseLandmark(
      type: PoseLandmarkType.rightElbow,
      x: ex,
      y: ey,
      z: 0.0,
      likelihood: likelihood,
    );
    landmarks[PoseLandmarkType.rightWrist] = PoseLandmark(
      type: PoseLandmarkType.rightWrist,
      x: wx,
      y: wy,
      z: 0.0,
      likelihood: likelihood,
    );
  }

  return Pose(landmarks: landmarks);
}

void main() {
  group('ArmRaiseCounter Tests', () {
    test('Counts exactly 1 rep for a full valid movement sequence', () {
      final counter = ArmRaiseCounter(
        thresholds: const ArmRaiseThresholds(
          lowerAngle: 35.0,
          raisingEnterAngle: 45.0,
          targetAngle: 85.0,
          targetConfirmFrames: 2,
          lowerConfirmFrames: 2,
          repDebounce: Duration.zero,
        ),
      );

      // 1. Initial frames: arms down at 20 degrees -> enters ready
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      final readyUpdate = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20)) as ArmRaiseUpdate;
      expect(readyUpdate.phase, ArmRaisePhase.ready);
      expect(counter.reps, 0);

      // 2. Raising: arms moving up smoothly across frames
      counter.update(makePoseWithAngles(leftAngleDeg: 55, rightAngleDeg: 55));
      final raisingUpdate = counter.update(makePoseWithAngles(leftAngleDeg: 65, rightAngleDeg: 65)) as ArmRaiseUpdate;
      expect(raisingUpdate.phase, ArmRaisePhase.raising);
      expect(counter.reps, 0);

      // 3. Target reached: arms reach 95 deg for target confirmation frames
      counter.update(makePoseWithAngles(leftAngleDeg: 95, rightAngleDeg: 95));
      counter.update(makePoseWithAngles(leftAngleDeg: 95, rightAngleDeg: 95));
      counter.update(makePoseWithAngles(leftAngleDeg: 95, rightAngleDeg: 95));
      final targetUpdate = counter.update(makePoseWithAngles(leftAngleDeg: 95, rightAngleDeg: 95)) as ArmRaiseUpdate;
      expect(targetUpdate.phase, ArmRaisePhase.targetReached);
      expect(counter.reps, 0);

      // 4. Returning: arms descending back (60 deg)
      counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60));
      final returnUpdate = counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60)) as ArmRaiseUpdate;
      expect(returnUpdate.phase, ArmRaisePhase.returning);
      expect(counter.reps, 0);

      // 5. Completed: arms return to 20 deg for lower confirm frames
      final u1 = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      final u2 = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      final u3 = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      final u4 = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));

      final anyCounted = u1.repCounted || u2.repCounted || u3.repCounted || u4.repCounted;
      expect(anyCounted, isTrue);
      expect(counter.reps, 1);
      expect(counter.accuracy, greaterThan(0));
    });

    test('Partial movement (lowering before target) does NOT count a repetition', () {
      final counter = ArmRaiseCounter(
        thresholds: const ArmRaiseThresholds(
          lowerAngle: 35.0,
          raisingEnterAngle: 45.0,
          targetAngle: 85.0,
          targetConfirmFrames: 2,
          lowerConfirmFrames: 2,
        ),
      );

      // Enter ready
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      expect(counter.phase, ArmRaisePhase.ready);

      // Raise arms partially to 60 deg (well below 85 deg target)
      counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60));
      counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60));
      expect(counter.phase, ArmRaisePhase.raising);

      // Drop arms back down without ever reaching target
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      final rejectedUpdate = counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));

      // Must NOT count repetition
      expect(counter.reps, 0);
      expect(rejectedUpdate.repCounted, isFalse);
      expect(counter.rejectedReps, 1);
      expect(rejectedUpdate.message, contains('target not reached'));
    });

    test('One-side only detection is strictly rejected and never counts', () {
      final counter = ArmRaiseCounter();

      // Only left side landmarks present; right side missing
      final poseOneSide = makePoseWithAngles(
        leftAngleDeg: 20,
        rightAngleDeg: 20,
        includeRight: false,
      );

      final update = counter.update(poseOneSide);
      expect(update.formOk, isFalse);
      expect(update.message, contains('Step back'));
      expect(counter.reps, 0);

      // Even if left arm moves up to 95 degrees, missing right side must prevent counting
      final poseRaiseOneSide = makePoseWithAngles(
        leftAngleDeg: 95,
        rightAngleDeg: 95,
        includeRight: false,
      );
      counter.update(poseRaiseOneSide);
      expect(counter.reps, 0);
    });

    test('Bent elbows prevent target from being reached', () {
      final counter = ArmRaiseCounter(
        thresholds: const ArmRaiseThresholds(
          lowerAngle: 35.0,
          raisingEnterAngle: 45.0,
          targetAngle: 85.0,
          minElbowAngle: 130.0,
        ),
      );

      // Enter ready
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));

      // Raise arms high, but with bent elbows (< 120 deg)
      counter.update(makePoseWithAngles(
        leftAngleDeg: 95,
        rightAngleDeg: 95,
        leftElbowDeg: 80,
        rightElbowDeg: 80,
      ));
      final update = counter.update(makePoseWithAngles(
        leftAngleDeg: 95,
        rightAngleDeg: 95,
        leftElbowDeg: 80,
        rightElbowDeg: 80,
      ));

      // Should warn and not enter targetReached
      expect(update.formOk, isFalse);
      expect(update.message, contains('straight'));
      expect(counter.phase, isNot(ArmRaisePhase.targetReached));
      expect(counter.reps, 0);
    });

    test('Single-frame spike at target does not trigger target reached', () {
      final counter = ArmRaiseCounter(
        thresholds: const ArmRaiseThresholds(
          lowerAngle: 35.0,
          raisingEnterAngle: 45.0,
          targetAngle: 85.0,
          targetConfirmFrames: 2,
        ),
      );

      // Enter ready
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));
      counter.update(makePoseWithAngles(leftAngleDeg: 20, rightAngleDeg: 20));

      // Enter raising
      counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60));
      counter.update(makePoseWithAngles(leftAngleDeg: 65, rightAngleDeg: 65));

      // 1 single spike frame at target
      final singleFrame = counter.update(makePoseWithAngles(leftAngleDeg: 95, rightAngleDeg: 95)) as ArmRaiseUpdate;
      expect(singleFrame.phase, ArmRaisePhase.raising); // not targetReached yet!

      // Immediately drops back down
      counter.update(makePoseWithAngles(leftAngleDeg: 60, rightAngleDeg: 60));
      expect(counter.phase, ArmRaisePhase.raising);
    });
  });
}
