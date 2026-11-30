/// Static coaching content and lookup helpers for the exercise detail screen.
///
/// Bundled in [kExerciseDetails] for therapy (CTK/ELK/RTK) and strength drills
/// used across FormFit / Gamified Fit workouts and live matches.
library;

import 'package:flutter/material.dart';

/// Rich copy for one exercise: instructions, muscles, labels, and optional demo.
class ExerciseDetail {
  const ExerciseDetail({
    required this.exerciseId,
    required this.title,
    required this.category,
    required this.level,
    required this.instructions,
    required this.muscles,
    required this.setsLabel,
    required this.repsLabel,
    required this.durationLabel,
    required this.setupTip,
    this.demoAssetPath,
  });

  final String exerciseId;
  final String title;
  final String category;
  final String level;
  final List<String> instructions;
  final List<String> muscles;
  final String setsLabel;
  final String repsLabel;
  final String durationLabel;
  final String setupTip;
  /// Bundled looping demo clip showing correct form, if available.
  final String? demoAssetPath;
}

/// Canonical detail records keyed by [ExerciseDetail.exerciseId].
const Map<String, ExerciseDetail> kExerciseDetails = {
  'ctk': ExerciseDetail(
    exerciseId: 'ctk',
    title: 'Hiding Face',
    category: 'Low-back rehabilitation · CTK',
    level: 'Beginner',
    setsLabel: 'Open sets',
    repsLabel: 'Valid form',
    durationLabel: '~ 2 min',
    setupTip:
        'Stand facing the camera with head, torso, and arms fully visible. Keep the phone steady.',
    demoAssetPath: 'assets/demos/demo_ctk.mp4',
    instructions: [
      'Stand tall facing the camera, feet about hip-width apart.',
      'Raise both hands toward your face as if gently covering it.',
      'Keep your elbows soft and your spine upright — avoid collapsing the torso.',
      'Return your arms controlled to the sides to finish one valid cycle.',
    ],
    muscles: [
      'Shoulders & upper arms',
      'Core / trunk stabilizers',
      'Upper back',
      'Neck (posture control)',
    ],
  ),
  'elk': ExerciseDetail(
    exerciseId: 'elk',
    title: 'Flank Stretch',
    category: 'Low-back rehabilitation · ELK',
    level: 'Beginner',
    setsLabel: 'Open sets',
    repsLabel: 'Valid form',
    durationLabel: '~ 2 min',
    setupTip:
        'Face the camera with your full torso and both arms in view for side bending.',
    demoAssetPath: 'assets/demos/demo_elk.mp4',
    instructions: [
      'Stand facing the camera with arms relaxed at your sides.',
      'Reach one arm overhead and gently bend your torso to the opposite side.',
      'Feel a stretch along the flank without twisting or leaning forward.',
      'Return to center, then repeat to the other side with controlled motion.',
    ],
    muscles: [
      'Obliques / flank',
      'Latissimus dorsi',
      'Shoulder girdle',
      'Core stabilizers',
    ],
  ),
  'rtk': ExerciseDetail(
    exerciseId: 'rtk',
    title: 'Torso Rotation',
    category: 'Low-back rehabilitation · RTK',
    level: 'Beginner',
    setsLabel: 'Open sets',
    repsLabel: 'Valid form',
    durationLabel: '~ 2 min',
    setupTip:
        'Face the camera; keep hips facing forward while rotating the upper body.',
    demoAssetPath: 'assets/demos/demo_rtk.mp4',
    instructions: [
      'Stand tall facing the camera with arms in front of your chest or out lightly.',
      'Rotate your torso to one side while keeping hips stable.',
      'Pause briefly at a comfortable range — do not force the twist.',
      'Return to center, then rotate to the other side with smooth control.',
    ],
    muscles: [
      'Obliques',
      'Thoracic rotators',
      'Core / lumbar stabilizers',
      'Shoulders (arm position)',
    ],
  ),
  'pushups': ExerciseDetail(
    exerciseId: 'pushups',
    title: 'Push-Ups',
    category: 'Upper body strength',
    level: 'Beginner',
    setsLabel: 'Open sets',
    repsLabel: 'Valid reps',
    durationLabel: '~ 3 min',
    setupTip:
        'Place the phone on the floor so your body is seen from the side, head to feet in frame.',
    demoAssetPath: 'assets/demos/demo_pushups.mp4',
    instructions: [
      'Get into a straight plank: hands under shoulders, body in one line.',
      'Lower until your elbows bend and your chest moves toward the floor.',
      'Press back up until your arms are nearly straight.',
      'Keep your hips from sagging or piking — only clean form counts as a rep.',
    ],
    muscles: [
      'Chest (pectorals)',
      'Shoulders (deltoids)',
      'Triceps',
      'Core stabilizers',
    ],
  ),
  'arm_raises': ExerciseDetail(
    exerciseId: 'arm_raises',
    title: 'Arm Raise & Lower',
    category: 'Shoulder mobility',
    level: 'Beginner',
    setsLabel: 'Open sets',
    repsLabel: 'Valid reps',
    durationLabel: '~ 2 min',
    setupTip:
        'Stand facing the camera with both arms fully visible from sides to overhead.',
    demoAssetPath: 'assets/demos/demo_arm_raises.mp4',
    instructions: [
      'Stand tall facing the camera with both arms relaxed at your sides.',
      'Raise both arms together until they reach about shoulder height or higher.',
      'Pause briefly at the top with elbows softly straight.',
      'Lower both arms controlled back to your sides to finish one valid rep.',
    ],
    muscles: [
      'Deltoids (shoulders)',
      'Upper trapezius',
      'Rotator cuff',
      'Scapular stabilizers',
    ],
  ),
};

/// Returns bundled detail for [exerciseId], or null if unknown.
ExerciseDetail? detailFor(String exerciseId) => kExerciseDetails[exerciseId];

/// Picker / list icon for a known exercise id.
IconData iconForExercise(String exerciseId) {
  switch (exerciseId) {
    case 'ctk':
      return Icons.face_retouching_natural_rounded;
    case 'elk':
      return Icons.accessibility_new_rounded;
    case 'rtk':
      return Icons.sync_rounded;
    case 'arm_raises':
      return Icons.accessibility_new_rounded;
    case 'pushups':
    default:
      return Icons.fitness_center_rounded;
  }
}
