import 'package:flutter/material.dart';

import '../models/workout_session.dart';
import '../theme/app_theme.dart';
import 'push_up_icon.dart';

/// Single row for a past workout (exercise, reps, duration, date).
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session});

  final WorkoutSession session;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: session.exerciseId == 'pushups'
                ? Center(child: PushUpIcon(size: 26, color: scheme.primary))
                : Icon(
                    switch (session.exerciseId) {
                      'arm_raises' || 'elk' => Icons.accessibility_new_rounded,
                      'ctk' => Icons.face_retouching_natural_rounded,
                      'rtk' => Icons.sync_rounded,
                      _ => Icons.fitness_center_rounded,
                    },
                    color: scheme.primary,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.exerciseName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  _formatDate(session.completedAt),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                session.points > 0
                    ? '${session.reps} reps · ${session.points} pts'
                    : '${session.reps} reps',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                [
                  session.durationLabel,
                  '${session.formAccuracy.round()}% form',
                  if (session.opponentName != null)
                    'vs ${session.opponentName}',
                  if (session.matchOutcome != null) session.matchOutcome!,
                ].join(' · '),
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  String _formatDate(DateTime dt) {
    final weekday = _weekdays[dt.weekday - 1];
    final month = _months[dt.month - 1];
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    return '$weekday, $month ${dt.day} · $hour:$minute $ampm';
  }
}