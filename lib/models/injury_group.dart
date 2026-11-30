/// Doctor-created group of patients sharing the same injury for community/competition.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

class InjuryGroup {
  const InjuryGroup({
    required this.id,
    required this.name,
    required this.injuryTag,
    required this.doctorId,
    required this.doctorName,
    required this.memberIds,
    required this.createdAt,
    this.description = '',
  });

  final String id;
  final String name;
  final String injuryTag;
  final String doctorId;
  final String doctorName;
  final List<String> memberIds;
  final Timestamp createdAt;
  final String description;

  int get memberCount => memberIds.length;

  Map<String, dynamic> toMap() => {
        'name': name,
        'injuryTag': injuryTag,
        'doctorId': doctorId,
        'doctorName': doctorName,
        'memberIds': memberIds,
        'createdAt': createdAt,
        'description': description,
      };

  factory InjuryGroup.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? const <String, dynamic>{};
    return InjuryGroup(
      id: doc.id,
      name: map['name'] as String? ?? 'Group',
      injuryTag: map['injuryTag'] as String? ?? 'General physiotherapy',
      doctorId: map['doctorId'] as String? ?? '',
      doctorName: map['doctorName'] as String? ?? 'Doctor',
      memberIds: map['memberIds'] is Iterable
          ? (map['memberIds'] as Iterable).map((e) => e.toString()).toList()
          : const [],
      createdAt: map['createdAt'] is Timestamp
          ? map['createdAt'] as Timestamp
          : Timestamp.now(),
      description: map['description'] as String? ?? '',
    );
  }
}

/// Lightweight patient row under a doctor's caseload.
class CarePatient {
  const CarePatient({
    required this.uid,
    required this.displayName,
    required this.addedAt,
    this.photoUrl,
    this.photoBase64,
    this.avatarColor,
    this.injuryTag,
    this.email = '',
  });

  final String uid;
  final String displayName;
  final Timestamp addedAt;
  final String? photoUrl;
  final String? photoBase64;
  final String? avatarColor;
  final String? injuryTag;
  final String email;

  String get initials {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return '?';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        'addedAt': addedAt,
        'photoUrl': photoUrl,
        'photoBase64': photoBase64,
        'avatarColor': avatarColor,
        'injuryTag': injuryTag,
        'email': email,
      };

  factory CarePatient.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final map = doc.data() ?? const <String, dynamic>{};
    return CarePatient(
      uid: map['uid'] as String? ?? doc.id,
      displayName: map['displayName'] as String? ?? 'Patient',
      addedAt: map['addedAt'] is Timestamp
          ? map['addedAt'] as Timestamp
          : Timestamp.now(),
      photoUrl: map['photoUrl'] as String?,
      photoBase64: map['photoBase64'] as String?,
      avatarColor: map['avatarColor'] as String?,
      injuryTag: map['injuryTag'] as String?,
      email: map['email'] as String? ?? '',
    );
  }
}
