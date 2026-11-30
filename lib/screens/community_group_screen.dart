import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../models/friend.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/dummy_data.dart';
import '../providers/match_service.dart';
import '../providers/social_provider.dart';
import '../providers/social_service.dart';
import '../providers/user_profile_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/user_avatar.dart';

/// Lime accent used only on Community screens (matches the mockup).
const Color _kCommunityLime = Color(0xFFC6E04A);
const Color _kCommunityNavy = Color(0xFF1B2A4A);

/// Athletes sharing a condition tag: members, feed, and head-to-head challenges.
class CommunityGroupScreen extends ConsumerStatefulWidget {
  const CommunityGroupScreen({super.key, required this.tag});

  final String tag;

  @override
  ConsumerState<CommunityGroupScreen> createState() =>
      _CommunityGroupScreenState();
}

class _CommunityGroupScreenState extends ConsumerState<CommunityGroupScreen> {
  int _tab = 0;
  bool _loading = true;
  List<UserProfile> _members = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
  }

  /// Fetches profiles with the same condition tag (excluding the signed-in user).
  Future<void> _load() async {
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    try {
      final found = await socialService.discoverByCondition(
        tag: widget.tag,
        currentUid: uid,
      );
      if (mounted) setState(() => _members = found);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _initials {
    final parts = widget.tag
        .split(RegExp(r'[\s/]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(userProfileProvider).valueOrNull;
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final outgoing = ref.watch(outgoingRequestIdsProvider).valueOrNull ?? {};
    final friendIds = {for (final f in friends) f.uid};
    final joined = me?.conditionTags.contains(widget.tag) ?? false;
    final friendsInGroup = friends
        .where((f) => f.conditionTags.contains(widget.tag))
        .toList(growable: false);

    final feed = switch (_tab) {
      1 => _members, // Newest = discovery results
      2 => <UserProfile>[], // Saved handled separately as friends
      _ => _members, // Popular
    };

    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButton: FloatingActionButton(
        backgroundColor: _kCommunityLime,
        foregroundColor: _kCommunityNavy,
        onPressed: () => _showAddSheet(friends),
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => context.pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  const Expanded(
                    child: Text(
                      'Gamified Fit',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: _kCommunityNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0B3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        color: _kCommunityNavy,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'COMMUNITY',
                          style: TextStyle(
                            letterSpacing: 1.1,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF9AA3B2),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.tag,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            color: _kCommunityNavy,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_members.length + friendsInGroup.length} people · '
                          '${friendsInGroup.length} friends here',
                          style: const TextStyle(
                            color: Color(0xFF7B879C),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    onPressed: me == null
                        ? null
                        : () async {
                            final tags = {...me.conditionTags};
                            if (joined) {
                              tags.remove(widget.tag);
                            } else {
                              tags.add(widget.tag);
                            }
                            await socialService.updateConditions(
                              uid: me.uid,
                              tags: tags.toList(),
                            );
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: _kCommunityLime,
                      foregroundColor: _kCommunityNavy,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      minimumSize: const Size(0, 40),
                    ),
                    child: Text(joined ? 'Joined ✓' : 'Join'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  for (final entry in const [
                    (0, 'Popular'),
                    (1, 'Newest'),
                    (2, 'Friends'),
                  ])
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => _tab = entry.$1),
                        child: Column(
                          children: [
                            Text(
                              entry.$2,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: _tab == entry.$1
                                    ? _kCommunityNavy
                                    : const Color(0xFF9AA3B2),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 3,
                              decoration: BoxDecoration(
                                color: _tab == entry.$1
                                    ? _kCommunityLime
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _tab == 2
                      ? _FriendsFeed(
                          friends: friendsInGroup,
                          onOpen: (uid) => context.push('/user/$uid'),
                          onChallenge: _challenge,
                        )
                      : _PeopleFeed(
                          people: feed,
                          friendIds: friendIds,
                          outgoing: outgoing,
                          onOpen: (uid) => context.push('/user/$uid'),
                          onAdd: (profile) async {
                            final meProfile =
                                ref.read(userProfileProvider).valueOrNull;
                            if (meProfile == null) return;
                            await socialService.sendFriendRequest(
                              from: meProfile,
                              toUid: profile.uid,
                            );
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Friend request sent to ${profile.effectiveDisplayName}',
                                ),
                              ),
                            );
                          },
                          onCancel: (toUid) async {
                            final uid = ref.read(authProvider)?.uid;
                            if (uid == null) return;
                            await socialService.cancelFriendRequest(
                              fromUid: uid,
                              toUid: toUid,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddSheet(List<Friend> friends) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.person_search_rounded),
                title: const Text('Find people'),
                onTap: () {
                  Navigator.pop(context);
                  context.pop();
                },
              ),
              if (friends.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.sports_esports_rounded),
                  title: const Text('Challenge a friend'),
                  onTap: () {
                    Navigator.pop(context);
                    _challenge(friends.first);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _challenge(Friend friend) async {
    final exercise = await showModalBottomSheet<({String id, String name})>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final exercises = ref.read(exercisesProvider);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final e in exercises.where((ex) => ex.available))
                  ListTile(
                    leading: Icon(e.icon, color: AppColors.accent),
                    title: Text(e.name),
                    onTap: () =>
                        Navigator.pop(context, (id: e.id, name: e.name)),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (exercise == null || !mounted) return;
    final host = ref.read(userProfileProvider).valueOrNull;
    if (host == null) return;
    try {
      final matchId = await matchService.inviteFriend(
        host: host,
        guest: friend,
        exerciseId: exercise.id,
        exerciseName: exercise.name,
      );
      if (mounted) context.push('/match/$matchId');
    } on MatchBusyException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}

class _PeopleFeed extends StatelessWidget {
  const _PeopleFeed({
    required this.people,
    required this.friendIds,
    required this.outgoing,
    required this.onOpen,
    required this.onAdd,
    required this.onCancel,
  });

  final List<UserProfile> people;
  final Set<String> friendIds;
  final Set<String> outgoing;
  final ValueChanged<String> onOpen;
  final ValueChanged<UserProfile> onAdd;
  final ValueChanged<String> onCancel;

  @override
  Widget build(BuildContext context) {
    if (people.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'No one with this focus yet. Join the group so others can find you.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 88),
      itemCount: people.length,
      separatorBuilder: (_, __) => const Divider(height: 28),
      itemBuilder: (context, i) {
        final p = people[i];
        return InkWell(
          onTap: () => onOpen(p.uid),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  UserAvatar(
                    radius: 18,
                    initials: p.initials,
                    photoUrl: p.photoUrl,
                    photoBase64: p.customPhotoBase64,
                    avatarColorHex: p.avatarColor,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      p.effectiveDisplayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _kCommunityNavy,
                      ),
                    ),
                  ),
                  if (friendIds.contains(p.uid))
                    const Text(
                      'Friends',
                      style: TextStyle(
                        color: Color(0xFF7B879C),
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else if (outgoing.contains(p.uid))
                    TextButton(
                      onPressed: () => onCancel(p.uid),
                      child: const Text('Cancel'),
                    )
                  else
                    FilledButton(
                      onPressed: () => onAdd(p),
                      style: FilledButton.styleFrom(
                        backgroundColor: _kCommunityLime,
                        foregroundColor: _kCommunityNavy,
                        minimumSize: const Size(64, 34),
                      ),
                      child: const Text('Add'),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Training with ${p.conditionTags.isEmpty ? 'rehab focus' : p.conditionTags.first}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: _kCommunityNavy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${p.totalPoints} pts · ${p.workoutsCount} sessions · ${p.wins} wins',
                style: const TextStyle(color: Color(0xFF7B879C)),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FriendsFeed extends StatelessWidget {
  const _FriendsFeed({
    required this.friends,
    required this.onOpen,
    required this.onChallenge,
  });

  final List<Friend> friends;
  final ValueChanged<String> onOpen;
  final ValueChanged<Friend> onChallenge;

  @override
  Widget build(BuildContext context) {
    if (friends.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'None of your friends are in this group yet.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 88),
      itemCount: friends.length,
      separatorBuilder: (_, __) => const Divider(height: 28),
      itemBuilder: (context, i) {
        final f = friends[i];
        return Row(
          children: [
            GestureDetector(
              onTap: () => onOpen(f.uid),
              child: UserAvatar(
                radius: 22,
                initials: f.initials,
                photoUrl: f.photoUrl,
                photoBase64: f.photoBase64,
                avatarColorHex: f.avatarColor,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: () => onOpen(f.uid),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      f.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _kCommunityNavy,
                      ),
                    ),
                    Text(
                      '${f.totalPoints} pts · ${f.wins} wins',
                      style: const TextStyle(color: Color(0xFF7B879C)),
                    ),
                  ],
                ),
              ),
            ),
            FilledButton(
              onPressed: () => onChallenge(f),
              style: FilledButton.styleFrom(
                backgroundColor: _kCommunityLime,
                foregroundColor: _kCommunityNavy,
                minimumSize: const Size(88, 36),
              ),
              child: const Text('Compete'),
            ),
          ],
        );
      },
    );
  }
}
