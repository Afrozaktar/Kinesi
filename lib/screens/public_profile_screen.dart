import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/workout_session.dart';
import '../providers/auth_provider.dart';
import '../providers/social_provider.dart';
import '../providers/social_service.dart';
import '../providers/user_profile_provider.dart';
import '../widgets/session_tile.dart';
import '../widgets/stat_chip.dart';
import '../widgets/user_avatar.dart';

/// Another user's public card, recent sessions, and friend-request actions.
class PublicProfileScreen extends ConsumerWidget {
  const PublicProfileScreen({super.key, required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(publicProfileProvider(uid));
    final me = ref.watch(authProvider)?.uid;
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final outgoing = ref.watch(outgoingRequestIdsProvider).valueOrNull ?? {};
    final isFriend = friends.any((f) => f.uid == uid);
    final isSelf = me == uid;

    return Scaffold(
      appBar: AppBar(title: const Text('Athlete')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Could not load profile.\n$e')),
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('This account was not found.'));
          }
          final locked = !profile.profilePublic && !isFriend && !isSelf;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Center(
                child: UserAvatar(
                  radius: 44,
                  fontSize: 28,
                  initials: profile.initials,
                  photoUrl: profile.photoUrl,
                  photoBase64: profile.customPhotoBase64,
                  avatarColorHex: profile.avatarColor,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                profile.effectiveDisplayName,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (profile.conditionTags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final tag in profile.conditionTags) Chip(label: Text(tag)),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              if (locked)
                Text(
                  'This profile is private. Send a friend request to compare progress.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                )
              else ...[
                Row(
                  children: [
                    StatChip(
                      label: 'Points',
                      value: '${profile.totalPoints}',
                      icon: Icons.stars_rounded,
                    ),
                    const SizedBox(width: 10),
                    StatChip(
                      label: 'Sessions',
                      value: '${profile.workoutsCount}',
                      icon: Icons.fitness_center_rounded,
                    ),
                    const SizedBox(width: 10),
                    StatChip(
                      label: 'Reps',
                      value: '${profile.totalReps}',
                      icon: Icons.repeat_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    StatChip(
                      label: 'Wins',
                      value: '${profile.wins}',
                      icon: Icons.emoji_events_rounded,
                    ),
                    const SizedBox(width: 10),
                    StatChip(
                      label: 'Losses',
                      value: '${profile.losses}',
                      icon: Icons.trending_down_rounded,
                    ),
                    const SizedBox(width: 10),
                    StatChip(
                      label: 'Ties',
                      value: '${profile.ties}',
                      icon: Icons.handshake_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Recent sessions',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                _History(uid: uid),
              ],
              if (!isSelf) ...[
                const SizedBox(height: 24),
                if (isFriend)
                  OutlinedButton(
                    onPressed: me == null
                        ? null
                        : () => socialService.removeFriend(
                              uid: me,
                              friendUid: uid,
                            ),
                    child: const Text('Remove friend'),
                  )
                else if (outgoing.contains(uid))
                  OutlinedButton(
                    onPressed: me == null
                        ? null
                        : () => socialService.cancelFriendRequest(
                              fromUid: me,
                              toUid: uid,
                            ),
                    child: const Text('Cancel request'),
                  )
                else
                  FilledButton(
                    onPressed: () {
                      final meProfile =
                          ref.read(userProfileProvider).valueOrNull;
                      if (meProfile == null) return;
                      socialService.sendFriendRequest(
                        from: meProfile,
                        toUid: uid,
                      );
                    },
                    child: const Text('Add friend'),
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _History extends ConsumerWidget {
  const _History({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(publicSessionsProvider(uid));
    return async.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => const Text('History is hidden or unavailable.'),
      data: (rows) {
        if (rows.isEmpty) {
          return Text(
            'No sessions yet.',
            style: Theme.of(context).textTheme.bodyMedium,
          );
        }
        return Column(
          children: [
            for (final row in rows.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SessionTile(
                  session: WorkoutSession.fromMap({
                    ...row,
                    'id': row['id'],
                  }),
                ),
              ),
          ],
        );
      },
    );
  }
}
