/// Bilateral arm raise/lower rep counter with strict full-range validation.
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'exercise_counter.dart';

/// Movement states for arm raise and lower exercise.
enum ArmRaisePhase {
  /// User not in view, missing keypoints, or not in starting position.
  notReady,

  /// Both arms down at sides in valid starting position.
  ready,

  /// Arms actively moving upward toward target position.
  raising,

  /// Required upper threshold achieved and confirmed on both arms.
  targetReached,

  /// Arms descending back down toward starting position.
  returning,
}

/// Configurable thresholds for tuning Arm Raise and Lower detection.
class ArmRaiseThresholds {
  const ArmRaiseThresholds({
    this.lowerAngle = 35.0,
    this.raisingEnterAngle = 45.0,
    this.targetAngle = 85.0,
    this.minElbowAngle = 130.0,
    this.minLikelihood = 0.35,
    this.targetConfirmFrames = 2,
    this.lowerConfirmFrames = 2,
    this.unreliableFramesToReset = 6,
    this.repDebounce = const Duration(milliseconds: 500),
  });

  /// Arm-to-torso angle below which the arm is considered in the lowered starting position (degrees).
  final double lowerAngle;

  /// Arm-to-torso angle above which movement enters the [ArmRaisePhase.raising] state (degrees).
  final double raisingEnterAngle;

  /// Arm-to-torso angle required on both sides to satisfy the target position (degrees).
  final double targetAngle;

  /// Minimum elbow extension angle (degrees) to ensure arms are kept extended.
  final double minElbowAngle;

  /// Minimum ML Kit landmark likelihood required on all 8 required keypoints.
  final double minLikelihood;

  /// Consecutive frames at target angle required before [ArmRaisePhase.targetReached] is confirmed.
  final int targetConfirmFrames;

  /// Consecutive frames at lower angle required to count completion.
  final int lowerConfirmFrames;

  /// Consecutive unreliable/missing frames before resetting the current rep state.
  final int unreliableFramesToReset;

  /// Minimum duration between rep completions to prevent duplicate counts.
  final Duration repDebounce;
}

/// Update payload for [ArmRaiseCounter].
class ArmRaiseUpdate extends ExerciseUpdate {
  const ArmRaiseUpdate({
    required this.phase,
    required super.formOk,
    required super.message,
    super.repCounted = false,
    super.repRejected = false,
    this.leftArmAngle,
    this.rightArmAngle,
  });

  final ArmRaisePhase phase;
  final double? leftArmAngle;
  final double? rightArmAngle;
}

/// Real-time rep counter for Arm Raise and Lower exercise with strict both-side validation.
///
/// Movement flow:
/// 1. Both arms resting at sides (<= [lowerAngle]) -> [ArmRaisePhase.ready]
/// 2. Both arms raised upward (> [raisingEnterAngle]) -> [ArmRaisePhase.raising]
/// 3. Both arms reach target (>= [targetAngle], wrists up, elbows straight) -> [ArmRaisePhase.targetReached]
/// 4. Both arms descend -> [ArmRaisePhase.returning]
/// 5. Both arms return to lower threshold (<= [lowerAngle]) -> Exactly 1 repetition counted.
///
/// Partial movements (lowering before target) are strictly rejected and not counted.
class ArmRaiseCounter implements ExerciseCounter {
  ArmRaiseCounter({ArmRaiseThresholds? thresholds})
      : thresholds = thresholds ?? const ArmRaiseThresholds();

  final ArmRaiseThresholds thresholds;

  /// Live debug string for inspecting angles and state in tests or diagnostics.
  final ValueNotifier<String> debug = ValueNotifier<String>('waiting...');

  @override
  int reps = 0;
  int rejectedReps = 0;

  int _activeFrames = 0;
  int _goodFrames = 0;

  ArmRaisePhase _phase = ArmRaisePhase.notReady;
  ArmRaisePhase get phase => _phase;

  // Smoothed angle tracking
  double? _leftArmAngle;
  double? _rightArmAngle;
  double? _leftElbowAngle;
  double? _rightElbowAngle;

