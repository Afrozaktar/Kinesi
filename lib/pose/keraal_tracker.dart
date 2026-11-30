/// Streaming rep counter for CTK / ELK / RTK using the KERAAL models.
///
/// Maintains a sliding window of [kKeraalFrameCount] frames, runs inference
/// every [_inferEvery] frames, and counts reps on the rising edge of
/// correct-form + expected-exercise + sufficient motion.
library;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'exercise_counter.dart';
import 'keraal_classifier.dart';
import 'keraal_landmarks.dart';

/// Live tracker that uses the trained KERAAL models for exercise identity
/// and form correctness. Valid reps are counted only when the selected
/// exercise is recognized **and** form is classified as correct.
class KeraalTracker implements ExerciseCounter {
  KeraalTracker({
    required this.expected,
    KeraalClassifier? classifier,
  }) : _classifier = classifier ?? KeraalClassifier();

  final KeraalExercise expected;
  final KeraalClassifier _classifier;

  /// Rolling list of 17×2 pixel frames; oldest dropped once length > 60.
  final List<List<List<double>>> _buffer = [];
  List<List<double>>? _prevFrame;

  int _reps = 0;
  int _windows = 0;
  int _correctWindows = 0;
  int _framesSinceInfer = 0;
  bool _wasCorrectMatch = false;
  DateTime _lastRepAt = DateTime.fromMillisecondsSinceEpoch(0);
  double _recentMotion = 0;
  String _message = 'Step back so your full body is visible';
  bool _formOk = false;
  KeraalInference? _last;

  static const int _inferEvery = 8;
  static const Duration _repCooldown = Duration(milliseconds: 1600);
  static const double _minExerciseConf = 0.40;
  static const double _minCorrectConf = 0.45;
  static const double _minMotion = 4.0;

  @override
  int get reps => _reps;

  @override
  double get accuracy {
    if (_windows == 0) return 0;
    return (_correctWindows / _windows) * 100.0;
  }

  KeraalInference? get lastInference => _last;

  Future<void> ensureReady() => _classifier.ensureLoaded();

  @override
  void reset() {
    _buffer.clear();
    _prevFrame = null;
    _reps = 0;
    _windows = 0;
    _correctWindows = 0;
    _framesSinceInfer = 0;
    _wasCorrectMatch = false;
    _lastRepAt = DateTime.fromMillisecondsSinceEpoch(0);
    _recentMotion = 0;
    _message = 'Get into the starting position for ${expected.displayName}';
    _formOk = false;
    _last = null;
  }

  @override
  ExerciseUpdate update(Pose? pose) {
    if (pose == null || !poseHasEnoughKeraalJoints(pose)) {
      _formOk = false;
      _message = 'Full body in frame — face the camera';
      return ExerciseUpdate(formOk: false, message: _message);
    }

    if (!_classifier.isReady) {
      _message = 'Loading rehab AI models…';
      return ExerciseUpdate(formOk: false, message: _message);
    }

    final frame = extractKeraalFrame(pose);
    if (_prevFrame != null) {
      _recentMotion = keraalMotionEnergy(_prevFrame!, frame);
    }
    _prevFrame = frame;

    _buffer.add(frame);
    if (_buffer.length > kKeraalFrameCount) {
      _buffer.removeAt(0);
    }

    if (_buffer.length < kKeraalFrameCount) {
      final left = kKeraalFrameCount - _buffer.length;
      _formOk = false;
      _message = 'Hold the movement… calibrating ($left)';
      return ExerciseUpdate(formOk: false, message: _message);
    }

    _framesSinceInfer++;
    var repCounted = false;

    if (_framesSinceInfer >= _inferEvery) {
      _framesSinceInfer = 0;
      final result = _classifier.run(List.from(_buffer));
      if (result != null) {
        _last = result;
        _windows++;

        final matchScore = result.exerciseScores[expected.index];
        final isMatch = result.exercise == expected &&
            result.exerciseConfidence >= _minExerciseConf;
        final softMatch = matchScore >= _minExerciseConf;
        final usingExpected = isMatch || softMatch;
        final correct = result.correct &&
            result.correctConfidence >= _minCorrectConf &&
            usingExpected;

        if (correct) {
          _correctWindows++;
          _formOk = true;
          _message = 'Good form — ${expected.displayName}';
        } else if (!usingExpected) {
          _formOk = false;
          _message =
              'Detected ${result.exercise.displayName}. Switch to ${expected.displayName}.';
        } else {
          _formOk = false;
          _message = 'Adjust your form for ${expected.displayName}';
        }

        // Count a valid rep on rising edge of correct+matching with motion.
        final now = DateTime.now();
        final cooled = now.difference(_lastRepAt) >= _repCooldown;
        final moving = _recentMotion >= _minMotion;
        if (correct && moving && !_wasCorrectMatch && cooled) {
          _reps++;
          _lastRepAt = now;
          repCounted = true;
          _message = 'Valid rep $_reps — keep going';
        }
        _wasCorrectMatch = correct;
      }
    } else if (_last != null) {
      // Keep last HUD message between inferences.
    } else {
      _message = 'Follow the ${expected.displayName} pattern';
    }

    return ExerciseUpdate(
      formOk: _formOk,
      message: _message,
      repCounted: repCounted,
    );
  }

  void dispose() {
    // Classifier may be shared later; only close if we own a dedicated one.
    // For now each tracker owns its classifier.
    _classifier.dispose();
  }
}
