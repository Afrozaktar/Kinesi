/// Riverpod stream for a single live match document (`matches/{matchId}`).
library;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/match_session.dart';
import 'match_service.dart';

/// Real-time [MatchSession] for [matchId], or `null` when Firebase is unavailable.
final matchStreamProvider =
    StreamProvider.family<MatchSession?, String>((ref, matchId) {
  if (Firebase.apps.isEmpty || matchId.isEmpty) {
    return Stream<MatchSession?>.value(null);
  }
  return matchService.watchMatch(matchId);
});
