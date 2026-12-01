import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../models/friend.dart';
import '../models/therapy_conditions.dart';
import '../models/user_profile.dart';
import '../providers/auth_provider.dart';
import '../providers/care_provider.dart'; // careServiceProvider
import '../providers/dummy_data.dart';
import '../providers/match_service.dart';
import '../providers/social_provider.dart';
import '../providers/social_service.dart';
import '../providers/user_profile_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../widgets/gamept_brand.dart';
import '../widgets/user_avatar.dart';

const _groupColors = [
  AppColors.avatarYellow,
  AppColors.avatarPeach,
  AppColors.avatarBlue,
  AppColors.avatarTeal,
  AppColors.avatarPurple,
];

/// Community tab: friends, search, invite codes, groups, and live match invites.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _search = TextEditingController();
  final _code = TextEditingController();
  String _query = '';
  List<UserProfile> _results = const [];
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _shareInvite(UserProfile me) async {
    final condition = me.conditionTags.isNotEmpty
        ? me.conditionTags.first
        : 'physiotherapy recovery';
    final text = 'Hey! I\'m doing $condition exercises on Kinesi. '
        'Join me for real-time multiplayer workouts and track our progress!\n\n'
        'Connect with me using my Athlete Code: ${me.uid}\n'
        '(In Kinesi, open Forum and use Connect via Code)';
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'Join me for workouts on Kinesi!',
      ),
    );
  }

  Future<void> _connectWithCode(String code) async {
    final myUid = ref.read(authProvider)?.uid;
    if (myUid == null) return;
    final trimmed = code.trim();
    if (trimmed.isEmpty) return;

    setState(() => _searching = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final user = await socialService.findUserByCodeOrUid(trimmed);
      if (!mounted) return;
      if (user == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No athlete found matching that code or handle.'),
          ),
        );
        return;
      }
      if (user.uid == myUid) {
        messenger.showSnackBar(
          const SnackBar(content: Text('That is your own Athlete Code!')),
        );
        return;
      }
      final me = ref.read(userProfileProvider).valueOrNull;
      if (me != null) {
        await socialService.sendFriendRequest(from: me, toUid: user.uid);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Friend request sent to ${user.effectiveDisplayName}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _runPeopleSearch(String query) async {
    final uid = ref.read(authProvider)?.uid;
    if (uid == null) return;
    setState(() => _searching = true);
    try {
      final found = await socialService.searchUsers(
        query: query,
        currentUid: uid,
      );
      if (mounted) setState(() => _results = found);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _challenge(Friend friend) async {
    final host = ref.read(userProfileProvider).valueOrNull;
    if (host == null) return;

    // PDF §10: both players need the same doctor-assigned exercise.
    final shared = await ref
        .read(careServiceProvider)
        .sharedAssignedExerciseIds(host.uid, friend.uid);
    final catalog = ref.read(exercisesProvider);
    final allowed = catalog
        .where((e) => e.available && shared.contains(e.id))
        .toList(growable: false);
    // Demo fallback: if neither has assignments yet, allow full catalog.
    final choices = allowed.isNotEmpty
        ? allowed
        : catalog.where((e) => e.available).toList(growable: false);

    if (!mounted) return;
    final exercise = await showModalBottomSheet<({String id, String name})>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.lightSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.75,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const GameptSectionLabel('NEW CHALLENGE'),
                  const SizedBox(height: 6),
                  Text(
                    'Challenge ${friend.displayName}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.navy,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    allowed.isNotEmpty
                        ? 'Only exercises assigned to both of you.'
                        : friend.isOnline
                            ? 'Online now — they can join immediately.'
                            : 'Offline — they can accept this invite later.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.lightMuted,
                        ),
                  ),
                  const SizedBox(height: 16),
                  if (choices.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.lightSurfaceAlt,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text(
                        'No shared assigned exercises yet. Ask your doctor to assign the same exercise to both of you.',
                        style: TextStyle(color: AppColors.lightMuted),
                      ),
                    )
                  else
                    for (final e in choices)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: AppColors.lightSurfaceAlt,
                          borderRadius: BorderRadius.circular(14),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            leading: Icon(e.icon, color: AppColors.accentDeep),
                            title: Text(
                              e.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.navy,
                              ),
                            ),
                            subtitle: e.subtitle == null || e.subtitle!.isEmpty
                                ? null
                                : Text(e.subtitle!),
                            trailing: const Icon(
                              Icons.chevron_right_rounded,
                              color: AppColors.lightMuted,
                            ),
                            onTap: () => Navigator.pop(
                              context,
                              (id: e.id, name: e.name),
                            ),
                          ),
                        ),
                      ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.lightMuted,
                            side: BorderSide.none,
                            backgroundColor: AppColors.lightSurfaceAlt,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: null,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.navy,
                            disabledBackgroundColor: AppColors.navy.withValues(
                              alpha: 0.35,
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Pick an exercise'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (exercise == null || !mounted) return;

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
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send the invitation.')),
      );
    }
  }

  void _openAddSheet() {
    final me = ref.read(userProfileProvider).valueOrNull;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
            top: 8,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Connect',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (q) {
                  Navigator.pop(context);
                  _runPeopleSearch(q);
                },
                decoration: const InputDecoration(
                  labelText: 'Search people by name',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _code,
                decoration: const InputDecoration(
                  labelText: 'Athlete code',
                  prefixIcon: Icon(Icons.qr_code_rounded),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  final code = _code.text;
                  Navigator.pop(context);
                  _connectWithCode(code);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.navy,
                ),
                child: const Text('Connect via code'),
              ),
              TextButton(
                onPressed: me == null
                    ? null
                    : () {
                        Navigator.pop(context);
                        _shareInvite(me);
                      },
                child: const Text('Invite friends'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _openInbox() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        return Consumer(
          builder: (context, ref, _) {
            final friends =
                ref.watch(friendsProvider).valueOrNull ?? const [];
            final requests =
                ref.watch(incomingRequestsProvider).valueOrNull ?? const [];
            final invites =
                ref.watch(matchInvitesProvider).valueOrNull ?? const [];
            final auth = ref.watch(authProvider);

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.7,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (context, scroll) {
                return ListView(
                  controller: scroll,
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  children: [
                    Text(
                      'Inbox',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 12),
                    if (invites.isNotEmpty) ...[
                      Text('Match invitations',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final invite in invites)
                        _MatchInviteCard(
                          data: Map<String, dynamic>.from(
                            invite.data() as Map,
                          ),
                        ),
                      const SizedBox(height: 16),
                    ],
                    Text('Friend requests',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (requests.isEmpty)
                      const Text('No pending requests')
                    else
                      for (final req in requests)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(
                            radius: 20,
                            initials: req.initials,
                            photoUrl: req.fromPhotoUrl,
                            photoBase64: req.fromPhotoBase64,
                            avatarColorHex: req.fromAvatarColor,
                          ),
                          title: Text(req.fromName),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () async {
                                  final uid = auth?.uid;
                                  if (uid == null) return;
                                  final messenger =
                                      ScaffoldMessenger.of(this.context);
                                  try {
                                    await socialService.declineFriendRequest(
                                      fromUid: req.fromUid,
                                      toUid: uid,
                                    );
                                  } catch (e) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not decline request: $e',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(Icons.close_rounded),
                              ),
                              IconButton(
                                onPressed: () async {
                                  final me =
                                      ref.read(userProfileProvider).valueOrNull;
                                  if (me == null) return;
                                  final messenger =
                                      ScaffoldMessenger.of(this.context);
                                  try {
                                    await socialService.acceptFriendRequest(
                                      me: me,
                                      request: req,
                                    );
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'You are now friends with ${req.fromName}',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Could not accept request: $e',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: const Icon(
                                  Icons.check_rounded,
                                  color: AppColors.success,
                                ),
                              ),
                            ],
                          ),
                        ),
                    const SizedBox(height: 16),
                    Text('Friends',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (friends.isEmpty)
                      const Text('No friends yet')
                    else
                      for (final friend in friends)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: UserAvatar(
                            radius: 20,
                            initials: friend.initials,
                            photoUrl: friend.photoUrl,
                            photoBase64: friend.photoBase64,
                            avatarColorHex: friend.avatarColor,
                          ),
                          title: Text(friend.displayName),
                          subtitle: Text(
                            friend.conditionTags.isEmpty
                                ? '${friend.totalPoints} pts'
                                : friend.conditionTags.first,
                          ),
                          trailing: TextButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _challenge(friend);
                            },
                            child: const Text('Compete'),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            context.push('/user/${friend.uid}');
                          },
                        ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isGuest = auth?.isAnonymous ?? true;
    final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
    final requests = ref.watch(incomingRequestsProvider).valueOrNull ?? const [];
    final invites = ref.watch(matchInvitesProvider).valueOrNull ?? const [];
    final friendIds = {for (final f in friends) f.uid};
    final outgoing = ref.watch(outgoingRequestIdsProvider).valueOrNull ?? {};
    final notifyCount = requests.length + invites.length;

    final groups = kTherapyConditions
        .where((tag) =>
            _query.trim().isEmpty ||
            tag.toLowerCase().contains(_query.trim().toLowerCase()))
        .toList(growable: false);
    final doctorGroups =
        ref.watch(myInjuryGroupsProvider).valueOrNull ?? const [];

    if (isGuest) {
      return const Scaffold(
        backgroundColor: AppColors.lightBg,
        body: _GuestGate(),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.lightBg,
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddSheet,
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.navy,
        elevation: 2,
        child: const Icon(Icons.add_rounded),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
          children: [
            GameptTopBar(
              onBell: _openInbox,
              showBellDot: notifyCount > 0,
            ),
            const SizedBox(height: 12),
            const GameptSectionLabel('Your forum'),
            const SizedBox(height: 8),
            const Text(
              'Find your people',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 28,
                height: 1.15,
                color: AppColors.navy,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              onChanged: (v) => setState(() => _query = v),
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                hintText: 'Search forums',
                hintStyle: TextStyle(
                  color: AppColors.lightMuted.withValues(alpha: 0.85),
                  fontWeight: FontWeight.w500,
                ),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.lightMuted,
                ),
                filled: true,
                fillColor: AppColors.lightSurfaceAlt,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                'People',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
              ),
              const SizedBox(height: 8),
              for (final profile in _results)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    tileColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    leading: UserAvatar(
                      radius: 22,
                      initials: profile.initials,
                      photoUrl: profile.photoUrl,
                      photoBase64: profile.customPhotoBase64,
                      avatarColorHex: profile.avatarColor,
                    ),
                    title: Text(profile.effectiveDisplayName),
                    subtitle: Text(
                      profile.conditionTags.isEmpty
                          ? '${profile.totalPoints} pts'
                          : profile.conditionTags.first,
                    ),
                    trailing: friendIds.contains(profile.uid)
                        ? const Text('Friends')
                        : outgoing.contains(profile.uid)
                            ? TextButton(
                                onPressed: () {
                                  final uid = auth?.uid;
                                  if (uid == null) return;
                                  socialService.cancelFriendRequest(
                                    fromUid: uid,
                                    toUid: profile.uid,
                                  );
                                },
                                child: const Text('Cancel'),
                              )
                            : FilledButton(
                                onPressed: () async {
                                  final me =
                                      ref.read(userProfileProvider).valueOrNull;
                                  if (me == null) return;
                                  await socialService.sendFriendRequest(
                                    from: me,
                                    toUid: profile.uid,
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.accent,
                                  foregroundColor: AppColors.navy,
                                  minimumSize: const Size(64, 34),
                                ),
                                child: const Text('Add'),
                              ),
                    onTap: () => context.push('/user/${profile.uid}'),
                  ),
                ),
            ],
            if (doctorGroups.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'From your doctor',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
              ),
              const SizedBox(height: 12),
              for (final g in doctorGroups)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _GroupCard(
                    tag: '${g.name} · ${g.injuryTag}',
                    color: AppColors.avatarBlue,
                    memberHint: g.memberCount,
                    onTap: () => context.push(
                      '/community/${Uri.encodeComponent(g.injuryTag)}',
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Text(
                  'Active groups',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                      ),
                ),
                const Spacer(),
                Text(
                  '${groups.length} groups',
                  style: const TextStyle(
                    color: AppColors.accentDeep,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < groups.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _GroupCard(
                  tag: groups[i],
                  color: _groupColors[i % _groupColors.length],
                  memberHint: friends
                      .where((f) => f.conditionTags.contains(groups[i]))
                      .length,
                  onTap: () => context.push(
                    '/community/${Uri.encodeComponent(groups[i])}',
                  ),
                ),
              ),
            if (friends.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Your friends',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                    ),
              ),
              const SizedBox(height: 10),
              for (final friend in friends.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _FriendRow(
                    friend: friend,
                    onOpen: () => context.push('/user/${friend.uid}'),
                    onChallenge: () => _challenge(friend),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.navy.withValues(alpha: 0.22),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.navy,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Small steps, shared',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 17,
                            letterSpacing: -0.2,
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Every recovery looks different. You don’t have to do it alone.',
                          style: TextStyle(
                            color: Color(0xFFB8C0CC),
                            fontSize: 14,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_searching)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
          ],
        ),
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.tag,
    required this.color,
    required this.memberHint,
    required this.onTap,
  });

  final String tag;
  final Color color;
  final int memberHint;
  final VoidCallback onTap;

  String get _initials {
    final parts =
        tag.split(RegExp(r'[\s/]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length.clamp(1, 2)).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      shadowColor: Colors.black12,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initials,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tag,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      memberHint > 0
                          ? '$memberHint friends here'
                          : 'Find people with this focus',
                      style: const TextStyle(
                        color: AppColors.lightMuted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: AppColors.lightBorder,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FriendRow extends StatelessWidget {
  const _FriendRow({
    required this.friend,
    required this.onOpen,
    required this.onChallenge,
  });

  final Friend friend;
  final VoidCallback onOpen;
  final VoidCallback onChallenge;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.lightSurface,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              UserAvatar(
                radius: 24,
                initials: friend.initials,
                photoUrl: friend.photoUrl,
                photoBase64: friend.photoBase64,
                avatarColorHex: friend.avatarColor,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      friend.displayName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: AppColors.navy,
                      ),
                    ),
                    TextButton(
                      onPressed: onChallenge,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: AppColors.accentDeep,
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 13,
                        ),
                      ),
                      child: const Text('Compete'),
                    ),
                  ],
                ),
              ),
              _FriendStatusPill(friend: friend),
            ],
          ),
        ),
      ),
    );
  }
}

