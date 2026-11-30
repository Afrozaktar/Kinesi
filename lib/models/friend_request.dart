/// Incoming/outgoing friend invite payloads stored under the recipient's tree.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

/// A pending friend request with sender profile fields for the accept UI.
class FriendRequest {
  const FriendRequest({
    required this.fromUid,
    required this.toUid,
    required this.fromName,
    required this.createdAt,
    this.fromPhotoUrl,
    this.fromPhotoBase64,
    this.fromAvatarColor,
    this.fromConditions = const [],
  });

  final String fromUid;
  final String toUid;
  final String fromName;
  final String? fromPhotoUrl;
  final String? fromPhotoBase64;
  final String? fromAvatarColor;
  final List<String> fromConditions;
  final Timestamp createdAt;

  String get initials {
    final trimmed = fromName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  /// Map shape written to the recipient's `friendRequests` collection.
  Map<String, dynamic> toIncomingMap() {
    return {
      'fromUid': fromUid,
      'toUid': toUid,
      'fromName': fromName,
      'fromPhotoUrl': fromPhotoUrl,
      'fromPhotoBase64': fromPhotoBase64,
      'fromAvatarColor': fromAvatarColor,
      'fromConditions': fromConditions,
      'createdAt': createdAt,
    };
  }

  factory FriendRequest.fromMap(Map<String, dynamic> map) {
    return FriendRequest(
      fromUid: map['fromUid'] as String? ?? '',
      toUid: map['toUid'] as String? ?? '',
      fromName: map['fromName'] as String? ?? 'Athlete',
      fromPhotoUrl: map['fromPhotoUrl'] as String?,
      fromPhotoBase64: map['fromPhotoBase64'] as String?,
      fromAvatarColor: map['fromAvatarColor'] as String?,
      fromConditions: map['fromConditions'] is Iterable
          ? (map['fromConditions'] as Iterable)
              .map((e) => e.toString())
              .toList(growable: false)
          : const [],
      createdAt: map['createdAt'] is Timestamp
          ? map['createdAt'] as Timestamp
          : Timestamp.now(),
    );
  }

  factory FriendRequest.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) {
      throw StateError('Friend request ${doc.id} has no data.');
    }
    return FriendRequest.fromMap({...data, 'fromUid': data['fromUid'] ?? doc.id});
  }
}
