/// Real-time head-to-head match document: two [MatchPlayer]s, exercise, lifecycle.
///
/// Lives in Firestore; drives live duel UI, heartbeats, and post-match results.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Invite → accept → live → finished (or declined/cancelled).
enum MatchStatus {
  invited,
  accepted,
  live,
  finished,
  declined,
  cancelled,
}

/// Parses stored status string; defaults to [MatchStatus.invited].
MatchStatus matchStatusFrom(String? raw) {
  return MatchStatus.values.firstWhere(
    (value) => value.name == raw,
    orElse: () => MatchStatus.invited,
  );
}

/// One side's live stats and connection state inside a [MatchSession].
class MatchPlayer {
  const MatchPlayer({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.photoBase64,
    this.avatarColor,
    this.reps = 0,
    this.points = 0,
    this.formOk = true,
    this.formMessage = 'Get into position',
    this.accuracy = 0,
    this.ready = false,
    this.done = false,
    this.connected = false,
    this.sessionSaved = false,
    this.lastHeartbeat,
  });

  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? photoBase64;
  final String? avatarColor;
  final int reps;
  final int points;
  final bool formOk;
  final String formMessage;
  final double accuracy;
  final bool ready;
  final bool done;
  final bool connected;
  final bool sessionSaved;
  final Timestamp? lastHeartbeat;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// True when [connected] and a recent [lastHeartbeat] (~25s) was received.
  bool get isConnectedNow {
    if (!connected) return false;
    final seen = lastHeartbeat?.toDate();
    if (seen == null) return false;
    return DateTime.now().difference(seen) < const Duration(seconds: 25);
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'photoBase64': photoBase64,
      'avatarColor': avatarColor,
      'reps': reps,
      'points': points,
      'formOk': formOk,
      'formMessage': formMessage,
      'accuracy': accuracy,
      'ready': ready,
      'done': done,
      'connected': connected,
      'sessionSaved': sessionSaved,
      'lastHeartbeat': lastHeartbeat,
    };
  }

  factory MatchPlayer.fromMap(Map<String, dynamic> map) {
    return MatchPlayer(
      uid: map['uid'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Athlete',
      photoUrl: map['photoUrl'] as String?,
      photoBase64: map['photoBase64'] as String?,
      avatarColor: map['avatarColor'] as String?,
      reps: (map['reps'] as num?)?.toInt() ?? 0,
      points: (map['points'] as num?)?.toInt() ?? 0,
      formOk: map['formOk'] as bool? ?? true,
      formMessage: map['formMessage'] as String? ?? 'Get into position',
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0,
      ready: map['ready'] as bool? ?? false,
      done: map['done'] as bool? ?? false,
      connected: map['connected'] as bool? ?? false,
      sessionSaved: map['sessionSaved'] as bool? ?? false,
      lastHeartbeat: map['lastHeartbeat'] as Timestamp?,
    );
  }

  MatchPlayer copyWith({
    int? reps,
    int? points,
    bool? formOk,
    String? formMessage,
    double? accuracy,
    bool? ready,
    bool? done,
    bool? connected,
    bool? sessionSaved,
    Timestamp? lastHeartbeat,
  }) {
    return MatchPlayer(
      uid: uid,
      displayName: displayName,
      photoUrl: photoUrl,
      photoBase64: photoBase64,
      avatarColor: avatarColor,
      reps: reps ?? this.reps,
      points: points ?? this.points,
      formOk: formOk ?? this.formOk,
      formMessage: formMessage ?? this.formMessage,
      accuracy: accuracy ?? this.accuracy,
      ready: ready ?? this.ready,
      done: done ?? this.done,
      connected: connected ?? this.connected,
      sessionSaved: sessionSaved ?? this.sessionSaved,
      lastHeartbeat: lastHeartbeat ?? this.lastHeartbeat,
    );
  }
}

/// Firestore-backed duel between host and guest on a single [exerciseId].
class MatchSession {
  const MatchSession({
    required this.id,
    required this.hostId,
    required this.guestId,
    required this.participantIds,
    required this.exerciseId,
    required this.exerciseName,
    required this.status,
    required this.createdAt,
    required this.players,
    this.startedAt,
    this.endedAt,
    this.outcome,
    this.resultApplied = false,
  });

  final String id;
  final String hostId;
  final String guestId;
  final List<String> participantIds;
  final String exerciseId;
  final String exerciseName;
  final MatchStatus status;
  final Timestamp createdAt;
  final Timestamp? startedAt;
  final Timestamp? endedAt;
  final Map<String, MatchPlayer> players;
  /// Winner uid, `tie`, or null until the match ends.
  final String? outcome;

  /// When true, wins/points/history for this match were already applied.
  final bool resultApplied;

  MatchPlayer? player(String uid) => players[uid];

  /// The other player when [uid] is host or guest.
  MatchPlayer? opponentOf(String uid) {
    if (uid == hostId) return players[guestId];
    if (uid == guestId) return players[hostId];
    return null;
  }

  bool get bothReady {
    final host = players[hostId];
    final guest = players[guestId];
    return host?.ready == true && guest?.ready == true;
  }

  bool get bothDone {
    final host = players[hostId];
    final guest = players[guestId];
    return host?.done == true && guest?.done == true;
  }

  bool isParticipant(String uid) => participantIds.contains(uid);

  factory MatchSession.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Match ${doc.id} has no data.');
    }
    final rawPlayers = data['players'];
    final players = <String, MatchPlayer>{};
    if (rawPlayers is Map) {
      for (final entry in rawPlayers.entries) {
        final value = entry.value;
        if (value is Map) {
          players[entry.key.toString()] = MatchPlayer.fromMap(
            Map<String, dynamic>.from(value),
          );
        }
      }
    }
    return MatchSession(
      id: doc.id,
      hostId: data['hostId'] as String? ?? '',
      guestId: data['guestId'] as String? ?? '',
      participantIds: data['participantIds'] is Iterable
          ? (data['participantIds'] as Iterable)
              .map((e) => e.toString())
              .toList(growable: false)
          : const [],
      exerciseId: data['exerciseId'] as String? ?? 'pushups',
      exerciseName: data['exerciseName'] as String? ?? 'Push-Ups',
      status: matchStatusFrom(data['status'] as String?),
      createdAt: data['createdAt'] is Timestamp
          ? data['createdAt'] as Timestamp
          : Timestamp.now(),
      startedAt: data['startedAt'] as Timestamp?,
      endedAt: data['endedAt'] as Timestamp?,
      players: players,
      outcome: data['outcome'] as String?,
      resultApplied: data['resultApplied'] as bool? ?? false,
    );
  }
}
