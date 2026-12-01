import 'package:material_ui/material_ui.dart';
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
import '../providers/workout_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/gamept_brand.dart';
import '../widgets/user_avatar.dart';

Future<void> _openGamingChoices(
  BuildContext context,
  WidgetRef ref, {
  required String exerciseId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Play Mode',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Live Competition challenges a peer. Solo Ranked earns leaderboard points alone.',
                style: TextStyle(color: AppColors.lightMuted),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.people_alt_rounded),
                title: const Text('Live Competition'),
                subtitle: const Text('Invite someone from Forum'),
                onTap: () {
                  Navigator.pop(ctx);
                  context.go('/friends');
                },
              ),
              ListTile(
                leading: const Icon(Icons.emoji_events_rounded),
                title: const Text('Solo Ranked Mode'),
                subtitle: const Text('Train alone — points count on the board'),
                onTap: () {
                  ref.read(workoutModeProvider.notifier).state = 'ranked';
                  Navigator.pop(ctx);
                  context.push('/exercise/$exerciseId/detail');
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Home: greeting, points, journey timeline, and demo exercises.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _selectedExerciseId;

  static const _dayTitles = [
    'Foundation day',
    'Build control',
    'Move with ease',
    'Find your flow',
    'Celebrate progress',
  ];

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatDateHeader(DateTime d) {
    const days = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    const months = [
      'JANUARY',
      'FEBRUARY',
      'MARCH',
      'APRIL',
      'MAY',
      'JUNE',
      'JULY',
      'AUGUST',
      'SEPTEMBER',
      'OCTOBER',
      'NOVEMBER',
      'DECEMBER',
    ];
    return '${days[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
  }

  List<_JourneyDay> _buildJourney({
    required DateTime now,
    required List<Exercise> available,
    required List<ExerciseAssignment> assignments,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final demoItems = available
        .take(3)
        .map(
          (e) => _JourneyExercise(
            id: e.id,
            name: e.name,
            meta: e.subtitle ?? 'Demo',
            icon: e.icon,
          ),
        )
        .toList(growable: false);
    final prescribed = assignments
        .take(3)
        .map(
          (a) => _JourneyExercise(
            id: a.exerciseId,
            name: a.exerciseName,
            meta: a.setsRepsLabel,
            icon: Icons.fitness_center_rounded,
          ),
        )
        .toList(growable: false);

    return List.generate(5, (i) {
      final date = monday.add(Duration(days: i));
      final isToday = date == today;
      final isPast = date.isBefore(today);
      final items = isToday
          ? (prescribed.isNotEmpty ? prescribed : demoItems)
          : demoItems;
      return _JourneyDay(
        date: date,
        title: _dayTitles[i.clamp(0, _dayTitles.length - 1)],
        isToday: isToday,
        isPast: isPast,
        isLocked: date.isAfter(today),
        exercises: items,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(dashboardStatsProvider);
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
    final notes = (ref.watch(notificationsProvider).valueOrNull ?? const [])
        .where((n) => !n.read)
        .toList(growable: false);
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final isGuest = authUser?.isAnonymous ?? true;
    final fullName = firestoreProfile?.effectiveDisplayName ??
        (isGuest
            ? 'Guest Athlete'
            : (authUser?.displayName ?? 'Athlete'));
    final name = fullName.split(RegExp(r'\s+')).first;
    final points = firestoreProfile?.totalPoints ?? (stats.totalReps * 10);
    final available = exercises.where((e) => e.available).toList();
    final now = DateTime.now();
    final journey = _buildJourney(
      now: now,
      available: available,
      assignments: assignments,
    );
    final todayDay = journey.firstWhere(
      (d) => d.isToday,
      orElse: () => journey.first,
    );
    final selectedId = _selectedExerciseId ??
        (todayDay.exercises.isNotEmpty ? todayDay.exercises.first.id : null);
    final doneDays = journey.where((d) => d.isPast).length;
    final weekProgress = (doneDays / journey.length).clamp(0.0, 1.0);
    final notifyCount = invites.length + requests.length + notes.length;
    final challengeFriend = friends.isNotEmpty ? friends.first : null;

    return Scaffold(
      backgroundColor: AppColors.lightBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          children: [
            GameptTopBar(
              onBell: () => context.go('/friends'),
              showBellDot: notifyCount > 0,
            ),
            const SizedBox(height: 12),
            Text(
              _formatDateHeader(now),
              style: const TextStyle(
                color: AppColors.lightMuted,
                fontWeight: FontWeight.w700,
                fontSize: 12,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${_greetingForHour(now.hour)}, $name',
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
                fontSize: 28,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 16),
            _PointsCard(points: points),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StreakCard(streak: stats.currentStreak),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ChallengeCard(
                    friendName: challengeFriend?.displayName,
                    friendInitials: challengeFriend?.initials,
                    myInitials: firestoreProfile?.initials ??
                        (name.isEmpty ? '?' : name[0].toUpperCase()),
                    onTap: () => context.go('/friends'),
                  ),
                ),
              ],
            ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Material(
                color: AppColors.lightSurface,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  leading: const Icon(
                    Icons.notifications_active_rounded,
                    color: AppColors.accentDeep,
                  ),
                  title: Text(
                    notes.first.title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(notes.first.body, maxLines: 2),
                  onTap: () async {
                    await ref
                        .read(careServiceProvider)
                        .markNotificationRead(notes.first.id);
                  },
                ),
              ),
            ],
            const SizedBox(height: 24),
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your journey',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          color: AppColors.navy,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Week 1 · Build your base',
                        style: TextStyle(
                          color: AppColors.lightMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '$doneDays / ${journey.length} days',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: weekProgress,
                minHeight: 8,
                backgroundColor: AppColors.lightBorder,
                color: AppColors.accent,
              ),
            ),
            const SizedBox(height: 18),
            for (final day in journey)
              _JourneyDayTile(
                day: day,
                selectedExerciseId: selectedId,
                onSelectExercise: (id) => setState(() => _selectedExerciseId = id),
              ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: selectedId == null
                        ? null
                        : () {
                            ref.read(workoutModeProvider.notifier).state =
                                'regular';
                            context.push('/exercise/$selectedId/detail');
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: BorderSide.none,
                      backgroundColor: AppColors.lightSurfaceAlt,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Train Mode',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: selectedId == null
                        ? null
                        : () => _openGamingChoices(
                              context,
                              ref,
                              exerciseId: selectedId,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.navy,
                      minimumSize: const Size(0, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Play Mode',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),
            const Text(
              'Demo exercises',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Try any exercise without a doctor prescription.',
              style: TextStyle(
                color: AppColors.lightMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            for (final e in available)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DemoExerciseCard(
                  exercise: e,
                  onTrain: () {
                    ref.read(workoutModeProvider.notifier).state = 'regular';
                    context.push('/exercise/${e.id}/detail');
                  },
                  onPlay: () => _openGamingChoices(
                    context,
                    ref,
                    exerciseId: e.id,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _JourneyExercise {
  const _JourneyExercise({
    required this.id,
    required this.name,
    required this.meta,
    required this.icon,
  });

  final String id;
  final String name;
  final String meta;
  final IconData icon;
}

class _JourneyDay {
  const _JourneyDay({
    required this.date,
    required this.title,
    required this.isToday,
    required this.isPast,
    required this.isLocked,
    required this.exercises,
  });

  final DateTime date;
  final String title;
  final bool isToday;
  final bool isPast;
  final bool isLocked;
  final List<_JourneyExercise> exercises;
}

class _PointsCard extends StatelessWidget {
  const _PointsCard({required this.points});

  final int points;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.bolt_rounded, color: AppColors.navy),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_formatPoints(points)} points',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: AppColors.navy,
                  ),
                ),
                const Text(
                  'Earned from movement and accuracy',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _formatPoints(int n) {
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final fromEnd = s.length - i;
      buf.write(s[i]);
      if (fromEnd > 1 && fromEnd % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.navy,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.check_rounded, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 14),
          Text(
            '$streak day streak',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            streak > 0 ? 'Keep it going!' : 'Start today!',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChallengeCard extends StatelessWidget {
  const _ChallengeCard({
    required this.myInitials,
    required this.onTap,
    this.friendName,
    this.friendInitials,
  });

  final String myInitials;
  final String? friendName;
  final String? friendInitials;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hasFriend = friendName != null;
    return Material(
      color: AppColors.lightSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.lightBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                hasFriend ? "${friendName!.split(' ').first}'s challenge" : 'Find a challenge',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  UserAvatar(radius: 14, fontSize: 11, initials: myInitials),
                  const SizedBox(width: 6),
                  UserAvatar(
                    radius: 14,
                    fontSize: 11,
                    initials: friendInitials ?? '?',
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                hasFriend ? 'Tap to compete' : 'Invite a friend',
                style: const TextStyle(
                  color: AppColors.lightMuted,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: hasFriend ? 0.6 : 0.15,
                  minHeight: 6,
                  backgroundColor: AppColors.lightBorder,
                  color: const Color(0xFFE0B84A),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JourneyDayTile extends StatelessWidget {
  const _JourneyDayTile({
    required this.day,
    required this.selectedExerciseId,
    required this.onSelectExercise,
  });

  final _JourneyDay day;
  final String? selectedExerciseId;
  final ValueChanged<String> onSelectExercise;

  @override
  Widget build(BuildContext context) {
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final label = '${weekdays[day.date.weekday - 1]} · ${day.date.day}';
    final count = day.exercises.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: day.isLocked
                        ? AppColors.lightBorder
                        : day.isToday
                            ? AppColors.accent
                            : AppColors.success,
                    shape: BoxShape.circle,
                  ),
                  child: day.isLocked
                      ? const Icon(Icons.lock_rounded, size: 14, color: AppColors.lightMuted)
                      : day.isPast
                          ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                          : Text(
                              '$count',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                                fontSize: 12,
                              ),
                            ),
                ),
                Container(
                  width: 2,
                  height: day.isToday ? 8 : 28,
                  color: AppColors.lightBorder,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: AppColors.lightMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (day.isToday)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'TODAY',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            color: AppColors.navy,
                          ),
                        ),
                      )
                    else if (day.isPast)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightSurfaceAlt,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'DONE',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            color: AppColors.lightMuted,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightSurfaceAlt,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'LOCKED',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                            color: AppColors.lightMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  day.title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  '$count exercises to complete',
                  style: const TextStyle(
                    color: AppColors.lightMuted,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                if (day.isToday) ...[
                  const SizedBox(height: 10),
                  for (final e in day.exercises)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: AppColors.lightSurface,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          onTap: () => onSelectExercise(e.id),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selectedExerciseId == e.id
                                    ? AppColors.accent
                                    : AppColors.lightBorder,
                                width: selectedExerciseId == e.id ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppColors.accent.withValues(alpha: 0.35),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(e.icon, color: AppColors.navy),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.navy,
                                        ),
                                      ),
                                      Text(
                                        e.meta,
                                        style: const TextStyle(
                                          color: AppColors.lightMuted,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  selectedExerciseId == e.id
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  color: selectedExerciseId == e.id
                                      ? AppColors.accentDeep
                                      : AppColors.lightMuted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoExerciseCard extends StatelessWidget {
  const _DemoExerciseCard({
    required this.exercise,
    required this.onTrain,
    required this.onPlay,
  });

  final Exercise exercise;
  final VoidCallback onTrain;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightSurface,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.accent.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(exercise.icon, color: AppColors.navy),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                      ),
                      Text(
                        exercise.subtitle ?? 'Open demo · no prescription needed',
                        style: const TextStyle(
                          color: AppColors.lightMuted,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onTrain,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.navy,
                      side: BorderSide.none,
                      backgroundColor: AppColors.lightSurfaceAlt,
                    ),
                    child: const Text('Train'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onPlay,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.navy,
                    ),
                    child: const Text('Play'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
