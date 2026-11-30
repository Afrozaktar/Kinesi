import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/history_period.dart';
import '../models/workout_session.dart';
import '../providers/dashboard_stats_provider.dart';
import '../providers/sessions_provider.dart';
import '../providers/user_profile_provider.dart';
import '../social/match_scoring.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/session_tile.dart';

/// Past workouts with daily / weekly / monthly charts and session list.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// 0 = Week, 1 = Month, 2 = All Time (same data as daily / weekly / monthly).
  int _tab = 0;

  HistoryView get _view {
    switch (_tab) {
      case 1:
        return HistoryView.weekly;
      case 2:
        return HistoryView.monthly;
      default:
        return HistoryView.daily;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionsAsync = ref.watch(sessionsProvider);
    final stats = ref.watch(dashboardStatsProvider);
    final profile = ref.watch(userProfileProvider).valueOrNull;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace stackTrace) => _HistoryError(
            onRetry: () => ref.invalidate(sessionsProvider),
          ),
          data: (sessions) {
            final points = profile?.totalPoints ??
                pointsForValidReps(stats.totalReps);
            final workouts = profile?.workoutsCount ?? stats.totalWorkouts;
            final streak = stats.currentStreak;
            final bestStreak = stats.bestStreak;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Text(
                    'My Progress',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1B2A4A),
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _SegmentedTabs(
                    index: _tab,
                    labels: const ['Week', 'Month', 'All Time'],
                    onChanged: (i) => setState(() => _tab = i),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: sessions.isEmpty
                      ? const _EmptyHistory()
                      : _ProgressBody(
                          view: _view,
                          sessions: sessions,
                          workouts: workouts,
                          points: points,
                          streak: streak,
                          bestStreak: bestStreak,
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SegmentedTabs extends StatelessWidget {
  const _SegmentedTabs({
    required this.index,
    required this.labels,
    required this.onChanged,
  });

  final int index;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2F8),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: i == index ? AppColors.accent : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: i == index
                        ? [
                            BoxShadow(
                              color: AppColors.accent.withValues(alpha: 0.28),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: i == index
                          ? Colors.white
                          : const Color(0xFF7B879C),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProgressBody extends StatefulWidget {
  const _ProgressBody({
    required this.view,
    required this.sessions,
    required this.workouts,
    required this.points,
    required this.streak,
    required this.bestStreak,
  });

  final HistoryView view;
  final List<WorkoutSession> sessions;
  final int workouts;
  final int points;
  final int streak;
  final int bestStreak;

  @override
  State<_ProgressBody> createState() => _ProgressBodyState();
}

class _ProgressBodyState extends State<_ProgressBody> {
  final ScrollController _scroll = ScrollController();
  final Map<DateTime, GlobalKey> _keys = {};
  final Set<DateTime> _open = {};
  List<PeriodSummary> _periods = const [];
  bool _showAllAchievements = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(PeriodSummary p) {
    setState(() {
      if (!_open.remove(p.start)) _open.add(p.start);
    });
  }

  Future<void> _reveal(PeriodSummary p) async {
    setState(() => _open.add(p.start));
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    var ctx = _keys[p.start]?.currentContext;
    if (ctx == null && _scroll.hasClients) {
      final index = _periods.indexWhere((e) => e.start == p.start);
      final guess = 420.0 + math.max(0, index) * 140.0;
      _scroll.jumpTo(math.min(guess, _scroll.position.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      ctx = _keys[p.start]?.currentContext;
    }
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(
        ctx,
        alignment: 0.05,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final view = widget.view;
    final periods = buildPeriods(widget.sessions, view);
    _periods = periods;
    final window = periods.take(windowSize(view)).toList().reversed.toList();
    final avgForm = widget.sessions.isEmpty
        ? 0.0
        : widget.sessions.fold<double>(0, (s, e) => s + e.formAccuracy) /
            widget.sessions.length;

    final achievements = _achievements(
      workouts: widget.workouts,
      streak: math.max(widget.streak, widget.bestStreak),
      avgForm: avgForm,
      points: widget.points,
      sessions: widget.sessions,
    );
    final shown = _showAllAchievements
        ? achievements
        : achievements.take(6).toList();

    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        _ChartCard(view: view, window: window, onSelect: _reveal),
        const SizedBox(height: 14),
        Row(
          children: [
            _MetricCard(value: '${widget.workouts}', label: 'Workouts'),
            const SizedBox(width: 10),
            _MetricCard(value: '${widget.points}', label: 'Points'),
            const SizedBox(width: 10),
            _StreakCard(streak: widget.streak),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Text(
              'Achievements',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const Spacer(),
            TextButton(
              onPressed: () =>
                  setState(() => _showAllAchievements = !_showAllAchievements),
              child: Text(
                _showAllAchievements ? 'Show less' : 'See all >',
                style: const TextStyle(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final a in shown) _AchievementBadge(achievement: a),
          ],
        ),
        const SizedBox(height: 22),
        Text(
          'History',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 10),
        for (final period in periods)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _PeriodCard(
              key: _keys.putIfAbsent(period.start, () => GlobalKey()),
              period: period,
              view: view,
              open: _open.contains(period.start),
              onToggle: () => _toggle(period),
            ),
          ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.view,
    required this.window,
    required this.onSelect,
  });

  final HistoryView view;
  final List<PeriodSummary> window;
  final void Function(PeriodSummary period) onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: _BarChart(
        values: [for (final p in window) p.reps],
        labels: [for (final p in window) chartLabel(view, p.start)],
        onTap: (i) => onSelect(window[i]),
      ),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({
    required this.values,
    required this.labels,
    required this.onTap,
  });

  final List<int> values;
  final List<String> labels;
  final void Function(int index) onTap;

  static const double _maxBarHeight = 110;

  @override
  Widget build(BuildContext context) {
    final maxValue = math.max(values.fold<int>(0, math.max), 1);
    final crowned = <int>{};
    if (values.isNotEmpty) {
      final sorted = [...values]..sort((a, b) => b.compareTo(a));
      final top = sorted.where((v) => v > 0).take(2).toSet();
      for (var i = 0; i < values.length; i++) {
        if (top.contains(values[i])) crowned.add(i);
      }
    }

    return SizedBox(
      height: 168,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 22,
                      child: crowned.contains(i)
                          ? const Icon(
                              Icons.workspace_premium_rounded,
                              color: AppColors.gold,
                              size: 20,
                            )
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      height: math.max(
                        8.0,
                        _maxBarHeight * values[i] / maxValue,
                      ),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(
                        gradient: values[i] == 0
                            ? null
                            : const LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Color(0xFF2F6BFF),
                                  Color(0xFF6B9BFF),
                                ],
                              ),
                        color: values[i] == 0
                            ? const Color(0xFFE8EEF7)
                            : null,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      labels[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF9AA3B2),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Text(
              value,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1B2A4A),
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF7B879C),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFFFFE08A), AppColors.gold],
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                '$streak',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Day Streak',
              style: TextStyle(
                color: Color(0xFF7B879C),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Achievement {
  const _Achievement({
    required this.title,
    required this.unlocked,
    required this.color,
    required this.icon,
  });

  final String title;
  final bool unlocked;
  final Color color;
  final IconData icon;
}

List<_Achievement> _achievements({
  required int workouts,
  required int streak,
  required double avgForm,
  required int points,
  required List<WorkoutSession> sessions,
}) {
  final hasGreatForm =
      sessions.any((s) => s.formAccuracy >= 90) || avgForm >= 88;
  return [
    _Achievement(
      title: 'First Workout',
      unlocked: workouts >= 1,
      color: const Color(0xFFFF5C7A),
      icon: Icons.star_rounded,
    ),
    _Achievement(
      title: '7 Day Streak',
      unlocked: streak >= 7,
      color: AppColors.gold,
      icon: Icons.local_fire_department_rounded,
    ),
    _Achievement(
      title: 'Form Master',
      unlocked: hasGreatForm,
      color: const Color(0xFF9B6DFF),
      icon: Icons.verified_rounded,
    ),
    _Achievement(
      title: '10 Workouts',
      unlocked: workouts >= 10,
      color: AppColors.accent,
      icon: Icons.fitness_center_rounded,
    ),
    _Achievement(
      title: '500 Points',
      unlocked: points >= 500,
      color: const Color(0xFF22C58B),
      icon: Icons.emoji_events_rounded,
    ),
    _Achievement(
      title: 'Social Star',
      unlocked: sessions.any((s) => s.matchId != null),
      color: const Color(0xFFFF8A3D),
      icon: Icons.groups_rounded,
    ),
  ];
}

class _AchievementBadge extends StatelessWidget {
  const _AchievementBadge({required this.achievement});

  final _Achievement achievement;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final color = a.unlocked ? a.color : const Color(0xFFC5CCD8);
    final width = (MediaQuery.sizeOf(context).width - 64) / 3;

    return SizedBox(
      width: width,
      child: Column(
        children: [
          Container(
            width: 64,
            height: 72,
            decoration: BoxDecoration(
              color: color.withValues(alpha: a.unlocked ? 0.18 : 0.10),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(alpha: a.unlocked ? 0.85 : 0.35),
                width: 2,
              ),
            ),
            child: Icon(
              a.unlocked ? a.icon : Icons.lock_rounded,
              color: color,
              size: 28,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            a.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: a.unlocked
                  ? const Color(0xFF1B2A4A)
                  : const Color(0xFF9AA3B2),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    super.key,
    required this.period,
    required this.view,
    required this.open,
    required this.onToggle,
  });

  final PeriodSummary period;
  final HistoryView view;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final p = period;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final canOpen = !p.isEmpty;
    final isOpen = open && canOpen;
    final emptyLabel = view == HistoryView.daily ? 'Rest day' : 'No workouts';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(
          color: p.isCurrent
              ? AppColors.accent.withValues(alpha: 0.45)
              : const Color(0xFFE4EBF5),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: canOpen ? onToggle : null,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.title, style: textTheme.titleMedium),
                        if (p.subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(p.subtitle!, style: textTheme.bodyMedium),
                        ],
                        if (!p.isEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 14,
                            runSpacing: 6,
                            children: [
                              _MiniStat(
                                icon: Icons.fitness_center_rounded,
                                text:
                                    '${p.sessionCount} ${p.sessionCount == 1 ? 'session' : 'sessions'}',
                              ),
                              _MiniStat(
                                icon: Icons.timer_outlined,
                                text: '${p.totalDuration.inMinutes} min',
                              ),
                              _MiniStat(
                                icon: Icons.verified_outlined,
                                text: '${p.avgForm.round()}% form',
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  if (p.isEmpty)
                    Text(
                      emptyLabel,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface.withValues(alpha: 0.45),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('${p.reps}', style: textTheme.headlineMedium),
                        Text('reps', style: textTheme.labelSmall),
                        const SizedBox(height: 4),
                        Icon(
                          isOpen
                              ? Icons.expand_less_rounded
                              : Icons.expand_more_rounded,
                          color: scheme.onSurface.withValues(alpha: 0.45),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (isOpen) _details(context, p),
        ],
      ),
    );
  }

  Widget _details(BuildContext context, PeriodSummary p) {
    if (view == HistoryView.daily) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        child: Column(
          children: [
            for (final s in p.sessions)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SessionTile(session: s),
              ),
          ],
        ),
      );
    }

    final today = DateTime.now();
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          Divider(height: 1, color: scheme.outline.withValues(alpha: 0.5)),
          for (final d in dayTotals(p.sessions))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      formatDayLabel(d.day, today),
                      style: textTheme.bodyLarge,
                    ),
                  ),
                  Text('${d.reps} reps', style: textTheme.titleMedium),
                  const SizedBox(width: 10),
                  Text('${d.sessions}×', style: textTheme.labelSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: AppColors.accent),
        const SizedBox(width: 5),
        Text(text, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.show_chart_rounded,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.35),
            ),
            const SizedBox(height: 16),
            Text(
              'No workouts yet',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Finish a session and tap Save & Continue to see your progress here.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Couldn’t load your history.',
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
