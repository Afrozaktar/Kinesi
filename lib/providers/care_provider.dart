/// Riverpod access to [CareService] and live patient / assignment / group streams.
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/exercise_assignment.dart';
import '../models/injury_group.dart';
import 'auth_provider.dart';
import 'care_service.dart';

final careServiceProvider = Provider<CareService>((ref) => CareService());

/// Doctor's linked patients.
final doctorPatientsProvider = StreamProvider<List<CarePatient>>((ref) {
  if (Firebase.apps.isEmpty || ref.watch(authProvider) == null) {
    return Stream.value(const []);
  }
  return ref.watch(careServiceProvider).watchPatients();
});

/// Doctor-created injury groups.
final doctorGroupsProvider = StreamProvider<List<InjuryGroup>>((ref) {
  if (Firebase.apps.isEmpty || ref.watch(authProvider) == null) {
    return Stream.value(const []);
  }
  return ref.watch(careServiceProvider).watchDoctorGroups();
});

/// Groups the signed-in user belongs to (patient or doctor).
final myInjuryGroupsProvider = StreamProvider<List<InjuryGroup>>((ref) {
  if (Firebase.apps.isEmpty || ref.watch(authProvider) == null) {
    return Stream.value(const []);
  }
  return ref.watch(careServiceProvider).watchMyGroups();
});

/// Assignments for the signed-in patient.
final myAssignmentsProvider = StreamProvider<List<ExerciseAssignment>>((ref) {
  final user = ref.watch(authProvider);
  if (Firebase.apps.isEmpty || user == null) {
    return Stream.value(const []);
  }
  return ref.watch(careServiceProvider).watchAssignments(user.uid);
});

/// Assignments for a specific patient (doctor view).
final patientAssignmentsProvider =
    StreamProvider.family<List<ExerciseAssignment>, String>((ref, patientUid) {
  if (Firebase.apps.isEmpty ||
      ref.watch(authProvider) == null ||
      patientUid.isEmpty) {
    return Stream.value(const []);
  }
  return ref.watch(careServiceProvider).watchAssignments(patientUid);
});
