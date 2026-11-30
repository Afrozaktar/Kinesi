/// A connected athlete in the user's friends list, synced via Firestore.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Friend snapshot with stats mirrored for social leaderboards and match invites.
class Friend {
  const Friend({
    required this.uid,
    required this.displayName,
    required this.addedAt,
    this.photoUrl,
    this.photoBase64,
    this.avatarColor,
    this.conditionTags = const [],
    this.totalPoints = 0,
    this.totalReps = 0,
    this.workoutsCount = 0,
    this.wins = 0,
    this.lastSeenAt,
  });

  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? photoBase64;
  final String? avatarColor;
  final List<String> conditionTags;
  final int totalPoints;
  final int totalReps;
  final int workoutsCount;
  final int wins;
  final Timestamp addedAt;
  final Timestamp? lastSeenAt;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// True when [lastSeenAt] is within the app's online window (~45s).
  bool get isOnline {
    final seen = lastSeenAt?.toDate();
    if (seen == null) return false;
    return DateTime.now().difference(seen) < const Duration(seconds: 45);
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'photoBase64': photoBase64,
      'avatarColor': avatarColor,
      'conditionTags': conditionTags,
      'totalPoints': totalPoints,
      'totalReps': totalReps,
      'workoutsCount': workoutsCount,
      'wins': wins,
      'addedAt': addedAt,
      'lastSeenAt': lastSeenAt,
    };
  }

  factory Friend.fromMap(Map<String, dynamic> map) {
    return Friend(
      uid: map['uid'] as String? ?? '',
      displayName: map['displayName'] as String? ?? 'Athlete',
      photoUrl: map['photoUrl'] as String?,
      photoBase64: map['photoBase64'] as String?,
      avatarColor: map['avatarColor'] as String?,
      conditionTags: _strings(map['conditionTags']),
      totalPoints: (map['totalPoints'] as num?)?.toInt() ?? 0,
      totalReps: (map['totalReps'] as num?)?.toInt() ?? 0,
      workoutsCount: (map['workoutsCount'] as num?)?.toInt() ?? 0,
      wins: (map['wins'] as num?)?.toInt() ?? 0,
      addedAt: _timestamp(map['addedAt']),
      lastSeenAt: map['lastSeenAt'] as Timestamp?,
    );
  }

  factory Friend.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Friend ${doc.id} has no data.');
    }
    return Friend.fromMap({...data, 'uid': data['uid'] ?? doc.id});
  }

  static List<String> _strings(Object? value) {
    if (value is Iterable) {
      return value.map((e) => e.toString()).toList(growable: false);
    }
    return const [];
  }

  static Timestamp _timestamp(Object? value) {
    if (value is Timestamp) return value;
    if (value is DateTime) return Timestamp.fromDate(value);
    return Timestamp.now();
  }
}
