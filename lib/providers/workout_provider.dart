/// In-memory state for an active camera workout (reps, timer, form hints).
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout_session.dart';

/// Snapshot of reps, elapsed time, and latest form feedback during a set.
class ActiveWorkout {
  const ActiveWorkout({
    this.reps = 0,
    this.elapsed = Duration.zero,
    this.formStatus = 'Get into push-up position',
    this.formOk = true,
  });

  final int reps;
  final Duration elapsed;
  final String formStatus;
  final bool formOk;

  ActiveWorkout copyWith({
    int? reps,
    Duration? elapsed,
    String? formStatus,
    bool? formOk,
  }) {
    return ActiveWorkout(
      reps: reps ?? this.reps,
      elapsed: elapsed ?? this.elapsed,
      formStatus: formStatus ?? this.formStatus,
      formOk: formOk ?? this.formOk,
    );
  }
}

/// Mutable session state for the live workout screen (not persisted here).
class ActiveWorkoutNotifier extends Notifier<ActiveWorkout> {
  @override
  ActiveWorkout build() => const ActiveWorkout();

  void tick() {
    state = state.copyWith(
      elapsed: state.elapsed + const Duration(seconds: 1),
    );
  }

  void addRep() {
    state = state.copyWith(reps: state.reps + 1);
  }

  /// Called for every camera frame, so it only updates state when something
  /// actually changed (avoids rebuilding the screen 15 times per second).
  void setForm({required bool ok, String? message}) {
    final status = message ?? (ok ? 'Good form' : 'Check your form');
    if (state.formOk == ok && state.formStatus == status) return;
    state = state.copyWith(formOk: ok, formStatus: status);
  }

  void reset() {
    state = const ActiveWorkout();
  }
}

final activeWorkoutProvider =
NotifierProvider<ActiveWorkoutNotifier, ActiveWorkout>(
  ActiveWorkoutNotifier.new,
);

/// Most recently completed session, for post-workout summary UI.
final lastSessionProvider = StateProvider<WorkoutSession?>((ref) => null);
