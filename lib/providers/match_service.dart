/// Friend-vs-friend match lifecycle on `matches/{id}` and related user fields.
///
/// Handles invites, live score sync, finish detection, and one-time result
/// persistence into `users/{uid}/sessions` and aggregate stats.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/friend.dart';
import '../models/match_session.dart';
import '../models/user_profile.dart';
import '../models/workout_session.dart';
import '../social/match_scoring.dart';
import 'sessions_provider.dart';

/// Thrown when either player already has [UserProfile.activeMatchId] set.
class MatchBusyException implements Exception {
  const MatchBusyException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Firestore-backed head-to-head workout matches.
class MatchService {
  MatchService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _matches =>
      _db.collection('matches');
  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  /// Creates `matches/{id}`, `users/{guest}/matchInvites/{id}`, and sets
  /// [activeMatchId] on the host.
  Future<String> inviteFriend({
    required UserProfile host,
    required Friend guest,
    required String exerciseId,
    required String exerciseName,
  }) async {
    final hostSnap = await _users.doc(host.uid).get();
    final guestSnap = await _users.doc(guest.uid).get();
    final hostActive = hostSnap.data()?['activeMatchId'] as String?;
    final guestActive = guestSnap.data()?['activeMatchId'] as String?;
    if (hostActive != null && hostActive.isNotEmpty) {
      throw const MatchBusyException(
        'Finish or leave your current match before starting another.',
      );
    }
    if (guestActive != null && guestActive.isNotEmpty) {
      throw const MatchBusyException(
        'That friend is already in a match. Try again when they are free.',
      );
    }

    final doc = _matches.doc();
    final now = Timestamp.now();
    final hostPlayer = MatchPlayer(
      uid: host.uid,
      displayName: host.effectiveDisplayName,
      photoUrl: host.photoUrl,
      photoBase64: host.customPhotoBase64,
      avatarColor: host.avatarColor,
      connected: true,
      lastHeartbeat: now,
    );
    final guestPlayer = MatchPlayer(
      uid: guest.uid,
      displayName: guest.displayName,
      photoUrl: guest.photoUrl,
      photoBase64: guest.photoBase64,
      avatarColor: guest.avatarColor,
    );

    final payload = {
      'hostId': host.uid,
      'guestId': guest.uid,
      'participantIds': [host.uid, guest.uid],
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'status': MatchStatus.invited.name,
      'createdAt': now,
      'resultApplied': false,
      'players': {
        host.uid: hostPlayer.toMap(),
        guest.uid: guestPlayer.toMap(),
      },
    };

    final batch = _db.batch();
    batch.set(doc, payload);
    batch.set(_users.doc(guest.uid).collection('matchInvites').doc(doc.id), {
      'matchId': doc.id,
      'hostId': host.uid,
      'hostName': host.effectiveDisplayName,
      'hostPhotoUrl': host.photoUrl,
      'hostPhotoBase64': host.customPhotoBase64,
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'createdAt': now,
    });
    batch.update(_users.doc(host.uid), {'activeMatchId': doc.id});
    await batch.commit();
    return doc.id;
  }

  /// Guest rejects; clears host [activeMatchId] when present.
  Future<void> declineInvite({
    required String matchId,
    required String guestId,
  }) async {
    final batch = _db.batch();
    batch.update(_matches.doc(matchId), {
      'status': MatchStatus.declined.name,
    });
    batch.delete(_users.doc(guestId).collection('matchInvites').doc(matchId));
    final match = await _matches.doc(matchId).get();
    final hostId = match.data()?['hostId'] as String?;
    if (hostId != null) {
      batch.update(_users.doc(hostId), {'activeMatchId': FieldValue.delete()});
    }
    await batch.commit();
  }

  /// Host withdraws before the guest accepts.
  Future<void> cancelInvite({
    required String matchId,
    required String hostId,
    required String guestId,
  }) async {
    final batch = _db.batch();
    batch.update(_matches.doc(matchId), {
      'status': MatchStatus.cancelled.name,
    });
    batch.delete(_users.doc(guestId).collection('matchInvites').doc(matchId));
    batch.update(_users.doc(hostId), {'activeMatchId': FieldValue.delete()});
    await batch.commit();
  }

