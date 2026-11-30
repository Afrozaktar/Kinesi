import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/match_session.dart';
import '../providers/auth_provider.dart';
import '../providers/match_provider.dart';
import '../providers/match_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/user_avatar.dart';

/// Waiting room before a multiplayer match; routes forward when status changes.
class MatchLobbyScreen extends ConsumerWidget {
  const MatchLobbyScreen({super.key, required this.matchId});

  final String matchId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(authProvider)?.uid;
    final async = ref.watch(matchStreamProvider(matchId));

    // Server-driven navigation: lobby → play or results without a manual refresh.
    ref.listen(matchStreamProvider(matchId), (prev, next) {
      final match = next.valueOrNull;
      if (match == null || uid == null) return;
      if (match.status == MatchStatus.live) {
        context.go('/match/$matchId/play');
      }
      if (match.status == MatchStatus.finished) {
        context.go('/match/$matchId/results');
      }
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Match lobby')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load match.\n$e')),
        data: (match) {
          if (match == null || uid == null) {
            return const Center(child: Text('This match no longer exists.'));
          }
          final me = match.player(uid);
          final opponent = match.opponentOf(uid);
          final waiting = match.status == MatchStatus.invited;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            child: Column(
              children: [
                Text(
                  match.exerciseName,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  waiting
                      ? 'Waiting for your friend to accept. They can join later if they are offline.'
                      : 'Both of you use your own camera. Only valid form counts.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 28),
                Row(
                  children: [
                    Expanded(child: _PlayerCard(player: me, label: 'You')),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Text('VS'),
                    ),
                    Expanded(
                      child: _PlayerCard(
                        player: opponent,
                        label: opponent?.isConnectedNow == true
                            ? 'Online'
                            : 'Invite pending',
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                if (waiting && uid == match.hostId)
                  OutlinedButton(
                    onPressed: () async {
                      await matchService.cancelInvite(
                        matchId: matchId,
                        hostId: match.hostId,
                        guestId: match.guestId,
                      );
                      if (context.mounted) context.go('/friends');
                    },
                    child: const Text('Cancel invitation'),
                  )
                else if (!waiting)
                  FilledButton(
                    onPressed: () => matchService.setReady(
                      matchId: matchId,
                      uid: uid,
                      ready: !(me?.ready ?? false),
                    ),
                    child: Text(
                      me?.ready == true
                          ? 'Waiting for opponent…'
                          : 'I am ready',
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({required this.player, required this.label});

  final MatchPlayer? player;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radius),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          UserAvatar(
            radius: 32,
            initials: player?.initials ?? '?',
            photoUrl: player?.photoUrl,
            photoBase64: player?.photoBase64,
            avatarColorHex: player?.avatarColor,
          ),
          const SizedBox(height: 10),
          Text(
            player?.displayName ?? 'Waiting…',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            player?.ready == true ? 'Ready' : label,
            style: TextStyle(
              color: player?.ready == true ? AppColors.success : null,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
