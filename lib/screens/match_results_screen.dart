import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/friend.dart';
import '../models/match_session.dart';
import '../providers/auth_provider.dart';
import '../providers/match_provider.dart';
import '../providers/match_service.dart';
import '../providers/social_provider.dart';
import '../providers/user_profile_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/primary_button.dart';
import '../widgets/user_avatar.dart';

/// Post-match scores and rematch; writes finished results once per screen visit.
class MatchResultsScreen extends ConsumerStatefulWidget {
  const MatchResultsScreen({super.key, required this.matchId});

  final String matchId;

  @override
  ConsumerState<MatchResultsScreen> createState() => _MatchResultsScreenState();
}

class _MatchResultsScreenState extends ConsumerState<MatchResultsScreen> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authProvider)?.uid;
    final async = ref.watch(matchStreamProvider(widget.matchId));

    ref.listen(matchStreamProvider(widget.matchId), (prev, next) {
      _persistIfNeeded(next.valueOrNull);
    });

    return Scaffold(
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (match) {
            if (match != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _persistIfNeeded(match);
              });
            }
            if (match == null || uid == null) {
              return const Center(child: Text('Match not found.'));
            }
            final me = match.player(uid);
            final opponent = match.opponentOf(uid);
            final outcome = match.outcome;
            final isTie = outcome == 'tie';
            final won = outcome == uid;
            final title = isTie ? 'It’s a tie' : (won ? 'You win' : 'You placed 2nd');
            final friends = ref.watch(friendsProvider).valueOrNull ?? const [];

            return Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
              child: Column(
                children: [
                  const Spacer(),
                  Icon(
                    isTie
                        ? Icons.handshake_rounded
                        : Icons.emoji_events_rounded,
                    size: 64,
                    color: isTie ? AppColors.silver : AppColors.gold,
                  ),
                  const SizedBox(height: 12),
                  Text(title, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    match.exerciseName,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 28),
                  Row(
                    children: [
                      Expanded(
                        child: _ScoreCard(
                          player: me,
                          accent: won && !isTie,
                          caption: 'You',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _ScoreCard(
                          player: opponent,
                          accent: !won && !isTie,
                          caption: opponent?.displayName ?? 'Friend',
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  PrimaryButton(
                    label: 'Play again',
                    onPressed: () => _playAgain(match, friends),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => context.go('/friends'),
                    child: const Text('Invite another friend'),
                  ),
                  TextButton(
                    onPressed: () => context.go('/profile'),
                    child: const Text('Back to profile'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Called from the stream listener and initial data — idempotent via [_saved].
  void _persistIfNeeded(MatchSession? match) {
    final user = ref.read(authProvider)?.uid;
    if (_saved || match == null || user == null) return;
    if (match.status != MatchStatus.finished) return;
    _saved = true;
    matchService.persistResults(matchId: widget.matchId, uid: user);
  }

  Future<void> _playAgain(MatchSession match, List<Friend> friends) async {
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) return;
    final host = ref.read(userProfileProvider).valueOrNull;
    if (host == null) return;
    final opponentId = uid == match.hostId ? match.guestId : match.hostId;
    Friend? friend;
    for (final f in friends) {
      if (f.uid == opponentId) friend = f;
    }
    if (friend == null) {
      context.go('/friends');
      return;
    }
    try {
      final id = await matchService.inviteFriend(
        host: host,
        guest: friend,
        exerciseId: match.exerciseId,
        exerciseName: match.exerciseName,
      );
      if (mounted) context.go('/match/$id');
    } on MatchBusyException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({
    required this.player,
    required this.accent,
    required this.caption,
  });

  final MatchPlayer? player;
  final bool accent;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(
          color: accent
              ? AppColors.gold.withValues(alpha: 0.8)
              : scheme.outline.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        children: [
          UserAvatar(
            radius: 26,
            initials: player?.initials ?? '?',
            photoUrl: player?.photoUrl,
            photoBase64: player?.photoBase64,
            avatarColorHex: player?.avatarColor,
          ),
          const SizedBox(height: 8),
          Text(
            caption,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '${player?.points ?? 0}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          Text('points', style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 6),
          Text(
            '${player?.reps ?? 0} valid reps',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
