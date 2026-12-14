import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/equipment.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';

/// The active session; null while on the start screen.
final sessionProvider = NotifierProvider<SessionController, ScoringSession?>(
  SessionController.new,
);

/// MOCKED equipment library until the drift layer lands; will become a
/// database-backed provider with a management screen. The session
/// setup only reads this list, so swapping the implementation later
/// touches nothing else.
final equipmentProfilesProvider = Provider<List<EquipmentProfile>>((ref) {
  return const [
    EquipmentProfile(
      id: 'demo-recurve',
      name: 'Demo recurve',
      type: EquipmentType.recurve,
    ),
    EquipmentProfile(
      id: 'demo-compound',
      name: 'Demo compound',
      type: EquipmentType.compound,
    ),
  ];
});

class SessionController extends Notifier<ScoringSession?> {
  @override
  ScoringSession? build() => null;

  void startRound(
    RoundDefinition round, {
    EquipmentProfile? equipment,
    int practiceEnds = 0,
    int practiceArrowsPerEnd = 3,
  }) => state = ScoringSession.forRound(
    round,
    equipment: equipment,
    practiceEnds: practiceEnds,
    practiceArrowsPerEnd: practiceArrowsPerEnd,
  );

  void startFreePractice(
    FreePracticeSpec spec, {
    EquipmentProfile? equipment,
  }) => state = ScoringSession.forFreePractice(spec, equipment: equipment);

  void addArrow(int value, {bool isX = false}) {
    final session = state;
    if (session == null) return;
    state = session.addArrow(ScoredArrow(value: value, isX: isX));
  }

  void undo() {
    final session = state;
    if (session != null) state = session.undo();
  }

  /// The explicit practice→scoring transition.
  void beginScoring({required bool faceChanged}) {
    final session = state;
    if (session != null) {
      state = session.beginScoring(faceChanged: faceChanged);
    }
  }

  /// Discards the session and returns to the start screen.
  void endSession() => state = null;

  /// Restarts the current round from scratch, keeping its equipment
  /// and practice configuration.
  void restartRound() {
    final session = state;
    final round = session?.round;
    if (session != null && round != null) {
      state = ScoringSession.forRound(
        round,
        equipment: session.equipment,
        practiceEnds: session.practiceEndsTotal,
        practiceArrowsPerEnd: session.practiceArrowsPerEnd,
      );
    }
  }
}
