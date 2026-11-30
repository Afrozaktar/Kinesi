/// Doctor–patient care links, exercise assignments, and injury groups.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/exercise_assignment.dart';
import '../models/injury_group.dart';
import '../models/user_profile.dart';
import '../models/user_role.dart';
import '../social/search_name.dart';

class CareService {
  CareService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Not signed in');
    return uid;
  }

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  CollectionReference<Map<String, dynamic>> get _groups =>
      _db.collection('injuryGroups');

  /// Search patient accounts by display-name prefix (excludes doctors/guests).
  Future<List<UserProfile>> searchPatients(String query) async {
    final q = searchNameFor(query);
    if (q.length < 2) return const [];
    final snap = await _users
        .where('searchName', isGreaterThanOrEqualTo: q)
        .where('searchName', isLessThan: '$q\uf8ff')
        .limit(20)
        .get();
    return snap.docs
        .map(UserProfile.fromFirestore)
        .where((p) =>
            p.uid != _uid &&
            !p.isGuest &&
            p.role == UserRole.patient)
        .toList(growable: false);
  }

  /// Link a patient into this doctor's caseload (both sides written).
  Future<void> addPatient({
    required UserProfile patient,
    String? injuryTag,
  }) async {
    final doctor = await _users.doc(_uid).get();
    final doctorProfile = UserProfile.fromFirestore(doctor);
    final now = Timestamp.now();
    final tag = injuryTag ??
        (patient.conditionTags.isNotEmpty
            ? patient.conditionTags.first
            : 'General physiotherapy');

    final patientRow = CarePatient(
      uid: patient.uid,
      displayName: patient.effectiveDisplayName,
      addedAt: now,
      photoUrl: patient.photoUrl,
      photoBase64: patient.customPhotoBase64,
      avatarColor: patient.avatarColor,
      injuryTag: tag,
      email: patient.email,
    );

    final batch = _db.batch();
    batch.set(
      _users.doc(_uid).collection('patients').doc(patient.uid),
      patientRow.toMap(),
    );
    batch.set(
      _users.doc(patient.uid).collection('careTeam').doc(_uid),
      {
        'doctorUid': _uid,
        'displayName': doctorProfile.effectiveDisplayName,
        'photoUrl': doctorProfile.photoUrl,
        'addedAt': now,
      },
    );
    // Keep patient condition tag in sync for community discovery.
    if (!patient.conditionTags.contains(tag)) {
      batch.update(_users.doc(patient.uid), {
        'conditionTags': FieldValue.arrayUnion([tag]),
      });
    }
    await batch.commit();
  }

  Future<void> removePatient(String patientUid) async {
    final batch = _db.batch();
    batch.delete(_users.doc(_uid).collection('patients').doc(patientUid));
    batch.delete(_users.doc(patientUid).collection('careTeam').doc(_uid));
    await batch.commit();
  }

  Stream<List<CarePatient>> watchPatients() {
    return _users
        .doc(_uid)
        .collection('patients')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snap) =>
            snap.docs.map(CarePatient.fromDoc).toList(growable: false));
  }

  Future<void> assignExercise({
    required String patientUid,
    required String exerciseId,
    required String exerciseName,
    String instructions = '',
    int? targetReps,
    String? injuryTag,
  }) async {
    final doctor = UserProfile.fromFirestore(await _users.doc(_uid).get());
    await _users.doc(patientUid).collection('assignedExercises').add({
      'exerciseId': exerciseId,
      'exerciseName': exerciseName,
      'assignedByUid': _uid,
      'assignedByName': doctor.effectiveDisplayName,
      'createdAt': Timestamp.now(),
      'instructions': instructions.trim(),
      'targetReps': targetReps,
      'status': 'active',
      'injuryTag': injuryTag,
    });
  }

  Stream<List<ExerciseAssignment>> watchAssignments(String patientUid) {
    return _users
        .doc(patientUid)
        .collection('assignedExercises')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map(ExerciseAssignment.fromDoc)
            .toList(growable: false));
  }

  Future<void> markAssignmentDone({
    required String patientUid,
    required String assignmentId,
  }) async {
    await _users
        .doc(patientUid)
        .collection('assignedExercises')
        .doc(assignmentId)
        .update({'status': 'done'});
  }

  Future<String> createInjuryGroup({
    required String name,
    required String injuryTag,
    String description = '',
    List<String> memberIds = const [],
  }) async {
    final doctor = UserProfile.fromFirestore(await _users.doc(_uid).get());
    final members = {...memberIds, _uid}.toList();
    final ref = await _groups.add({
      'name': name.trim(),
      'injuryTag': injuryTag,
      'doctorId': _uid,
      'doctorName': doctor.effectiveDisplayName,
      'memberIds': members,
      'createdAt': Timestamp.now(),
      'description': description.trim(),
    });
    return ref.id;
  }

  Future<void> addMembersToGroup({
    required String groupId,
    required List<String> patientUids,
  }) async {
    if (patientUids.isEmpty) return;
    await _groups.doc(groupId).update({
      'memberIds': FieldValue.arrayUnion(patientUids),
    });
  }

  Stream<List<InjuryGroup>> watchDoctorGroups() {
    return _groups.where('doctorId', isEqualTo: _uid).snapshots().map((snap) {
      final list = snap.docs.map(InjuryGroup.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  Stream<List<InjuryGroup>> watchMyGroups() {
    return _groups
        .where('memberIds', arrayContains: _uid)
        .snapshots()
        .map((snap) {
      final list = snap.docs.map(InjuryGroup.fromDoc).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }
}