  // Multi-frame counters
  int _readyFrames = 0;
  int _targetFrames = 0;
  int _lowerFrames = 0;
  int _unreliableFrames = 0;
  bool _targetReached = false;

  DateTime _lastRepTime = DateTime.fromMillisecondsSinceEpoch(0);
  String? _heldMessage;
  DateTime _heldUntil = DateTime.fromMillisecondsSinceEpoch(0);
  static const Duration _messageHoldDuration = Duration(milliseconds: 1400);

  @override
  double get accuracy {
    final attempts = reps + rejectedReps;
    if (attempts == 0 || _activeFrames == 0) return 0;
    final repScore = reps * 100.0 / attempts;
    final timeScore = _goodFrames * 100.0 / _activeFrames;
    return (repScore + timeScore) / 2;
  }

  @override
  void reset() {
    reps = 0;
    rejectedReps = 0;
    _activeFrames = 0;
    _goodFrames = 0;
    _abandonRep();
    _heldMessage = null;
    debug.value = 'waiting...';
  }

  void _abandonRep() {
    _phase = ArmRaisePhase.notReady;
    _leftArmAngle = null;
    _rightArmAngle = null;
    _leftElbowAngle = null;
    _rightElbowAngle = null;
    _readyFrames = 0;
    _targetFrames = 0;
    _lowerFrames = 0;
    _unreliableFrames = 0;
    _targetReached = false;
  }

  @override
  ExerciseUpdate update(Pose? pose) {
    final update = _compute(pose);
    if (update.phase != ArmRaisePhase.notReady) {
      _activeFrames++;
      if (update.formOk) _goodFrames++;
    }
    return update;
  }

