/// Static sample data for previews and offline UI demos (not used in production).
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exercise.dart';
import '../models/leaderboard_entry.dart';
import '../models/workout_session.dart';
import '../widgets/push_up_icon.dart';

/// Placeholder dashboard numbers until workouts are stored in Firestore.
class DummyUserStats {
  const DummyUserStats({
    required this.name,
    required this.rank,
    required this.joinDate,
    required this.totalWorkouts,
    required this.totalReps,
    required this.bestStreak,
    required this.currentStreak,
    required this.todayReps,
    required this.weeklyTotal,
  });

  final String name;
  final int rank;
  final DateTime joinDate;
  final int totalWorkouts;
  final int totalReps;
  final int bestStreak;
  final int currentStreak;
  final int todayReps;
  final int weeklyTotal;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}

final currentUserProvider = Provider<DummyUserStats>((ref) {
  return DummyUserStats(
    name: 'Alex Rivera',
    rank: 4,
    joinDate: DateTime(2026, 3, 12),
    totalWorkouts: 28,
    totalReps: 1840,
    bestStreak: 12,
    currentStreak: 6,
    todayReps: 42,
    weeklyTotal: 318,
  );
});

final exercisesProvider = Provider<List<Exercise>>((ref) {
  return const [
    Exercise(
      id: 'ctk',
      name: 'Hiding Face',
      icon: Icons.face_retouching_natural_rounded,
      available: true,
      subtitle: 'KERAAL CTK · form AI',
    ),
    Exercise(
      id: 'elk',
      name: 'Flank Stretch',
      icon: Icons.accessibility_new_rounded,
      available: true,
      subtitle: 'KERAAL ELK · form AI',
    ),
    Exercise(
      id: 'rtk',
      name: 'Torso Rotation',
      icon: Icons.sync_rounded,
      available: true,
      subtitle: 'KERAAL RTK · form AI',
    ),
    Exercise(
      id: 'pushups',
      name: 'Push-Ups',
      icon: Icons.fitness_center_rounded,
      iconBuilder: PushUpIcon.builder,
      available: true,
      subtitle: 'Classic rule-based tracking',
    ),
    Exercise(
      id: 'arm_raises',
      name: 'Arm Raise & Lower',
      icon: Icons.accessibility_new_rounded,
      available: true,
      subtitle: 'Classic rule-based tracking',
    ),
  ];
});

final historyProvider = Provider<List<WorkoutSession>>((ref) {
  final now = DateTime.now();
  return [
    WorkoutSession(
      id: 's1',
      exerciseId: 'pushups',
      exerciseName: 'Push-Ups',
      reps: 42,
      duration: const Duration(minutes: 4, seconds: 18),
      formAccuracy: 91,
      completedAt: now.subtract(const Duration(hours: 3)),
    ),
    WorkoutSession(
      id: 's2',
      exerciseId: 'pushups',
      exerciseName: 'Push-Ups',
      reps: 35,
      duration: const Duration(minutes: 3, seconds: 52),
      formAccuracy: 88,
      completedAt: now.subtract(const Duration(days: 1, hours: 2)),
    ),
    WorkoutSession(
      id: 's3',
      exerciseId: 'pushups',
      exerciseName: 'Push-Ups',
      reps: 50,
      duration: const Duration(minutes: 5, seconds: 7),
      formAccuracy: 94,
      completedAt: now.subtract(const Duration(days: 2, hours: 5)),
    ),
    WorkoutSession(
      id: 's4',
      exerciseId: 'pushups',
      exerciseName: 'Push-Ups',
      reps: 28,
      duration: const Duration(minutes: 3, seconds: 11),
      formAccuracy: 82,
      completedAt: now.subtract(const Duration(days: 3, hours: 1)),
    ),
    WorkoutSession(
      id: 's5',
      exerciseId: 'pushups',
      exerciseName: 'Push-Ups',
      reps: 61,
      duration: const Duration(minutes: 6, seconds: 44),
      formAccuracy: 90,
      completedAt: now.subtract(const Duration(days: 5)),
    ),
  ];
});

final weeklyLeaderboardProvider = Provider<List<LeaderboardEntry>>((ref) {
  return const [
    LeaderboardEntry(
      rank: 1,
      userId: 'u1',
      name: 'Jordan Lee',
      reps: 512,
    ),
    LeaderboardEntry(
      rank: 2,
      userId: 'u2',
      name: 'Sam Okonkwo',
      reps: 478,
    ),
    LeaderboardEntry(
      rank: 3,
      userId: 'u3',
      name: 'Priya Shah',
      reps: 441,
    ),
    LeaderboardEntry(
      rank: 4,
      userId: 'me',
      name: 'Alex Rivera',
      reps: 318,
      isCurrentUser: true,
    ),
    LeaderboardEntry(
      rank: 5,
      userId: 'u5',
      name: 'Chris Nguyen',
      reps: 290,
    ),
    LeaderboardEntry(
      rank: 6,
      userId: 'u6',
      name: 'Maya Chen',
      reps: 264,
    ),
    LeaderboardEntry(
      rank: 7,
      userId: 'u7',
      name: 'Luis Ortega',
      reps: 221,
    ),
    LeaderboardEntry(
      rank: 8,
      userId: 'u8',
      name: 'Nora Patel',
      reps: 198,
    ),
  ];
});

final allTimeLeaderboardProvider = Provider<List<LeaderboardEntry>>((ref) {
  return const [
    LeaderboardEntry(
      rank: 1,
      userId: 'u2',
      name: 'Sam Okonkwo',
      reps: 4120,
    ),
    LeaderboardEntry(
      rank: 2,
      userId: 'u1',
      name: 'Jordan Lee',
      reps: 3894,
    ),
    LeaderboardEntry(
      rank: 3,
      userId: 'u3',
      name: 'Priya Shah',
      reps: 3601,
    ),
    LeaderboardEntry(
      rank: 4,
      userId: 'u5',
      name: 'Chris Nguyen',
      reps: 2210,
    ),
    LeaderboardEntry(
      rank: 5,
      userId: 'me',
      name: 'Alex Rivera',
      reps: 1840,
      isCurrentUser: true,
    ),
    LeaderboardEntry(
      rank: 6,
      userId: 'u6',
      name: 'Maya Chen',
      reps: 1702,
    ),
    LeaderboardEntry(
      rank: 7,
      userId: 'u7',
      name: 'Luis Ortega',
      reps: 1544,
    ),
    LeaderboardEntry(
      rank: 8,
      userId: 'u8',
      name: 'Nora Patel',
      reps: 1290,
    ),
  ];
});
