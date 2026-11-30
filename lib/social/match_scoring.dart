/// Live-match scoring rules: valid-rep points and win/tie resolution.
///
/// Used when synchronizing duel outcomes in Gamified Fit matches.
library;

/// Points and winners are derived only from pose-validated repetitions.
/// Incomplete or rejected movements never increment [validReps], so they
/// never produce points.
const int kPointsPerValidRep = 10;

int pointsForValidReps(int validReps) {
  if (validReps <= 0) return 0;
  return validReps * kPointsPerValidRep;
}

/// `tie` when scores match; otherwise the uid of the higher score.
String matchOutcome({
  required String hostId,
  required int hostPoints,
  required String guestId,
  required int guestPoints,
}) {
  if (hostPoints == guestPoints) return 'tie';
  return hostPoints > guestPoints ? hostId : guestId;
}