  ArmRaiseUpdate _compute(Pose? pose) {
    if (pose == null) {
      _handleMissingLandmarks();
      return _withHold(
        ArmRaiseUpdate(
          phase: _phase,
          formOk: false,
          message: 'Stand in frame so your full upper body is visible',
        ),
      );
    }

    final bothSides = _BothSides.from(pose, thresholds.minLikelihood);
    if (bothSides == null) {
      _handleMissingLandmarks();
      final status = _describeKeypointAvailability(pose);
      debug.value = 'Landmarks missing or low confidence:\n$status';
      return _withHold(
        ArmRaiseUpdate(
          phase: _phase,
          formOk: false,
          message: 'Step back — make sure both arms and shoulders are in view',
        ),
      );
    }

    // Keypoints are reliably detected on both sides
    _unreliableFrames = 0;

    // Calculate raw angles
    final leftArmRaw = _angle(bothSides.leftHip, bothSides.leftShoulder, bothSides.leftWrist);
    final rightArmRaw = _angle(bothSides.rightHip, bothSides.rightShoulder, bothSides.rightWrist);
    final leftElbowRaw = _angle(bothSides.leftShoulder, bothSides.leftElbow, bothSides.leftWrist);
    final rightElbowRaw = _angle(bothSides.rightShoulder, bothSides.rightElbow, bothSides.rightWrist);

    // Apply EMA smoothing to prevent jitter
    _leftArmAngle = _ema(_leftArmAngle, leftArmRaw);
    _rightArmAngle = _ema(_rightArmAngle, rightArmRaw);
    _leftElbowAngle = _ema(_leftElbowAngle, leftElbowRaw);
    _rightElbowAngle = _ema(_rightElbowAngle, rightElbowRaw);

    final leftAngle = _leftArmAngle!;
    final rightAngle = _rightArmAngle!;
    final leftElbow = _leftElbowAngle!;
    final rightElbow = _rightElbowAngle!;

    final bothLowered = leftAngle <= thresholds.lowerAngle && rightAngle <= thresholds.lowerAngle;
    final elbowsStraight = leftElbow >= thresholds.minElbowAngle && rightElbow >= thresholds.minElbowAngle;

    // Target checks: both arms at or above target angle
    final bothAtTargetAngle = leftAngle >= thresholds.targetAngle && rightAngle >= thresholds.targetAngle;

    // Target check 2: wrists height relative to shoulders (y increases downwards)
    // Wrists should be at or near shoulder height
    final leftWristUp = bothSides.leftWrist.y <= bothSides.leftShoulder.y + (bothSides.torsoLength * 0.15);
    final rightWristUp = bothSides.rightWrist.y <= bothSides.rightShoulder.y + (bothSides.torsoLength * 0.15);
    final bothTargetReached = bothAtTargetAngle && leftWristUp && rightWristUp && elbowsStraight;

    debug.value = 'L: ${leftAngle.round()}° (elbow ${leftElbow.round()}°) | '
        'R: ${rightAngle.round()}° (elbow ${rightElbow.round()}°)\n'
        'phase: ${_phase.name} | target reached: $_targetReached | reps: $reps | rejected: $rejectedReps';

    switch (_phase) {
      case ArmRaisePhase.notReady:
        if (bothLowered) {
          _readyFrames++;
          if (_readyFrames >= thresholds.lowerConfirmFrames) {
            _phase = ArmRaisePhase.ready;
            _readyFrames = 0;
            return _withHold(
              ArmRaiseUpdate(
                phase: _phase,
                formOk: true,
                message: 'Ready — raise both arms',
                leftArmAngle: leftAngle,
                rightArmAngle: rightAngle,
              ),
            );
          }
        } else {
          _readyFrames = 0;
        }
        return _withHold(
          ArmRaiseUpdate(
            phase: _phase,
            formOk: true,
            message: 'Lower both arms to your sides to start',
            leftArmAngle: leftAngle,
            rightArmAngle: rightAngle,
          ),
        );

      case ArmRaisePhase.ready:
        // Enter raising when arms move above threshold
        if (leftAngle > thresholds.raisingEnterAngle && rightAngle > thresholds.raisingEnterAngle) {
          _phase = ArmRaisePhase.raising;
          _targetReached = false;
          _targetFrames = 0;
          _lowerFrames = 0;
          return _withHold(
            ArmRaiseUpdate(
              phase: _phase,
              formOk: elbowsStraight,
              message: elbowsStraight ? 'Raise your arms higher' : 'Keep your arms straight',
              leftArmAngle: leftAngle,
              rightArmAngle: rightAngle,
            ),
          );
        }
        return _withHold(
          ArmRaiseUpdate(
            phase: _phase,
            formOk: true,
            message: 'Ready — raise both arms',
            leftArmAngle: leftAngle,
            rightArmAngle: rightAngle,
          ),
        );

      case ArmRaisePhase.raising:
        if (!elbowsStraight) {
          // Warning for bent elbows
          return _withHold(
            ArmRaiseUpdate(
              phase: _phase,
              formOk: false,
              message: 'Keep your arms straight',
              leftArmAngle: leftAngle,
              rightArmAngle: rightAngle,
            ),
          );
        }

        if (bothTargetReached) {
          _targetFrames++;
          if (_targetFrames >= thresholds.targetConfirmFrames) {
            _targetReached = true;
            _phase = ArmRaisePhase.targetReached;
            _targetFrames = 0;
            return _withHold(
              ArmRaiseUpdate(
                phase: _phase,
                formOk: true,
                message: 'Target reached — lower your arms',
                leftArmAngle: leftAngle,
                rightArmAngle: rightAngle,
              ),
            );
          }
        } else {
          _targetFrames = 0;
        }

        // If user lowers arms back down without reaching target -> Partial movement!
        if (bothLowered && !_targetReached) {
          return _rejectRep(
            message: 'Raise your arms higher — target not reached',
            leftAngle: leftAngle,
            rightAngle: rightAngle,
          );
        }

        // Check if one side is lagging significantly
        final diff = (leftAngle - rightAngle).abs();
        final message = diff > 25
            ? (leftAngle < rightAngle ? 'Raise your left arm higher' : 'Raise your right arm higher')
            : 'Raise your arms higher';

        return _withHold(
          ArmRaiseUpdate(
            phase: _phase,
            formOk: true,
            message: message,
            leftArmAngle: leftAngle,
            rightArmAngle: rightAngle,
          ),
        );

      case ArmRaisePhase.targetReached:
        // When arms start moving down after reaching target, enter returning
        if (leftAngle < thresholds.targetAngle - 8 && rightAngle < thresholds.targetAngle - 8) {
          _phase = ArmRaisePhase.returning;
          _lowerFrames = 0;
          return _withHold(
            ArmRaiseUpdate(
              phase: _phase,
              formOk: true,
              message: 'Lower arms to starting position',
              leftArmAngle: leftAngle,
              rightArmAngle: rightAngle,
            ),
          );
        }
        return _withHold(
          ArmRaiseUpdate(
            phase: _phase,
            formOk: true,
            message: 'Target reached — lower your arms',
            leftArmAngle: leftAngle,
            rightArmAngle: rightAngle,
          ),
        );

      case ArmRaisePhase.returning:
        // Must return all the way down to lower threshold
        if (bothLowered) {
          _lowerFrames++;
          if (_lowerFrames >= thresholds.lowerConfirmFrames) {
            return _completeRep(leftAngle: leftAngle, rightAngle: rightAngle);
          }
        } else {
          _lowerFrames = 0;
        }

        // If user goes back up before completing return
        if (bothAtTargetAngle) {
          _phase = ArmRaisePhase.targetReached;
          return _withHold(
            ArmRaiseUpdate(
              phase: _phase,
              formOk: true,
              message: 'Target reached — lower your arms',
              leftArmAngle: leftAngle,
              rightArmAngle: rightAngle,
            ),
          );
        }

        return _withHold(
          ArmRaiseUpdate(
            phase: _phase,
            formOk: true,
            message: 'Lower arms to starting position',
            leftArmAngle: leftAngle,
            rightArmAngle: rightAngle,
          ),
        );
    }
  }