  /// Guest accepts; transaction verifies status is still [MatchStatus.invited].
  Future<void> acceptInvite({
    required String matchId,
    required String guestId,
  }) async {
    final ref = _matches.doc(matchId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      if (data == null) throw StateError('Match not found.');
      final status = matchStatusFrom(data['status'] as String?);
      if (status != MatchStatus.invited) {
        throw const MatchBusyException('This invitation is no longer available.');
      }
      tx.update(ref, {
        'status': MatchStatus.accepted.name,
        'players.$guestId.connected': true,
        'players.$guestId.lastHeartbeat': Timestamp.now(),
      });
      tx.update(_users.doc(guestId), {'activeMatchId': matchId});
      tx.delete(_users.doc(guestId).collection('matchInvites').doc(matchId));
    });
  }

  /// When both players are ready, promotes match to [MatchStatus.live].
  Future<void> setReady({
    required String matchId,
    required String uid,
    required bool ready,
  }) async {
    final ref = _matches.doc(matchId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final match = MatchSession.fromFirestore(snap);
      if (match.status != MatchStatus.accepted &&
          match.status != MatchStatus.invited) {
        return;
      }
      final updates = <String, dynamic>{
        'players.$uid.ready': ready,
        'players.$uid.connected': true,
        'players.$uid.lastHeartbeat': Timestamp.now(),
      };
      final hostReady =
          uid == match.hostId ? ready : match.players[match.hostId]?.ready == true;
      final guestReady =
          uid == match.guestId ? ready : match.players[match.guestId]?.ready == true;
      if (hostReady && guestReady) {
        updates['status'] = MatchStatus.live.name;
        updates['startedAt'] = Timestamp.now();
      }
      tx.update(ref, updates);
    });
  }

  Future<void> heartbeat({
    required String matchId,
    required String uid,
  }) async {
    try {
      await _matches.doc(matchId).update({
        'players.$uid.connected': true,
        'players.$uid.lastHeartbeat': Timestamp.now(),
      });
    } catch (error) {
      debugPrint('match heartbeat failed: $error');
    }
  }

  /// Pushes per-frame reps, points, and form feedback into `players.{uid}`.
  Future<void> syncLiveScore({
    required String matchId,
    required String uid,
    required int reps,
    required int points,
    required bool formOk,
    required String formMessage,
    required double accuracy,
  }) async {
    await _matches.doc(matchId).update({
      'players.$uid.reps': reps,
      'players.$uid.points': points,
      'players.$uid.formOk': formOk,
      'players.$uid.formMessage': formMessage,
      'players.$uid.accuracy': accuracy,
      'players.$uid.connected': true,
      'players.$uid.lastHeartbeat': Timestamp.now(),
    });
  }

  /// Marks player finished; may end the match if both are done or opponent is stale.
  Future<void> markDone({
    required String matchId,
    required String uid,
    required int reps,
    required int points,
    required double accuracy,
  }) async {
    final ref = _matches.doc(matchId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final match = MatchSession.fromFirestore(snap);
      if (match.status == MatchStatus.finished) return;

      final updates = <String, dynamic>{
        'players.$uid.done': true,
        'players.$uid.reps': reps,
        'players.$uid.points': points,
        'players.$uid.accuracy': accuracy,
        'players.$uid.connected': true,
        'players.$uid.lastHeartbeat': Timestamp.now(),
      };

      final hostDone =
          uid == match.hostId ? true : match.players[match.hostId]?.done == true;
      final guestDone =
          uid == match.guestId ? true : match.players[match.guestId]?.done == true;
      final opponent = match.opponentOf(uid);
      final opponentStale = opponent != null && !opponent.isConnectedNow;
      final shouldFinish = (hostDone && guestDone) ||
          ((hostDone || guestDone) && opponentStale);

      if (shouldFinish) {
        final hostPts = uid == match.hostId
            ? points
            : match.players[match.hostId]?.points ?? 0;
        final guestPts = uid == match.guestId
            ? points
            : match.players[match.guestId]?.points ?? 0;
        updates['status'] = MatchStatus.finished.name;
        updates['endedAt'] = Timestamp.now();
        updates['outcome'] = matchOutcome(
          hostId: match.hostId,
          hostPoints: hostPts,
          guestId: match.guestId,
          guestPoints: guestPts,
        );
      }
      tx.update(ref, updates);
    });
  }

  /// Saves this player's session and applies W/L/points once per match.
  Future<void> persistResults({
    required String matchId,
    required String uid,
  }) async {
    final ref = _matches.doc(matchId);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final match = MatchSession.fromFirestore(snap);
      if (match.status != MatchStatus.finished) return;

      final me = match.player(uid);
      if (me == null || me.sessionSaved) return;

      final opponent = match.opponentOf(uid);
      final myOutcome = _outcomeFor(match.outcome, uid);
      final points = pointsForValidReps(me.reps);
      final weekStart = startOfThisWeek();

      final userRef = _users.doc(uid);
      final userSnap = await tx.get(userRef);
      Timestamp? storedWeekStart;
      if (userSnap.exists) {
        storedWeekStart = userSnap.data()?['weekStartDate'] as Timestamp?;
      }
      final needsWeekReset = storedWeekStart == null ||
          storedWeekStart.toDate().isBefore(weekStart);

      final session = WorkoutSession(
        id: matchId,
        exerciseId: match.exerciseId,
        exerciseName: match.exerciseName,
        reps: me.reps,
        duration: _duration(match),
        formAccuracy: me.accuracy,
        completedAt: DateTime.now(),
        points: points,
        matchId: matchId,
        opponentName: opponent?.displayName,
        matchOutcome: myOutcome,
      );

      tx.set(
        userRef.collection('sessions').doc('match_$matchId'),
        session.toMap(),
      );

      final userUpdate = <String, dynamic>{
        'totalReps': FieldValue.increment(me.reps),
        'workoutsCount': FieldValue.increment(1),
        'totalPoints': FieldValue.increment(points),
        'activeMatchId': FieldValue.delete(),
      };
      if (needsWeekReset) {
        userUpdate['weeklyReps'] = me.reps;
        userUpdate['weekStartDate'] = Timestamp.fromDate(weekStart);
      } else {
        userUpdate['weeklyReps'] = FieldValue.increment(me.reps);
      }
      if (myOutcome == 'win') {
        userUpdate['wins'] = FieldValue.increment(1);
      } else if (myOutcome == 'loss') {
        userUpdate['losses'] = FieldValue.increment(1);
      } else {
        userUpdate['ties'] = FieldValue.increment(1);
      }
      tx.update(userRef, userUpdate);
      tx.update(ref, {'players.$uid.sessionSaved': true});

      final opponentId = uid == match.hostId ? match.guestId : match.hostId;
      final friendCopy =
          _users.doc(opponentId).collection('friends').doc(uid);
      final friendSnap = await tx.get(friendCopy);
      if (friendSnap.exists) {
        tx.update(friendCopy, {
          'totalPoints': FieldValue.increment(points),
          'totalReps': FieldValue.increment(me.reps),
          'workoutsCount': FieldValue.increment(1),
          if (myOutcome == 'win') 'wins': FieldValue.increment(1),
        });
      }
    });
  }

  /// Clears [activeMatchId] locally; best-effort disconnect flag on the match doc.
  Future<void> leaveMatch({
    required String matchId,
    required String uid,
  }) async {
    await _users.doc(uid).update({'activeMatchId': FieldValue.delete()});
    try {
      await _matches.doc(matchId).update({
        'players.$uid.connected': false,
      });
    } catch (_) {}
  }

  /// Live snapshot stream for `matches/{matchId}`.
  Stream<MatchSession?> watchMatch(String matchId) {
    return _matches.doc(matchId).snapshots().map((doc) {
      if (!doc.exists || doc.data() == null) return null;
      return MatchSession.fromFirestore(doc);
    });
  }

  String _outcomeFor(String? matchOutcome, String uid) {
    if (matchOutcome == null || matchOutcome == 'tie') return 'tie';
    return matchOutcome == uid ? 'win' : 'loss';
  }

  Duration _duration(MatchSession match) {
    final start = match.startedAt?.toDate();
    final end = match.endedAt?.toDate() ?? DateTime.now();
    if (start == null) return Duration.zero;
    return end.difference(start);
  }
}

/// Shared [MatchService] singleton for providers and workout UI.
final matchService = MatchService();
