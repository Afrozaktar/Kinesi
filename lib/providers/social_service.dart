/// Firestore operations for friend graph, search, privacy, and presence.
///
/// Paths are rooted at `users/{uid}` with subcollections for friends and requests.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/friend.dart';
import '../models/friend_request.dart';
import '../models/user_profile.dart';
import '../social/search_name.dart';

/// Imperative social API used by providers and profile screens.
class SocialService {
  SocialService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users => _db.collection('users');

  /// Prefix search on [UserProfile.searchName] (lowercased display name).
  Future<List<UserProfile>> searchUsers({
    required String query,
    required String currentUid,
  }) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return const [];

    final snap = await _users
        .orderBy('searchName')
        .startAt([q])
        .endAt(['$q\uf8ff'])
        .limit(25)
        .get();

    return snap.docs
        .map(UserProfile.fromFirestore)
        .where((p) => p.uid != currentUid && !p.isGuest)
        .toList(growable: false);
  }

  /// Users tagged with a given entry in [UserProfile.conditionTags].
  Future<List<UserProfile>> discoverByCondition({
    required String tag,
    required String currentUid,
  }) async {
    final snap = await _users
        .where('conditionTags', arrayContains: tag)
        .limit(40)
        .get();
    return snap.docs
        .map(UserProfile.fromFirestore)
        .where((p) => p.uid != currentUid && !p.isGuest)
        .toList(growable: false);
  }

  Future<UserProfile?> loadUser(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists || doc.data() == null) return null;
    return UserProfile.fromFirestore(doc);
  }

  /// Finds a user by their direct UID, share link, or athlete handle.
  Future<UserProfile?> findUserByCodeOrUid(String input) async {
    final raw = input.trim();
    if (raw.isEmpty) return null;

    final urlMatch = RegExp(r'[a-zA-Z0-9_-]{10,}').allMatches(raw);
    final candidates = <String>{
      raw.replaceAll('#', '').trim(),
      for (final m in urlMatch) m.group(0)!,
    };

    for (final candidate in candidates) {
      if (candidate.isEmpty) continue;
      final doc = await _users.doc(candidate).get();
      if (doc.exists && doc.data() != null) {
        final profile = UserProfile.fromFirestore(doc);
        if (!profile.isGuest) return profile;
      }
    }

    final cleanName = raw.toLowerCase().replaceAll('#', '').trim();
    final nameQuery = await _users
        .where('searchName', isEqualTo: cleanName)
        .limit(1)
        .get();
    if (nameQuery.docs.isNotEmpty) {
      final profile = UserProfile.fromFirestore(nameQuery.docs.first);
      if (!profile.isGuest) return profile;
    }

    return null;
  }

  /// Writes mirrored docs under `incomingRequests` and `outgoingRequests`.
  Future<void> sendFriendRequest({
    required UserProfile from,
    required String toUid,
  }) async {
    if (from.uid == toUid) return;

    final incoming = _users.doc(toUid).collection('incomingRequests').doc(from.uid);
    final outgoing = _users.doc(from.uid).collection('outgoingRequests').doc(toUid);
    final alreadyFriends =
        await _users.doc(from.uid).collection('friends').doc(toUid).get();
    if (alreadyFriends.exists) return;

    final request = FriendRequest(
      fromUid: from.uid,
      toUid: toUid,
      fromName: from.effectiveDisplayName,
      fromPhotoUrl: from.photoUrl,
      fromPhotoBase64: from.customPhotoBase64,
      fromAvatarColor: from.avatarColor,
      fromConditions: from.conditionTags,
      createdAt: Timestamp.now(),
    );

    final batch = _db.batch();
    batch.set(incoming, request.toIncomingMap());
    batch.set(outgoing, {
      'toUid': toUid,
      'createdAt': Timestamp.now(),
    });
    await batch.commit();
  }

  Future<void> cancelFriendRequest({
    required String fromUid,
    required String toUid,
  }) async {
    final batch = _db.batch();
    batch.delete(_users.doc(toUid).collection('incomingRequests').doc(fromUid));
    batch.delete(_users.doc(fromUid).collection('outgoingRequests').doc(toUid));
    await batch.commit();
  }

  Future<void> declineFriendRequest({
    required String fromUid,
    required String toUid,
  }) {
    return cancelFriendRequest(fromUid: fromUid, toUid: toUid);
  }

  /// Creates symmetric `friends` edges and removes pending request docs.
  Future<void> acceptFriendRequest({
    required UserProfile me,
    required FriendRequest request,
  }) async {
    final other = await loadUser(request.fromUid);
    final now = Timestamp.now();

    final myEdge = Friend(
      uid: request.fromUid,
      displayName: other?.effectiveDisplayName ?? request.fromName,
      addedAt: now,
      photoUrl: other?.photoUrl ?? request.fromPhotoUrl,
      photoBase64: other?.customPhotoBase64 ?? request.fromPhotoBase64,
      avatarColor: other?.avatarColor ?? request.fromAvatarColor,
      conditionTags: other?.conditionTags ?? request.fromConditions,
      totalPoints: other?.totalPoints ?? 0,
      totalReps: other?.totalReps ?? 0,
      workoutsCount: other?.workoutsCount ?? 0,
      wins: other?.wins ?? 0,
      lastSeenAt: other?.lastSeenAt,
    );

    final theirEdge = Friend(
      uid: me.uid,
      displayName: me.effectiveDisplayName,
      addedAt: now,
      photoUrl: me.photoUrl,
      photoBase64: me.customPhotoBase64,
      avatarColor: me.avatarColor,
      conditionTags: me.conditionTags,
      totalPoints: me.totalPoints,
      totalReps: me.totalReps,
      workoutsCount: me.workoutsCount,
      wins: me.wins,
      lastSeenAt: me.lastSeenAt,
    );

    final batch = _db.batch();
    batch.set(
      _users.doc(me.uid).collection('friends').doc(request.fromUid),
      myEdge.toMap(),
    );
    batch.set(
      _users.doc(request.fromUid).collection('friends').doc(me.uid),
      theirEdge.toMap(),
    );
    batch.delete(
      _users.doc(me.uid).collection('incomingRequests').doc(request.fromUid),
    );
    batch.delete(
      _users.doc(request.fromUid).collection('outgoingRequests').doc(me.uid),
    );
    await batch.commit();
  }

  Future<void> removeFriend({
    required String uid,
    required String friendUid,
  }) async {
    final batch = _db.batch();
    batch.delete(_users.doc(uid).collection('friends').doc(friendUid));
    batch.delete(_users.doc(friendUid).collection('friends').doc(uid));
    await batch.commit();
  }

  Future<void> updateConditions({
    required String uid,
    required List<String> tags,
  }) {
    return _users.doc(uid).update({'conditionTags': tags});
  }

  Future<void> updatePrivacy({
    required String uid,
    required bool profilePublic,
  }) {
    return _users.doc(uid).update({'profilePublic': profilePublic});
  }

  Future<void> updateSearchName({
    required String uid,
    required String displayName,
  }) {
    return _users.doc(uid).update({
      'searchName': searchNameFor(displayName),
    });
  }

  /// Updates `lastSeenAt` for online indicators (called from [PresenceScope]).
  Future<void> touchPresence(String uid) async {
    try {
      await _users.doc(uid).update({'lastSeenAt': Timestamp.now()});
    } catch (error) {
      debugPrint('presence update failed: $error');
    }
  }
}

/// Shared [SocialService] singleton.
final socialService = SocialService();