  void _handleMissingLandmarks() {
    _unreliableFrames++;
    if (_phase == ArmRaisePhase.notReady) return;
    if (_unreliableFrames >= thresholds.unreliableFramesToReset) {
      _abandonRep();
      _holdMessage('Tracking lost — make sure both arms are visible');
    }
  }

  ArmRaiseUpdate _completeRep({required double leftAngle, required double rightAngle}) {
    final now = DateTime.now();
    final debouncePassed = now.difference(_lastRepTime) >= thresholds.repDebounce;

    _phase = ArmRaisePhase.ready;
    _targetReached = false;
    _readyFrames = 0;
    _lowerFrames = 0;
    _targetFrames = 0;

    if (debouncePassed) {
      reps++;
      _lastRepTime = now;
      _heldMessage = null;
      return ArmRaiseUpdate(
        phase: _phase,
        formOk: true,
        message: 'Good rep!',
        repCounted: true,
        leftArmAngle: leftAngle,
        rightArmAngle: rightAngle,
      );
    }

    return ArmRaiseUpdate(
      phase: _phase,
      formOk: true,
      message: 'Ready — raise both arms',
      leftArmAngle: leftAngle,
      rightArmAngle: rightAngle,
    );
  }

  ArmRaiseUpdate _rejectRep({
    required String message,
    required double leftAngle,
    required double rightAngle,
  }) {
    rejectedReps++;
    _phase = ArmRaisePhase.ready;
    _targetReached = false;
    _readyFrames = 0;
    _lowerFrames = 0;
    _targetFrames = 0;

    _holdMessage(message);

    return ArmRaiseUpdate(
      phase: _phase,
      formOk: false,
      message: message,
      repRejected: true,
      leftArmAngle: leftAngle,
      rightArmAngle: rightAngle,
    );
  }

  void _holdMessage(String msg) {
    _heldMessage = msg;
    _heldUntil = DateTime.now().add(_messageHoldDuration);
  }

