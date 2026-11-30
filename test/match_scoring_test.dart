import 'package:flutter_test/flutter_test.dart';
import 'package:formfit_ai/social/match_scoring.dart';

void main() {
  group('pointsForValidReps', () {
    test('awards nothing for incomplete work', () {
      expect(pointsForValidReps(0), 0);
      expect(pointsForValidReps(-3), 0);
    });

    test('awards 10 points per pose-validated repetition', () {
      expect(pointsForValidReps(1), 10);
      expect(pointsForValidReps(12), 120);
    });
  });

  group('matchOutcome', () {
    test('names the higher score as the winner', () {
      expect(
        matchOutcome(
          hostId: 'a',
          hostPoints: 80,
          guestId: 'b',
          guestPoints: 40,
        ),
        'a',
      );
      expect(
        matchOutcome(
          hostId: 'a',
          hostPoints: 10,
          guestId: 'b',
          guestPoints: 90,
        ),
        'b',
      );
    });

    test('returns a tie when scores match', () {
      expect(
        matchOutcome(
          hostId: 'a',
          hostPoints: 50,
          guestId: 'b',
          guestPoints: 50,
        ),
        'tie',
      );
    });
  });
}
