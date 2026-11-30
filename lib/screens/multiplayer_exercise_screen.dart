import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/match_session.dart';
import '../pose/exercise_counter.dart';
import '../pose/exercise_factory.dart';
import '../pose/keraal_tracker.dart';
import '../providers/auth_provider.dart';
import '../providers/match_provider.dart';
import '../providers/match_service.dart';
import '../social/match_scoring.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/exercise_camera_view.dart';
import '../widgets/user_avatar.dart';

/// Same pose pipeline as the solo [ExerciseScreen], with live score sync.
class MultiplayerExerciseScreen extends ConsumerStatefulWidget {
  const MultiplayerExerciseScreen({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<MultiplayerExerciseScreen> createState() =>
      _MultiplayerExerciseScreenState();
}

class _MultiplayerExerciseScreenState
    extends ConsumerState<MultiplayerExerciseScreen> {
  static const int _countdownSeconds = 3;

  Timer? _countdownTimer;
  Timer? _clock;
  Timer? _heartbeat;
  late ExerciseCounter _counter;

  int _countdown = _countdownSeconds;
  bool _started = false;
  bool _paused = false;
  bool _done = false;
  bool _wired = false;
  int _reps = 0;
  Duration _elapsed = Duration.zero;
  bool _formOk = true;
  String _formMessage = 'Get into position';
  DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    WakelockPlus.enable();
    // Pre-start countdown; periodic heartbeat so the match is not dropped server-side.
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_countdown > 1) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
        _begin();
      }
    });
    _heartbeat = Timer.periodic(const Duration(seconds: 8), (_) {
      final uid = ref.read(authProvider)?.uid;
      if (uid == null || _done) return;
      unawaited(
        matchService.heartbeat(matchId: widget.matchId, uid: uid),
      );
    });
  }

  /// Counter is created on first frame once the match stream exposes [exerciseId].
  void _wireCounter(String exerciseId) {
    if (_wired) return;
    _counter = createExerciseCounter(exerciseId);
    _wired = true;
    final c = _counter;
    if (c is KeraalTracker) {
      unawaited(c.ensureReady());
    }
  }

  void _begin() {
    if (_wired) _counter.reset();
    setState(() {
      _started = true;
      _reps = 0;
    });
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _paused || _done) return;
      setState(() => _elapsed += const Duration(seconds: 1));
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _clock?.cancel();
    _heartbeat?.cancel();
    if (_wired) {
      final c = _counter;
      if (c is KeraalTracker) c.dispose();
    }
    WakelockPlus.disable();
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
    super.dispose();
  }

  void _onPose(Pose? pose) {
    if (!mounted || !_started || _paused || _done || !_wired) return;
    final update = _counter.update(pose);
    var changed = false;
    if (update.repCounted) {
      _reps += 1;
      changed = true;
    }
    if (_formOk != update.formOk || _formMessage != update.message) {
      _formOk = update.formOk;
      _formMessage = update.message;
      changed = true;
    }
    if (changed) setState(() {});
    _syncIfNeeded(force: update.repCounted);
  }

  /// Pushes local reps/form to Firestore; throttled unless a rep just registered.
  void _syncIfNeeded({bool force = false}) {
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSync) < const Duration(milliseconds: 450)) {
      return;
    }
    _lastSync = now;
    unawaited(
      matchService.syncLiveScore(
        matchId: widget.matchId,
        uid: uid,
        reps: _reps,
        points: pointsForValidReps(_reps),
        formOk: _formOk,
        formMessage: _formMessage,
        accuracy: _wired ? _counter.accuracy : 0,
      ),
    );
  }

  Future<void> _end() async {
    if (_done) return;
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) return;
    setState(() => _done = true);
    await matchService.markDone(
      matchId: widget.matchId,
      uid: uid,
      reps: _reps,
      points: pointsForValidReps(_reps),
      accuracy: _wired ? _counter.accuracy : 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authProvider)?.uid;
    final match = ref.watch(matchStreamProvider(widget.matchId)).valueOrNull;

    ref.listen(matchStreamProvider(widget.matchId), (prev, next) {
      final value = next.valueOrNull;
      if (value?.status == MatchStatus.finished && mounted) {
        context.go('/match/${widget.matchId}/results');
      }
    });

    if (match != null) _wireCounter(match.exerciseId);
    final opponent = uid == null ? null : match?.opponentOf(uid);
    final m = _elapsed.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = _elapsed.inSeconds.remainder(60).toString().padLeft(2, '0');

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: ExerciseCameraView(
              onPose: _onPose,
              skeletonColor: _formOk ? AppColors.success : AppColors.warning,
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              child: Column(
                children: [
                  if (opponent != null)
                    _OpponentBar(player: opponent, youReps: _reps),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _HudChip(icon: Icons.timer_outlined, label: '$m:$s'),
                      const SizedBox(width: 8),
                      if (_started && !_done)
                        _PauseButton(
                          paused: _paused,
                          onTap: () => setState(() => _paused = !_paused),
                        ),
                      const Spacer(),
                      _FormBadge(ok: _formOk, label: _formMessage),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    '$_reps',
                    style: Theme.of(context).textTheme.displayLarge?.copyWith(
                          color: Colors.white.withValues(
                            alpha: _paused || _done ? 0.45 : 1,
                          ),
                          fontSize: 84,
                          shadows: const [
                            Shadow(blurRadius: 18, color: Colors.black54),
                          ],
                        ),
                  ),
                  Text(
                    _done
                        ? 'WAITING'
                        : (_paused ? 'PAUSED' : 'YOUR REPS'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white70,
                          letterSpacing: 3,
                        ),
                  ),
                  Text(
                    '${pointsForValidReps(_reps)} pts',
                    style: const TextStyle(
                      color: AppColors.gold,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                  const Spacer(),
                  if (_done)
                    Text(
                      opponent?.done == true
                          ? 'Comparing scores…'
                          : 'Waiting for ${opponent?.displayName ?? 'your friend'} to finish',
                      style: const TextStyle(color: Colors.white70),
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _end,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE53935),
                          minimumSize: const Size.fromHeight(54),
                        ),
                        child: const Text('End match'),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!_started)
            const Positioned.fill(
              child: IgnorePointer(
                child: _CountdownOverlay(),
              ),
            ),
        ],
      ),
    );
  }
}

