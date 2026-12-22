import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/domain/session.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/ui/session_replay_view.dart';
import 'package:upshot/ui/target_face_view.dart';

void main() {
  // Two ends of three on a single-spot 40 cm face: a tight end
  // right of center, then a wide one.
  ScoringSession replaySession() {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Single),
      id: 'replay',
      startedAt: DateTime(2026, 1, 1),
    );
    for (final arrow in const [
      ScoredArrow(value: 10, x: 0.08, y: 0.0),
      ScoredArrow(value: 10, x: 0.12, y: 0.0),
      ScoredArrow(value: 9, x: 0.10, y: 0.02),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    for (final arrow in const [
      ScoredArrow(value: 9, x: -0.2, y: -0.2),
      ScoredArrow(value: 8, x: 0.2, y: 0.2),
      ScoredArrow(value: 8, x: 0.0, y: 0.0),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    return session;
  }

  Future<void> pumpReplay(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SessionReplayScreen(session: replaySession()),
      ),
    );
    await tester.pump();
  }

  TargetFaceView faceView(WidgetTester tester) =>
      tester.widget<TargetFaceView>(find.byType(TargetFaceView));

  testWidgets('starts empty; scrubbing fills the face and the overlay', (
    tester,
  ) async {
    await pumpReplay(tester);

    expect(find.text('Arrow 0 of 6 · End 1'), findsOneWidget);
    expect(faceView(tester).currentArrows, isEmpty);
    expect(faceView(tester).knownHoles, isEmpty);
    expect(faceView(tester).groupOverlay, isNull);

    // Scrub to the end: the earlier end dims, the last end is
    // bright, the group overlay is up.
    await tester.drag(find.byType(Slider), const Offset(1000, 0));
    await tester.pump();

    expect(find.textContaining('Arrow 6 of 6'), findsOneWidget);
    final view = faceView(tester);
    expect(view.knownHoles, hasLength(3));
    expect(view.currentArrows, hasLength(3));
    // Cumulative centroid over all six arrows: (0.05, 1/300). One
    // spot on this face, so the overlay is the single group.
    expect(view.groupOverlay, isNotNull);
    expect(view.groupOverlay!.single, isNotNull);
    expect(view.groupOverlay!.single!.centroidX, closeTo(0.05, 1e-9));
    expect(view.groupOverlay!.single!.endCentroidX, closeTo(0.0, 1e-9));
    // Single-spot: one trend line, no legend.
    expect(find.text('S1'), findsNothing);
  });

  testWidgets('playing advances the timeline arrow by arrow', (tester) async {
    await pumpReplay(tester);

    await tester.tap(find.byKey(const ValueKey('replay-toggle')));
    await tester.pump();

    // 600 ms per arrow: 1.3 s in ≈ two arrows shown.
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.textContaining('Arrow 2 of 6'), findsOneWidget);

    // A full session length later, the replay is complete.
    await tester.pump(const Duration(milliseconds: 2300));
    expect(find.textContaining('Arrow 6 of 6'), findsOneWidget);
  });

  testWidgets('tapping the trend chart seeks to an end', (tester) async {
    await pumpReplay(tester);

    await tester.tapAt(
      tester.getCenter(find.byKey(const ValueKey('replay-trend'))),
    );
    await tester.pump();

    // The center of a two-end chart is the second end: all six
    // arrows shown.
    expect(find.textContaining('Arrow 6 of 6'), findsOneWidget);
  });

  // #56: on a multi-spot face the groups split per spot — the
  // overlay carries one circle per spot (drawn relative to its own
  // spot), the readout names each spot's median, and the trend
  // shows one series per spot with a legend.
  testWidgets('a 3-spot session replays with per-spot groups', (tester) async {
    var session = ScoringSession.forFreePractice(
      FreePracticeSpec(distanceM: 18, face: face40Triple),
      id: 'replay-3',
      startedAt: DateTime(2026, 1, 1),
    );
    // End 1: one on spot 0, a wide pair on spot 1. End 2: a tight
    // pair on spot 0, one on spot 2 — so the final end (where the
    // scrub lands) carries a per-spot group to read.
    for (final arrow in const [
      ScoredArrow(value: 10, spot: 0, x: 0.08, y: 0.0),
      ScoredArrow(value: 9, spot: 1, x: -0.2, y: -0.2),
      ScoredArrow(value: 9, spot: 1, x: 0.2, y: 0.2),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    for (final arrow in const [
      ScoredArrow(value: 10, spot: 0, x: 0.12, y: 0.0),
      ScoredArrow(value: 9, spot: 0, x: 0.10, y: 0.02),
      ScoredArrow(value: 8, spot: 2, x: 0.1, y: -0.1),
    ]) {
      session = session.addArrow(arrow);
    }
    session = session.declareEnd();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SessionReplayScreen(session: session),
      ),
    );
    await tester.pump();

    // The legend names the three series.
    expect(find.text('S1'), findsOneWidget);
    expect(find.text('S2'), findsOneWidget);
    expect(find.text('S3'), findsOneWidget);

    // Scrub to the end: the overlay has per-spot groups. Spot 0
    // has three arrows cumulative, spot 1 two, spot 2 one (no
    // group — a single arrow has no spread).
    await tester.drag(find.byType(Slider), const Offset(1000, 0));
    await tester.pump();
    final overlay = faceView(tester).groupOverlay!;
    expect(overlay.single, isNull); // multi-spot: never one group
    expect(overlay.spots, hasLength(2));
    expect(overlay.spots.map((group) => group.spot), [0, 1]);

    // The readout names the current end's per-spot medians: end 2
    // groups only on spot 0 ("S1 0.1 cm" — hand-computed).
    expect(find.textContaining('S1 0.1'), findsOneWidget);
    expect(find.textContaining('cm'), findsWidgets);
  });
}
