/// Riverpod streams for friends, requests, match invites, and social leaderboards.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/friend.dart';
import '../models/friend_request.dart';
import '../models/leaderboard_entry.dart';
import '../models/user_profile.dart';
import 'auth_provider.dart';
import 'social_service.dart';
import 'user_profile_provider.dart';

/// `users/{uid}/friends`, newest friendships first.
final friendsProvider = StreamProvider<List<Friend>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream<List<Friend>>.value(const []);
  }
  final user = ref.watch(authProvider);
  if (user == null) return Stream<List<Friend>>.value(const []);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('friends')
      .orderBy('addedAt', descending: true)
      .snapshots()
      .map(
        (snap) => snap.docs.map(Friend.fromFirestore).toList(growable: false),
      );
});

/// Pending friend requests addressed to the signed-in user.
final incomingRequestsProvider = StreamProvider<List<FriendRequest>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream<List<FriendRequest>>.value(const []);
  }
  final user = ref.watch(authProvider);
  if (user == null) return Stream<List<FriendRequest>>.value(const []);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('incomingRequests')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map(
        (snap) =>
            snap.docs.map(FriendRequest.fromFirestore).toList(growable: false),
      );
});

/// UIDs the current user has already sent a request to (outgoing doc ids).
final outgoingRequestIdsProvider = StreamProvider<Set<String>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream<Set<String>>.value(const {});
  }
  final user = ref.watch(authProvider);
  if (user == null) return Stream<Set<String>>.value(const {});

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('outgoingRequests')
      .snapshots()
      .map((snap) => snap.docs.map((d) => d.id).toSet());
});

/// Raw invite payloads under `users/{uid}/matchInvites` for the inbox UI.
final matchInvitesProvider =
    StreamProvider<List<QueryDocumentSnapshot<Map<String, dynamic>>>>((ref) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(const []);
  }
  final user = ref.watch(authProvider);
  if (user == null) return Stream.value(const []);

  return FirebaseFirestore.instance
      .collection('users')
      .doc(user.uid)
      .collection('matchInvites')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs);
});

/// Another user's public profile (respects Firestore rules / privacy flags).
final publicProfileProvider =
    FutureProvider.family<UserProfile?, String>((ref, uid) {
  return socialService.loadUser(uid);
});

/// Recent workouts visible on a public profile (cap 20).
final publicSessionsProvider =
    StreamProvider.family<List<Map<String, dynamic>>, String>((ref, uid) {
  if (Firebase.apps.isEmpty) {
    return Stream.value(const []);
  }
  return FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection('sessions')
      .orderBy('completedAt', descending: true)
      .limit(20)
      .snapshots()
      .map((snap) => snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
});

/// Friends (+ self) ranked by [UserProfile.totalPoints], not global rep totals.
final friendsLeaderboardProvider = Provider<List<LeaderboardEntry>>((ref) {
  final me = ref.watch(authProvider);
  final friends = ref.watch(friendsProvider).valueOrNull ?? const [];
  final profile = ref.watch(userProfileProvider).valueOrNull;

  final entries = <LeaderboardEntry>[
    for (final f in friends)
      LeaderboardEntry(
        rank: 0,
        userId: f.uid,
        name: f.displayName,
        reps: f.totalPoints,
        avatarColor: f.avatarColor,
        photoUrl: f.photoUrl,
        photoBase64: f.photoBase64,
        unit: 'pts',
        workouts: f.workoutsCount,
        wins: f.wins,
      ),
  ];

  if (profile != null && me != null) {
    entries.add(
      LeaderboardEntry(
        rank: 0,
        userId: me.uid,
        name: profile.effectiveDisplayName,
        reps: profile.totalPoints,
        isCurrentUser: true,
        avatarColor: profile.avatarColor,
        photoUrl: profile.photoUrl,
        photoBase64: profile.customPhotoBase64,
        unit: 'pts',
        workouts: profile.workoutsCount,
        wins: profile.wins,
      ),
    );
  }

  entries.sort((a, b) => b.reps.compareTo(a.reps));
  return [
    for (var i = 0; i < entries.length; i++)
      LeaderboardEntry(
        rank: i + 1,
        userId: entries[i].userId,
        name: entries[i].name,
        reps: entries[i].reps,
        isCurrentUser: entries[i].userId == me?.uid,
        avatarColor: entries[i].avatarColor,
        photoUrl: entries[i].photoUrl,
        photoBase64: entries[i].photoBase64,
        unit: 'pts',
        workouts: entries[i].workouts,
        wins: entries[i].wins,
      ),
  ];
});