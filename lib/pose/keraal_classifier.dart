/// TFLite inference for KERAAL rehab exercises: exercise ID + form correctness.
///
/// Two models share the same input window: exercise (3-class) and correctness
/// (binary). Outputs are argmax logits interpreted by [KeraalTracker].
library;

import 'package:flutter/foundation.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import 'keraal_landmarks.dart';

/// KERAAL exercise labels from the trained export.
enum KeraalExercise {
  ctk, // Hiding face
  elk, // Flank stretch
  rtk, // Torso rotation
}

extension KeraalExerciseX on KeraalExercise {
  String get code {
    switch (this) {
      case KeraalExercise.ctk:
        return 'CTK';
      case KeraalExercise.elk:
        return 'ELK';
      case KeraalExercise.rtk:
        return 'RTK';
    }
  }

  String get id {
    switch (this) {
      case KeraalExercise.ctk:
        return 'ctk';
      case KeraalExercise.elk:
        return 'elk';
      case KeraalExercise.rtk:
        return 'rtk';
    }
  }

  String get displayName {
    switch (this) {
      case KeraalExercise.ctk:
        return 'Hiding Face';
      case KeraalExercise.elk:
        return 'Flank Stretch';
      case KeraalExercise.rtk:
        return 'Torso Rotation';
    }
  }

  static KeraalExercise? fromId(String id) {
    switch (id) {
      case 'ctk':
        return KeraalExercise.ctk;
      case 'elk':
        return KeraalExercise.elk;
      case 'rtk':
        return KeraalExercise.rtk;
      default:
        return null;
    }
  }
}

/// Single forward pass: predicted exercise, form label, and raw scores.
class KeraalInference {
  const KeraalInference({
    required this.exercise,
    required this.exerciseConfidence,
    required this.correct,
    required this.correctConfidence,
    required this.exerciseScores,
  });

  final KeraalExercise exercise;
  final double exerciseConfidence;
  final bool correct;
  final double correctConfidence;
  final List<double> exerciseScores;
}

/// Loads and runs the two KERAAL TFLite models shipped in assets.
class KeraalClassifier {
  Interpreter? _exercise;
  Interpreter? _correctness;
  bool _ready = false;
  bool _loading = false;

  bool get isReady => _ready;

  /// Loads both `.tflite` assets once; no-op if already loaded or in flight.
  Future<void> ensureLoaded() async {
    if (_ready || _loading) return;
    _loading = true;
    try {
      _exercise = await Interpreter.fromAsset(
        'assets/keraal/keraal_exercise.tflite',
      );
      _correctness = await Interpreter.fromAsset(
        'assets/keraal/keraal_correctness.tflite',
      );
      _ready = true;
      debugPrint('KERAAL models loaded');
    } catch (e, st) {
      debugPrint('Failed to load KERAAL models: $e');
      debugPrint('$st');
      _ready = false;
    } finally {
      _loading = false;
    }
  }

  /// [window] must be exactly 60 frames of 17 joints × (x, y) in pixels.
  KeraalInference? run(List<List<List<double>>> window) {
    if (!_ready || _exercise == null || _correctness == null) return null;
    if (window.length != kKeraalFrameCount) return null;

    // Shape [1, 60, 17, 2] — pixel x/y, no width/height normalization.
    final input = [
      [
        for (final frame in window)
          [
            for (final joint in frame) [joint[0], joint[1]],
          ],
      ],
    ];
    final exerciseOut = List.generate(1, (_) => List.filled(3, 0.0));
    final correctOut = List.generate(1, (_) => List.filled(2, 0.0));

    try {
      _exercise!.run(input, exerciseOut);
      _correctness!.run(input, correctOut);
    } catch (e) {
      debugPrint('KERAAL inference failed: $e');
      return null;
    }

    final exerciseScores = List<double>.from(exerciseOut.first);
    final correctScores = List<double>.from(correctOut.first);
    final exerciseIdx = _argmax(exerciseScores);
    final correctIdx = _argmax(correctScores);

    // Correctness model: index 0 = correct form, 1 = incorrect.
    return KeraalInference(
      exercise: KeraalExercise.values[exerciseIdx],
      exerciseConfidence: exerciseScores[exerciseIdx],
      correct: correctIdx == 0,
      correctConfidence: correctScores[correctIdx],
      exerciseScores: exerciseScores,
    );
  }

  int _argmax(List<double> values) {
    var best = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[best]) best = i;
    }
    return best;
  }

  void dispose() {
    _exercise?.close();
    _correctness?.close();
    _exercise = null;
    _correctness = null;
    _ready = false;
  }
}
