import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/calibration_agreement.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/layout_check.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/learned_rim.dart';
import 'package:upshot/recognition/ring_edge_evidence.dart';
import 'package:upshot/recognition/sheet_calibration.dart';

import 'synthetic_face.dart';

/// An engine that finds nothing, successfully — plain data, so the
/// isolate send accepts it the way the real engines (const configs)
/// are accepted.
class _NoopEngine implements ArrowRecognitionEngine {
  const _NoopEngine();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// An engine that counts its releases and optionally throws.
class _ReleasableEngine implements ArrowRecognitionEngine, ReleasableEngine {
  _ReleasableEngine({this.fails = false});

  final bool fails;
  int releases = 0;

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      fails ? throw StateError('boom') : const [];

  @override
  void release() => releases++;
}

/// A calibration mapping the photo square onto itself.
Homography _identityHomography() => Homography.fromPointPairs([
  for (final (x, y) in [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0), (0.0, 100.0)])
    HomographyPointPair(photoX: x, photoY: y, faceX: x, faceY: y),
]);

void main() {
  // The send is the test. The app's default runner pushes these
  // closures through Isolate.run; a closure built in a scope whose
  // sibling closures capture `this` (any State method with a
  // setState callback) makes that send throw "object is
  // unsendable" before a line of work runs. Plain test()s, not
  // testWidgets, because fake-async cannot host real isolates.
  final bytes = Uint8List.fromList(
    img.encodeJpg(img.Image(width: 40, height: 40)),
  );

  test('calibration work survives the isolate send', () async {
    final sheet = await Isolate.run(sheetCalibrationWork(bytes, face40Triple));
    final spot = await Isolate.run(faceCalibrationWork(bytes, metricFace122));
    // However a blank photo is judged — rejected, most likely — the
    // closures must come back with a verdict, not die at the send.
    expect(sheet, isA<SheetEstimateResult>());
    expect(spot, isA<AutoCalibrationResult>());
  });

  test('the learned rim estimator survives the isolate send', () async {
    final estimator = LearnedRimEstimator(
      inference: (_, _) => [
        256 / 511, 0, // top
        509.44 / 511, 256 / 511, // right
        256 / 511, 499.2 / 511, // bottom
        0, 256 / 511, // left
      ],
    );
    final result = await Isolate.run(
      faceCalibrationWork(bytes, metricFace122, learned: estimator),
    );
    expect(result, isA<AutoCalibrationResult>());
    expect(result!.stage, AutoCalibrationStage.learnedRim);
    expect(result.homography, isNotNull);
  });

  test('arbitrated calibration work survives the isolate send', () async {
    final estimator = LearnedRimEstimator(
      inference: (_, _) => [
        256 / 511, 0, // top
        509.44 / 511, 256 / 511, // right
        256 / 511, 499.2 / 511, // bottom
        0, 256 / 511, // left
      ],
    );
    final result = await Isolate.run(
      arbitratedCalibrationWork(bytes, metricFace122, learned: estimator),
    );
    expect(result, isA<ArbitratedCalibrationResult>());
    expect(result!.candidates, hasLength(2));
    expect(result.winner, isNotNull);
    expect(result.winner!.stage, AutoCalibrationStage.learnedRim);
    expect(result.homography, isNotNull);
  });

  test(
    'arbitrated calibration without the model runs classical alone',
    () async {
      final result = await Isolate.run(
        arbitratedCalibrationWork(bytes, metricFace122),
      );
      expect(result, isA<ArbitratedCalibrationResult>());
      expect(result!.candidates, hasLength(1));
      expect(
        result.candidates.single.stage,
        isNot(AutoCalibrationStage.learnedRim),
      );
    },
  );

  test('the learned conic proposer survives the isolate send', () async {
    // A net that sees no rings: the candidate declines with its
    // reason and the classical chain stands.
    final evidence = RingEdgeEvidence(
      photoInference: (_, size) => Float32List(size * size ~/ 4 * 5),
      faceInference: (_, size) => Float32List(size * size ~/ 4 * 5),
    );
    final result = await Isolate.run(
      arbitratedCalibrationWork(bytes, metricFace122, learnedConic: evidence),
    );
    expect(result!.candidates, hasLength(2));
    final conic = result.candidates.last;
    expect(conic.stage, AutoCalibrationStage.learnedConic);
    expect(conic.homography, isNull);
    expect(conic.failureReason, contains('no transform'));
    expect(result.winner?.stage, isNot(AutoCalibrationStage.learnedConic));
  });

  group('pickCalibrationWinner', () {
    Homography circleHomography(double cx, double cy, double r) =>
        Homography.fromPointPairs([
          HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
          HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
          HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
          HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
        ]);
    CalibrationCandidate classical({
      bool accepted = true,
      double scale = 0,
      SpotLayoutVerdict? verdict,
      Homography? homography,
    }) => CalibrationCandidate(
      stage: AutoCalibrationStage.rimContour,
      homography: homography ?? circleHomography(200, 200, 100),
      accepted: accepted,
      refinementScaleError: scale,
      verdict: verdict,
    );
    CalibrationCandidate neural({
      bool accepted = true,
      double scale = 0,
      SpotLayoutVerdict? verdict,
      Homography? homography,
    }) => CalibrationCandidate(
      stage: AutoCalibrationStage.learnedRim,
      homography: homography ?? circleHomography(200, 200, 100),
      accepted: accepted,
      refinementScaleError: scale,
      verdict: verdict,
    );

    test('no candidates → null', () {
      expect(pickCalibrationWinner(const []), isNull);
    });

    test('one accepted → it', () {
      expect(
        pickCalibrationWinner([classical(accepted: false), neural()])?.stage,
        AutoCalibrationStage.learnedRim,
      );
    });

    test('both accepted → the one needing less refinement', () {
      expect(
        pickCalibrationWinner([classical(scale: 0.1), neural(scale: 0.02)])
            ?.stage,
        AutoCalibrationStage.learnedRim,
      );
      expect(
        pickCalibrationWinner([classical(scale: 0.01), neural(scale: 0.1)])
            ?.stage,
        AutoCalibrationStage.rimContour,
      );
    });

    test('both accepted → a pass outranks a can\'t-verify', () {
      expect(
        pickCalibrationWinner([
          classical(scale: 0, verdict: SpotLayoutVerdict.cantVerify),
          neural(scale: 0.1, verdict: SpotLayoutVerdict.pass),
        ])?.stage,
        AutoCalibrationStage.learnedRim,
      );
    });

    test('both accepted, equal correction → the classical incumbent', () {
      expect(
        pickCalibrationWinner([neural(), classical()])?.stage,
        AutoCalibrationStage.rimContour,
      );
    });

    test('neither accepted → the classical candidate', () {
      expect(
        pickCalibrationWinner([
          neural(accepted: false),
          classical(accepted: false),
        ])?.stage,
        AutoCalibrationStage.rimContour,
      );
    });

    test('agreeing accepted candidates carry no conflict flag', () {
      // Both accepted, geometry within the tolerance (locks one
      // pixel apart): today's selection, unflagged — the policy
      // changes nothing for agreeing candidates.
      expect(
        pickCalibrationWinner([
          classical(homography: circleHomography(200, 200, 100)),
          neural(homography: circleHomography(200, 200, 101)),
        ])?.geometricDisagreement,
        isNull,
      );
    });

    test('contested accepted candidates are flagged, never silent', () {
      // The dim-photo case the policy exists for: both read
      // can't-verify (both accepted), the transforms disagree
      // beyond the boundary tolerance — the tie-break alone would
      // silently pick one. The winner still emerges (the classical
      // incumbent, by the existing order) but carries the measured
      // conflict for the record.
      final classicalH = circleHomography(200, 200, 100);
      final neuralH = circleHomography(200, 200, 125);
      final winner = pickCalibrationWinner([
        classical(
          homography: classicalH,
          verdict: SpotLayoutVerdict.cantVerify,
        ),
        neural(homography: neuralH, verdict: SpotLayoutVerdict.cantVerify),
      ]);
      expect(winner?.stage, AutoCalibrationStage.rimContour);
      expect(winner?.geometricDisagreement, isNotNull);
      expect(
        winner?.geometricDisagreement,
        greaterThan(kCalibrationDisagreementTolerance),
      );
    });

    test('a winner running alone is never flagged', () {
      final winner = pickCalibrationWinner([
        neural(accepted: false),
        classical(),
      ]);
      expect(winner?.geometricDisagreement, isNull);
    });

    CalibrationCandidate conic({
      bool accepted = true,
      double scale = 0,
      SpotLayoutVerdict? verdict,
      Homography? homography,
    }) => CalibrationCandidate(
      stage: AutoCalibrationStage.learnedConic,
      homography: homography ?? circleHomography(200, 200, 100),
      accepted: accepted,
      refinementScaleError: scale,
      verdict: verdict,
    );

    test('an accepted conic outranks classical candidates', () {
      // The classical winner here has the stronger verdict and no
      // refinement, which would beat a learnedRim challenger.
      expect(
        pickCalibrationWinner([
          classical(verdict: SpotLayoutVerdict.pass),
          conic(scale: 0.1, verdict: SpotLayoutVerdict.cantVerify),
        ])?.stage,
        AutoCalibrationStage.learnedConic,
      );
    });

    test('a conic winner is not contested by classical disagreement', () {
      final winner = pickCalibrationWinner([
        classical(homography: circleHomography(200, 200, 100)),
        conic(homography: circleHomography(200, 200, 107)),
      ]);
      expect(winner?.stage, AutoCalibrationStage.learnedConic);
      expect(winner?.geometricDisagreement, isNull);
    });

    test('a conic that was not accepted never wins', () {
      expect(
        pickCalibrationWinner([
          classical(accepted: false),
          conic(accepted: false),
        ])?.stage,
        AutoCalibrationStage.rimContour,
      );
      expect(
        pickCalibrationWinner([classical(), conic(accepted: false)])?.stage,
        AutoCalibrationStage.rimContour,
      );
    });

    test('only the learned proposer produced → it', () {
      expect(
        pickCalibrationWinner([
          const CalibrationCandidate(
            stage: AutoCalibrationStage.rimContour,
            failureReason: 'no contour',
          ),
          neural(accepted: false),
        ])?.stage,
        AutoCalibrationStage.learnedRim,
      );
    });
  });

  test('the real learned rim inference survives the isolate send', () async {
    if (!liteRtAvailable) return;
    final model = File('assets/models/taskb-regression.litert')
        .readAsBytesSync();
    final estimator = LearnedRimEstimator(
      inference: learnedRimInference(model),
    );
    final result = await Isolate.run(
      faceCalibrationWork(bytes, metricFace122, learned: estimator),
    );
    expect(result, isA<AutoCalibrationResult>());
  });

  test('recognition work survives the isolate send', () async {
    // A field-style face (6 zones, maxValue 6) sits outside the
    // metric color family the #62 layout check verifies, so the
    // check steps aside (cantVerify — proceed by design) whatever
    // the pixels: this test is about the send, and must not lean on
    // the check's tuning. The result type itself crosses the port
    // — candidates and telemetry both.
    final found = await Isolate.run(
      recognitionWork(
        bytes: bytes,
        face: metricFace60.copyWith(maxValue: 6, zoneCount: 6),
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
      ),
    );
    expect(found.candidates, isEmpty);
    // The step-aside reads `skipped` in the telemetry vocabulary,
    // not the can't-verify the check operationalizes it as.
    expect(found.checks, hasLength(1));
    expect(found.checks.single.spot, 0);
    expect(found.checks.single.verdict, SpotLayoutVerdict.skipped);
    expect(found.checks.single.measured, isEmpty);
  });

  group('the measure → correct → re-verify loop (#66)', () {
    // The photo the loop tests warp: a painted 40 cm face,
    // boss-padded, true rim the circle (200, 200, r=100).
    final faceBytes = paintedFacePhotoBytes(
      face40Single,
      rimPx: 100,
      canvasPx: 400,
    );
    Homography rimCircle(double r) => Homography.fromPointPairs([
      HomographyPointPair(photoX: 200, photoY: 200 - r, faceX: 0, faceY: -1),
      HomographyPointPair(photoX: 200 + r, photoY: 200, faceX: 1, faceY: 0),
      HomographyPointPair(photoX: 200, photoY: 200 + r, faceX: 0, faceY: 1),
      HomographyPointPair(photoX: 200 - r, photoY: 200, faceX: -1, faceY: 0),
    ]);

    test('a scale-error mismatch is corrected and proceeds', () async {
      // A rim 15% too large mismatches the layout check on its own
      // (boundary_refine_test.dart pins that half); through the flow,
      // the loop fits the correction, re-rectifies, re-verifies —
      // and the run proceeds instead of aborting.
      final found = await recognitionWork(
        bytes: faceBytes,
        face: face40Single,
        engine: const _NoopEngine(),
        spotHomographies: [rimCircle(115)],
      )();
      expect(found.candidates, isEmpty);
      // The telemetry carries the post-correction verdict: a pass
      // measured through the corrected calibration, all four
      // boundaries readable.
      expect(found.checks.single.verdict, SpotLayoutVerdict.pass);
      expect(
        found.checks.single.measured.keys,
        containsAll(['R', 'B', 'K', 'W']),
      );
    });

    test(
      'the engine is released when the run ends, and when it fails',
      () async {
        final ok = _ReleasableEngine();
        await recognitionWork(
          bytes: faceBytes,
          face: face40Single,
          engine: ok,
          spotHomographies: [rimCircle(115)],
        )();
        expect(ok.releases, 1);

        final failing = _ReleasableEngine(fails: true);
        await expectLater(
          recognitionWork(
            bytes: faceBytes,
            face: face40Single,
            engine: failing,
            spotHomographies: [rimCircle(115)],
          )(),
          throwsA(isA<StateError>()),
        );
        expect(failing.releases, 1);

        // An undecodable photo fails before any spot runs; the
        // contract still holds.
        final undecodable = _ReleasableEngine();
        await expectLater(
          recognitionWork(
            bytes: Uint8List.fromList([1, 2, 3]),
            face: face40Single,
            engine: undecodable,
            spotHomographies: [rimCircle(115)],
          )(),
          throwsA(isA<ArgumentError>()),
        );
        expect(undecodable.releases, 1);
      },
    );

    test('a corrected pass satisfies the derived-spot gate', () async {
      // The gate demands a pass nothing has measured; a correction
      // the re-check fully verifies is exactly that measurement.
      final found = await recognitionWork(
        bytes: faceBytes,
        face: face40Single,
        engine: const _NoopEngine(),
        spotHomographies: [rimCircle(115)],
        requireLayoutPass: [true],
      )();
      expect(found.candidates, isEmpty);
    });

    test('a mismatch relaxed to can\'t-verify is kept, not thrown', () async {
      // The field's borderline class (PXL_20261220_153624862): a
      // rim ~20% small displaces the readable boundaries into a
      // mismatch, and the photo's white zone is too dim to read —
      // before or after the correction. The correction moves every
      // readable boundary onto its expected position; the re-check
      // then honestly can't verify the unreadable one. That is an
      // improvement (the wrongness is gone, nothing was blinded),
      // so the run proceeds instead of aborting into recovery.
      final dimWhiteBytes = () {
        final painted = paintFace(face40Single, resolution: 200);
        // Repaint the white 2/1 annulus (0.8-1.0 of the face radius)
        // boss-tan — unclassifiable, like a shaded white zone.
        final r = (painted.width - 1) / 2;
        img.fillCircle(
          painted,
          x: 100,
          y: 100,
          radius: r.round(),
          color: img.ColorRgb8(112, 102, 92),
        );
        for (final (fraction, zone) in [
          (0.8, 7),
          (0.6, 5),
          (0.4, 3),
          (0.2, 1),
        ]) {
          img.fillCircle(
            painted,
            x: 100,
            y: 100,
            radius: (fraction * r).ceil(),
            color: zoneColor(face40Single, zone),
          );
        }
        final photo = img.Image(width: 400, height: 400, numChannels: 3);
        img.fillRect(
          photo,
          x1: 0,
          y1: 0,
          x2: 399,
          y2: 399,
          color: img.ColorRgb8(112, 102, 92),
        );
        img.compositeImage(photo, painted, dstX: 100, dstY: 100);
        return Uint8List.fromList(img.encodeJpg(photo));
      }();
      final found = await recognitionWork(
        bytes: dimWhiteBytes,
        face: face40Single,
        engine: const _NoopEngine(),
        spotHomographies: [rimCircle(120)],
      )();
      expect(found.candidates, isEmpty);
      // Relaxed, not rescued: the kept verdict is the honest
      // can't-verify (the white boundary too dim to read).
      expect(found.checks.single.verdict, SpotLayoutVerdict.cantVerify);
      expect(found.checks.single.measured.containsKey('W'), isFalse);
    });

    test('a correction that does not improve is dropped', () async {
      // A face whose center reads black (a torn-out center, say)
      // through the TRUE calibration: boundaries sit where they
      // should, so the fitter's scale is 1 and the re-check reads
      // the same black center — no improvement, no adoption, and
      // the mismatch aborts exactly as it would without the loop.
      final tornBytes = () {
        final painted = paintFace(face40Single, resolution: 200);
        img.fillCircle(
          painted,
          x: 100,
          y: 100,
          radius: 20,
          color: img.ColorRgb8(24, 24, 24),
        );
        final photo = img.Image(width: 400, height: 400, numChannels: 3);
        img.fillRect(
          photo,
          x1: 0,
          y1: 0,
          x2: 399,
          y2: 399,
          color: img.ColorRgb8(112, 102, 92),
        );
        img.compositeImage(photo, painted, dstX: 100, dstY: 100);
        return Uint8List.fromList(img.encodeJpg(photo));
      }();
      await expectLater(
        recognitionWork(
          bytes: tornBytes,
          face: face40Single,
          engine: const _NoopEngine(),
          spotHomographies: [rimCircle(100)],
        )(),
        throwsA(
          isA<LayoutMismatchException>()
              .having((e) => e.result.reason, 'reason', contains('center'))
              // The aborting run's telemetry rides the exception —
              // the mismatch verdict the degraded record carries.
              .having((e) => e.checks, 'checks', hasLength(1))
              .having(
                (e) => e.checks.single.verdict,
                'verdict',
                SpotLayoutVerdict.mismatch,
              ),
        ),
      );
    });
  });

  group('the derived-spot gate (#62)', () {
    // A featureless mid-gray photo rectifies to nothing
    // classifiable: the check's can't-verify case.
    final grayBytes = () {
      final photo = img.Image(width: 400, height: 400, numChannels: 3);
      img.fillRect(
        photo,
        x1: 0,
        y1: 0,
        x2: 399,
        y2: 399,
        color: img.ColorRgb8(128, 128, 128),
      );
      return Uint8List.fromList(img.encodeJpg(photo));
    }();

    test(
      'an unconfirmed spot must earn a pass; can\'t-verify fails it',
      () async {
        await expectLater(
          recognitionWork(
            bytes: grayBytes,
            face: metricFace122,
            engine: const _NoopEngine(),
            spotHomographies: [_identityHomography()],
            requireLayoutPass: [true],
          )(),
          throwsA(
            isA<LayoutMismatchException>()
                .having(
                  (e) => e.toString(),
                  'toString',
                  contains('derived calibration unverifiable'),
                )
                // The gate's abort carries the unconfirmed spot's
                // verdict: can't-verify, the reason it fired.
                .having(
                  (e) => e.checks.single.verdict,
                  'verdict',
                  SpotLayoutVerdict.cantVerify,
                ),
          ),
        );
      },
    );

    test('a measured spot tolerates can\'t-verify, as before', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
        requireLayoutPass: [false],
      )();
      expect(found.candidates, isEmpty);
      expect(found.checks.single.verdict, SpotLayoutVerdict.cantVerify);
      // The dimness proxy: a featureless gray rectifies to nothing
      // classifiable — the share the record carries.
      expect(found.checks.single.unclassifiableShare, greaterThan(0.5));
      expect(found.checks.single.measured, isEmpty);
    });

    test('the default flags no spot — existing callers unchanged', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
      )();
      expect(found.candidates, isEmpty);
    });

    test('a flag past the list\'s end reads as false', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
        requireLayoutPass: [],
      )();
      expect(found.candidates, isEmpty);
    });
  });

  group(
    'verifySpotCalibration — the composed measure → correct → re-verify loop',
    () {
      // #184's characterization: the loop the accept gate and the
      // arbitration share, pinned end-to-end on the painted face —
      // the correction applied and reported, the scale ceiling, and
      // the relax-on-failure property (an uncorrectable calibration
      // is judged exactly as without the loop).
      final photo = img.decodeImage(
        paintedFacePhotoBytes(face40Single, rimPx: 100, canvasPx: 400),
      )!;
      Homography circleLock(
        double cx,
        double cy,
        double r,
      ) => Homography.fromPointPairs([
        HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
        HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
        HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
        HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
      ]);

      test(
        'a scale-displaced lock is corrected, and the correction is reported',
        () {
          // The rim locked 15% too large — the field's uniform scale
          // error. The loop corrects it: the verdict passes, the
          // arbitration's "less correction needed" signal carries the
          // injected magnitude, and the run record keeps the
          // PROPOSER's homography (refinement stays a detection-time
          // correction, never a rewritten candidate).
          final wrong = circleLock(200, 200, 115);
          final verification = verifySpotCalibration(
            photo,
            face40Single,
            wrong,
            resolution: 512,
            spot: 0,
          );
          expect(
            verification.layout.verdict,
            LayoutVerdict.pass,
            reason: verification.layout.reason,
          );
          expect(verification.accepted, isTrue);
          expect(verification.refinementScaleError, closeTo(0.15, 0.03));
          // The candidate the run record keeps is the proposer's, not
          // the refined transform.
          expect(verification.homography.matrix, wrong.matrix);
          // rectifiedHomography is the transform that actually produced
          // the rectified image: the refined one here, not the proposer.
          expect(
            verification.rectifiedHomography.matrix,
            isNot(equals(wrong.matrix)),
          );
          final reproduced = rectifyToFace(
            photo,
            verification.rectifiedHomography,
            resolution: 512,
          );
          expect(
            reproduced.getBytes(order: img.ChannelOrder.rgb),
            verification.rectified.getBytes(order: img.ChannelOrder.rgb),
          );
        },
      );

      test('a correction beyond the scale ceiling is not applied', () {
        // The rim locked on an inner ring (r=60 where the rim is
        // 100): the displacement agrees on one scale, but the
        // correction (|s − 1| = 0.4) exceeds the 0.25 ceiling — the
        // candidate is judged as-is, no correction reported.
        final inner = circleLock(200, 200, 60);
        final verification = verifySpotCalibration(
          photo,
          face40Single,
          inner,
          resolution: 512,
          spot: 0,
        );
        expect(verification.refinementScaleError, 0.0);
        expect(verification.layout.verdict, LayoutVerdict.mismatch);
        expect(verification.accepted, isFalse);
        expect(verification.rectifiedHomography.matrix, inner.matrix);
      });

      test('an offset rim lock is left uncorrected (relax on failure)', () {
        // A rim lock 15 px off-center: the boundary displacement is
        // directional, not a single scale — the fitter's null
        // condition. The loop must leave the candidate exactly as
        // the initial check judged it, which is the design's safety
        // property: a correction that cannot help is never forced.
        final offset = circleLock(215, 195, 100);
        final initial = checkLayout(
          rectifyToFace(photo, offset, resolution: 512),
          face40Single,
        );
        final verification = verifySpotCalibration(
          photo,
          face40Single,
          offset,
          resolution: 512,
          spot: 0,
        );
        expect(verification.refinementScaleError, 0.0);
        expect(
          verification.layout.verdict,
          initial.verdict,
          reason: '${initial.reason} → ${verification.layout.reason}',
        );
        expect(verification.rectifiedHomography.matrix, offset.matrix);
      });
    },
  );
}
