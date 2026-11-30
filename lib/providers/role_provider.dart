/// Session + effective account role for doctor vs patient routing.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_role.dart';
import 'user_profile_provider.dart';

/// Auth-screen Patient/Doctor choice for this session.
final sessionRoleProvider = StateProvider<UserRole?>((ref) => null);

/// Prefer the auth picker; fall back to Firestore profile.
final effectiveRoleProvider = Provider<UserRole>((ref) {
  final session = ref.watch(sessionRoleProvider);
  if (session != null) return session;
  final profile = ref.watch(userProfileProvider).valueOrNull;
  return profile?.role ?? UserRole.patient;
});
