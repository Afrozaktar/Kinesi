import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/exercise.dart';
import '../models/exercise_assignment.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/care_provider.dart';
import '../providers/dashboard_stats_provider.dart';
import '../providers/dummy_data.dart';
import '../providers/social_provider.dart';
import '../providers/user_profile_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/user_avatar.dart';

/// XP levels are display-only: every 500 points unlocks the next level.
const int _kXpPerLevel = 500;

/// Main dashboard: XP level, daily goal, quick start, and social prompts.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(dashboardStatsProvider);
    final rank = ref.watch(myRankProvider).valueOrNull;
    final goal = ref.watch(dailyGoalProvider);
    final authUser = ref.watch(authProvider);
    final firestoreProfile = ref.watch(userProfileProvider).when(
          data: (UserProfile? value) => value,
          loading: () => null,
          error: (Object _, StackTrace _) => null,
        );
    final exercises = ref.watch(exercisesProvider);
    final invites = ref.watch(matchInvitesProvider).valueOrNull ?? const [];
    final requests = ref.watch(incomingRequestsProvider).valueOrNull ?? const [];
    final assignments = (ref.watch(myAssignmentsProvider).valueOrNull ??
            const <ExerciseAssignment>[])
        .where((a) => a.isActive)
        .toList(growable: false);
    final doctorGroups =
        ref.watch(myInjuryGroupsProvider).valueOrNull ?? const [];
    final isGuest = authUser?.isAnonymous ?? true;
    final fullName = firestoreProfile?.effectiveDisplayName ??
        (isGuest
            ? 'Guest Athlete'
            : (authUser?.displayName ?? 'Athlete'));
    final name = fullName.split(RegExp(r'\s+')).first;
    final points = firestoreProfile?.totalPoints ??
        (stats.totalReps * 10);
    final level = (points ~/ _kXpPerLevel) + 1;
    final xpInLevel = points % _kXpPerLevel;
    final weekTarget = goal * 7;
    final weekPct = weekTarget <= 0
        ? 0
        : ((stats.weekReps / weekTarget) * 100).round().clamp(0, 100);
    final available = exercises.where((e) => e.available).toList();
    final firstExercise = available.isEmpty ? null : available.first;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF7BC67E),
              Color(0xFFB8E0F0),
              Color(0xFFE8F4FC),
            ],
            stops: [0.0, 0.35, 1.0],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              _Header(
                name: name,
                onLogoTap: () => context.go('/leaderboard'),
                rankLabel: rank == null ? null : '#$rank',
              ),
              const SizedBox(height: 16),
              _XpCard(
                level: level,
                xp: xpInLevel,
                xpMax: _kXpPerLevel,
                photoUrl: firestoreProfile?.photoUrl,
                photoBase64: firestoreProfile?.customPhotoBase64,
                avatarColorHex: firestoreProfile?.avatarColor,
                initials: firestoreProfile?.initials ??
                    (isGuest
                        ? 'G'
                        : (fullName.trim().isEmpty
                            ? '?'
                            : fullName.trim()[0].toUpperCase())),
                onTap: () => context.go('/profile'),
              ),
              if (invites.isNotEmpty || requests.isNotEmpty) ...[
                const SizedBox(height: 12),
                _SocialNudge(
                  invites: invites.length,
                  requests: requests.length,
                  onTap: () => context.go('/friends'),
                ),
              ],
              if (assignments.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'From your doctor',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF1B2A4A),
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 10),
                for (final a in assignments.take(4))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _AssignedCard(
                      assignment: a,
                      onStart: () =>
                          context.push('/exercise/${a.exerciseId}/detail'),
                    ),
                  ),
              ],
              if (doctorGroups.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Your injury groups',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: const Color(0xFF1B2A4A),
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 10),
                for (final g in doctorGroups.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      tileColor: Colors.white.withValues(alpha: 0.85),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      leading: const Icon(Icons.groups_rounded,
                          color: AppColors.accent),
                      title: Text(
                        g.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text('${g.injuryTag} · compete with peers'),
                      onTap: () => context.push(
                        '/community/${Uri.encodeComponent(g.injuryTag)}',
                      ),
                    ),
                  ),
              ],
              const SizedBox(height: 18),
              Text(
                "Today's Plan",
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: const Color(0xFF1B2A4A),
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              _TodayPlanCard(
                exercises: available,
                onStart: (id) => context.push('/exercise/$id/detail'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _ModeTile(
                      label: 'Regular Mode',
                      icon: Icons.fitness_center_rounded,
                      color: const Color(0xFF3DDC97),
                      onTap: firstExercise == null
                          ? null
                          : () => context.push(
                                '/exercise/${firstExercise.id}/detail',
                              ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ModeTile(
                      label: 'Game Mode',
                      icon: Icons.sports_esports_rounded,
                      color: AppColors.accent,
                      onTap: () => context.go('/friends'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _StatTile(
                    label: 'Day Streak',
                    value: '${stats.currentStreak}',
                    icon: Icons.local_fire_department_rounded,
                    iconColor: const Color(0xFFFF8A3D),
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    label: 'Total Points',
                    value: '$points',
                    icon: Icons.stars_rounded,
                    iconColor: AppColors.gold,
                  ),
                  const SizedBox(width: 10),
                  _StatTile(
                    label: 'This Week',
                    value: '$weekPct%',
                    icon: Icons.pie_chart_rounded,
                    iconColor: AppColors.accent,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.name,
    required this.onLogoTap,
    this.rankLabel,
  });

  final String name;
  final VoidCallback onLogoTap;
  final String? rankLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, $name! 👋',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      shadows: const [
                        Shadow(blurRadius: 10, color: Color(0x44000000)),
                      ],
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Keep going on your recovery journey!',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.92),
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
        GestureDetector(
          onTap: onLogoTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                rankLabel ?? 'GF',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AssignedCard extends StatelessWidget {
  const _AssignedCard({
    required this.assignment,
    required this.onStart,
  });

  final ExerciseAssignment assignment;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onStart,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.medical_services_rounded,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      assignment.exerciseName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1B2A4A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      assignment.instructions.isNotEmpty
                          ? assignment.instructions
                          : 'Assigned by ${assignment.assignedByName}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF7B879C),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    if (assignment.targetReps != null)
                      Text(
                        'Target ${assignment.targetReps} reps',
                        style: const TextStyle(
                          color: AppColors.accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.play_circle_fill_rounded, color: AppColors.accent),
            ],
          ),
        ),
      ),
    );
  }
}

class _XpCard extends StatelessWidget {
  const _XpCard({
    required this.level,
    required this.xp,
    required this.xpMax,
    required this.initials,
    required this.onTap,
    this.photoUrl,
    this.photoBase64,
    this.avatarColorHex,
  });

  final int level;
  final int xp;
  final int xpMax;
  final String initials;
  final String? photoUrl;
  final String? photoBase64;
  final String? avatarColorHex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = xpMax <= 0 ? 0.0 : (xp / xpMax).clamp(0.0, 1.0);
    final hasCustomPhoto =
        (photoBase64 != null && photoBase64!.trim().isNotEmpty) ||
            (photoUrl != null && photoUrl!.trim().isNotEmpty);

    return Material(
      color: const Color(0xFF1E4A8C),
      borderRadius: BorderRadius.circular(22),
      elevation: 4,
      shadowColor: Colors.black26,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: hasCustomPhoto
                      ? UserAvatar(
                          radius: 32,
                          fontSize: 22,
                          initials: initials,
                          photoUrl: photoUrl,
                          photoBase64: photoBase64,
                          avatarColorHex: avatarColorHex,
                        )
                      : Image.asset(
                          'assets/dashboard_avatar.jpg',
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF8A3D),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Lvl $level',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 10,
                        backgroundColor: Colors.white.withValues(alpha: 0.22),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF4DA3FF),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$xp / $xpMax XP',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayPlanCard extends StatelessWidget {
  const _TodayPlanCard({
    required this.exercises,
    required this.onStart,
  });

  final List<Exercise> exercises;
  final ValueChanged<String> onStart;

  @override
  Widget build(BuildContext context) {
    if (exercises.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text('No workouts available yet.'),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          for (var i = 0; i < exercises.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                color: Theme.of(context).colorScheme.outline.withValues(
                      alpha: 0.5,
                    ),
              ),
            _PlanRow(
              exercise: exercises[i],
              onStart: () => onStart(exercises[i].id),
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanRow extends StatelessWidget {
  const _PlanRow({required this.exercise, required this.onStart});

  final Exercise exercise;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: exercise.iconBuilder != null
                ? Center(
                    child: exercise.iconBuilder!(AppColors.accent, 26),
                  )
                : Icon(exercise.icon, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  exercise.subtitle ?? 'AI form tracking ready',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          Material(
            color: const Color(0xFFFF8A3D),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onStart,
              child: const SizedBox(
                width: 48,
                height: 48,
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(18),
      elevation: 2,
      shadowColor: color.withValues(alpha: 0.35),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
          child: Column(
            children: [
              Icon(icon, color: Colors.white, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: iconColor, size: 22),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialNudge extends StatelessWidget {
  const _SocialNudge({
    required this.invites,
    required this.requests,
    required this.onTap,
  });

  final int invites;
  final int requests;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (invites > 0) '$invites match invite${invites == 1 ? '' : 's'}',
      if (requests > 0)
        '$requests friend request${requests == 1 ? '' : 's'}',
    ];
    return Material(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.notifications_active_rounded,
                  color: AppColors.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  parts.join(' · '),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