class _FriendStatusPill extends StatelessWidget {
  const _FriendStatusPill({required this.friend});

  final Friend friend;

  @override
  Widget build(BuildContext context) {
    final online = friend.isOnline;
    final background = online
        ? AppColors.success.withValues(alpha: 0.18)
        : AppColors.lightSurfaceAlt;
    final foreground = online ? AppColors.success : AppColors.lightMuted;
    final label = online ? 'Online' : '${friend.totalPoints} pts';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: online
            ? Border.all(color: AppColors.success.withValues(alpha: 0.35))
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _MatchInviteCard extends ConsumerWidget {
  const _MatchInviteCard({required this.data});

  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matchId = data['matchId'] as String? ?? '';
    final hostName = data['hostName'] as String? ?? 'A friend';
    final exercise = data['exerciseName'] as String? ?? 'Workout';
    final uid = ref.watch(authProvider)?.uid;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accent.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(AppTheme.radiusSm),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$hostName invited you to $exercise',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: uid == null
                      ? null
                      : () => matchService.declineInvite(
                            matchId: matchId,
                            guestId: uid,
                          ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: uid == null
                      ? null
                      : () async {
                          try {
                            await matchService.acceptInvite(
                              matchId: matchId,
                              guestId: uid,
                            );
                            if (context.mounted) {
                              context.push('/match/$matchId');
                            }
                          } on MatchBusyException catch (e) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(e.message)),
                              );
                            }
                          }
                        },
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuestGate extends StatelessWidget {
  const _GuestGate();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.group_outlined,
              size: 48,
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.35),
            ),
            const SizedBox(height: 16),
            Text(
              'Create an account to join Forum',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Link Google or register with email on your profile so your friends and matches stay saved.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.go('/profile'),
              child: const Text('Go to profile'),
            ),
          ],
        ),
      ),
    );
  }
}