class _OpponentBar extends StatelessWidget {
  const _OpponentBar({required this.player, required this.youReps});

  final MatchPlayer player;
  final int youReps;

  @override
  Widget build(BuildContext context) {
    final leading = player.points >= pointsForValidReps(youReps);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(
          color: leading
              ? AppColors.warning.withValues(alpha: 0.7)
              : AppColors.success.withValues(alpha: 0.55),
        ),
      ),
      child: Row(
        children: [
          UserAvatar(
            radius: 18,
            fontSize: 12,
            initials: player.initials,
            photoUrl: player.photoUrl,
            photoBase64: player.photoBase64,
            avatarColorHex: player.avatarColor,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  player.isConnectedNow
                      ? (player.formOk ? 'Good form' : player.formMessage)
                      : 'Reconnecting…',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: player.formOk ? AppColors.success : AppColors.warning,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${player.reps}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                '${player.points} pts',
                style: const TextStyle(color: AppColors.gold, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.paused, required this.onTap});

  final bool paused;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusSm),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(AppTheme.radiusSm),
          border: Border.all(color: Colors.white12),
        ),
        child: Icon(
          paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          size: 18,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _HudChip extends StatelessWidget {
  const _HudChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _FormBadge extends StatelessWidget {
  const _FormBadge({required this.ok, required this.label});

  final bool ok;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.success : AppColors.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.8)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.warning_amber_rounded,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountdownOverlay extends StatelessWidget {
  const _CountdownOverlay();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0x80000000),
      child: Center(
        child: Text(
          'Same exercise. Your camera. Honest reps.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white70,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
