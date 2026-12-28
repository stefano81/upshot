/// Routing characterization for the calibration flow — #184's
/// behavior-preserving baseline. The candidate/evidence contract
/// wraps two distinct paths (the multi-spot sheet fit; the
/// single-face classical/learned proposers behind the arbitration
/// gate), and these tests pin WHICH path serves which face type
/// and mode, so the wrapper cannot change the routing silently:
///
/// - multi-spot faces always take the sheet-level joint fit, never
///   the single-face proposers — even when a learned estimator is
///   armed;
/// - single-spot faces in Auto mode take the arbitrated chain
///   (both proposers through the verify/refine gate);
/// - the forced modes keep the single chain, where the learned
///   estimator short-circuits on success (the documented forced-
///   mode behavior, distinct from Auto's arbitration).
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/rim_estimator.dart';
import 'package:upshot/recognition/sheet_calibration.dart';
import 'package:upshot/ui/photo_scoring_view.dart';
import 'package:upshot/ui/settings_controller.dart';

import '../recognition/synthetic_face.dart';

/// Records the result type of every work closure the view runs —
/// the routing oracle. Runs the work inline (widget tests cannot
/// host the app's real isolates).
class _RecordingRunner {
  final List<String> kinds = [];

  Future<T> call<T>(FutureOr<T> Function() work) async {
    final result = await Future.sync(work);
    kinds.add(switch (result) {
      SheetEstimateResult() => 'sheet',
      ArbitratedCalibrationResult() => 'arbitrated',
      AutoCalibrationResult() => 'single',
      _ => 'other',
    });
    return result;
  }
}

/// An engine that finds nothing, successfully — recognition
/// completes without proposals, which is all the routing tests
/// need after calibration.
class _NoopEngine implements ArrowRecognitionEngine {
  const _NoopEngine();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// A learned estimator that declines — the model-asset-absent
/// production path. Arming the learned seam with it pins that the
/// routing never consults it where it should not, without
/// depending on a particular inference result.
class _DecliningRimEstimator implements RimEstimator {
  const _DecliningRimEstimator();

  @override
  RimEstimate estimate(img.Image photo) =>
      const RimEstimate(failureReason: 'no model asset in tests');
}

// ignore: avoid_classes_with_only_static_members
class _Fixtures {
  static final singlePhoto = paintedFacePhotoBytes(metricFace122);
  static final sheetPhoto = paintedSheetPhotoBytes(face40Triple);
}

Widget _harness(PhotoScoringView view) => MaterialApp(
  localizationsDelegates: appLocalizationDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(
    body: Center(child: SizedBox(width: 400, height: 400, child: view)),
  ),
);

PhotoScoringView _view(
  CalibrationMode mode, {
  required _RecordingRunner runner,
  TargetFace face = metricFace122,
  Uint8List? photo,
  bool armLearned = false,
}) => PhotoScoringView(
  photoBytes: photo ?? _Fixtures.singlePhoto,
  face: face,
  currentArrows: const [],
  knownHoles: const [],
  knownHolesForRecognition: const [],
  remainingArrows: 6,
  engine: const _NoopEngine(),
  calibrationMode: mode,
  learnedRim: armLearned ? const _DecliningRimEstimator() : null,
  runWork: runner.call,
  onArrow: (_, _, _, _, _, _) {},
);

void main() {
  testWidgets('a multi-spot face routes to the sheet fit', (tester) async {
    final runner = _RecordingRunner();
    await tester.pumpWidget(
      _harness(
        _view(
          CalibrationMode.auto,
          runner: runner,
          face: face40Triple,
          photo: _Fixtures.sheetPhoto,
          armLearned: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The sheet-level joint fit serves multi-spot faces, and the
    // single-face proposers never run — not the arbitration, not
    // the learned estimator it would carry, even armed.
    expect(runner.kinds, isNotEmpty);
    expect(runner.kinds.first, 'sheet');
    expect(runner.kinds, isNot(contains('arbitrated')));
    expect(runner.kinds, isNot(contains('single')));
  });

  testWidgets('a single-spot face in Auto routes to the arbitrated chain', (
    tester,
  ) async {
    final runner = _RecordingRunner();
    await tester.pumpWidget(
      _harness(_view(CalibrationMode.auto, runner: runner)),
    );
    await tester.pumpAndSettle();

    // Both proposers behind the verify/refine gate: the result the
    // candidate contract will wrap is the arbitrated one.
    expect(runner.kinds.first, 'arbitrated');
    expect(runner.kinds, isNot(contains('sheet')));
  });

  // One testWidgets per mode: the post-frame auto-calibration
  // kickoff does not survive being re-pumped inside a single
  // testWidgets body, and per-mode tests name their subject.
  void singleChainRoutes(CalibrationMode mode) {
    testWidgets('the forced $mode mode keeps the single chain', (tester) async {
      final runner = _RecordingRunner();
      await tester.pumpWidget(
        _harness(_view(mode, runner: runner, armLearned: true)),
      );
      await tester.pumpAndSettle();

      // One chain, classical stages (the armed learned estimator
      // declines, falling through as documented) — the A/B seam
      // the arbitration replaced for Auto but keeps for forcing.
      expect(runner.kinds, isNotEmpty, reason: '$mode');
      expect(runner.kinds.first, 'single', reason: '$mode');
      expect(runner.kinds, isNot(contains('sheet')), reason: '$mode');
      expect(runner.kinds, isNot(contains('arbitrated')), reason: '$mode');
    });
  }

  singleChainRoutes(CalibrationMode.contour);
  singleChainRoutes(CalibrationMode.neural);
}