  ArmRaiseUpdate _withHold(ArmRaiseUpdate u) {
    final held = _heldMessage;
    if (held != null && DateTime.now().isBefore(_heldUntil)) {
      return ArmRaiseUpdate(
        phase: u.phase,
        formOk: false,
        message: held,
        leftArmAngle: u.leftArmAngle,
        rightArmAngle: u.rightArmAngle,
      );
    }
    return u;
  }

  static double _ema(double? previous, double value, [double alpha = 0.45]) {
    if (previous == null) return value;
    return previous + alpha * (value - previous);
  }

  static double _angle(PoseLandmark a, PoseLandmark b, PoseLandmark c) {
    final abx = a.x - b.x;
    final aby = a.y - b.y;
    final cbx = c.x - b.x;
    final cby = c.y - b.y;
    final dot = abx * cbx + aby * cby;
    final mag = math.sqrt(abx * abx + aby * aby) * math.sqrt(cbx * cbx + cby * cby);
    if (mag == 0) return 0;
    return math.acos((dot / mag).clamp(-1.0, 1.0)) * 180 / math.pi;
  }

  String _describeKeypointAvailability(Pose pose) {
    String check(PoseLandmarkType t) {
      final l = pose.landmarks[t];
      if (l == null) return 'missing';
      return l.likelihood.toStringAsFixed(2);
    }

    return 'L: sh=${check(PoseLandmarkType.leftShoulder)} '
        'el=${check(PoseLandmarkType.leftElbow)} '
        'wr=${check(PoseLandmarkType.leftWrist)} '
        'hp=${check(PoseLandmarkType.leftHip)}\n'
        'R: sh=${check(PoseLandmarkType.rightShoulder)} '
        'el=${check(PoseLandmarkType.rightElbow)} '
        'wr=${check(PoseLandmarkType.rightWrist)} '
        'hp=${check(PoseLandmarkType.rightHip)}';
  }
}

/// Validates that both left and right arm & torso keypoints are present and reliable.
class _BothSides {
  const _BothSides({
    required this.leftShoulder,
    required this.leftElbow,
    required this.leftWrist,
    required this.leftHip,
    required this.rightShoulder,
    required this.rightElbow,
    required this.rightWrist,
    required this.rightHip,
  });

  final PoseLandmark leftShoulder;
  final PoseLandmark leftElbow;
  final PoseLandmark leftWrist;
  final PoseLandmark leftHip;

  final PoseLandmark rightShoulder;
  final PoseLandmark rightElbow;
  final PoseLandmark rightWrist;
  final PoseLandmark rightHip;

  double get torsoLength {
    final leftTorso = _dist(leftShoulder, leftHip);
    final rightTorso = _dist(rightShoulder, rightHip);
    return (leftTorso + rightTorso) / 2;
  }

  static double _dist(PoseLandmark a, PoseLandmark b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  static _BothSides? from(Pose pose, double minLikelihood) {
    final l = pose.landmarks;

    final ls = l[PoseLandmarkType.leftShoulder];
    final le = l[PoseLandmarkType.leftElbow];
    final lw = l[PoseLandmarkType.leftWrist];
    final lh = l[PoseLandmarkType.leftHip];

    final rs = l[PoseLandmarkType.rightShoulder];
    final re = l[PoseLandmarkType.rightElbow];
    final rw = l[PoseLandmarkType.rightWrist];
    final rh = l[PoseLandmarkType.rightHip];

    if (ls == null || le == null || lw == null || lh == null ||
        rs == null || re == null || rw == null || rh == null) {
      return null;
    }

    // Require high confidence on ALL 8 keypoints across both sides
    final required = [ls, le, lw, lh, rs, re, rw, rh];
    for (final p in required) {
      if (p.likelihood < minLikelihood) return null;
    }

    return _BothSides(
      leftShoulder: ls,
      leftElbow: le,
      leftWrist: lw,
      leftHip: lh,
      rightShoulder: rs,
      rightElbow: re,
      rightWrist: rw,
      rightHip: rh,
    );
  }
}
