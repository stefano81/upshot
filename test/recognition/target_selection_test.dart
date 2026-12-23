/// #63's target selection: the scorer, the seam, and the relax
/// paths, on painted multi-target photos — the verified field
/// failure in miniature (a 3-spot sheet's bigger spots vs a smaller
/// 10-zone single under a single-face selection).
library;

import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart'
    show faceCalibrationWork, recognitionWork;
import 'package:upshot/recognition/layout_check.dart' show LayoutVerdict;
import 'package:upshot/recognition/ring_homography.dart';
import 'package:upshot/recognition/target_selection.dart';

import 'synthetic_face.dart';

/// The boss behind every fixture.
final _boss = img.ColorRgb8(112, 102, 92);

/// The mixed-content field case: a vertical 3-spot sheet filling
/// the left of the frame at close range (its spot contours — rim
/// fragments and ring circles — are the largest plausible contours
/// in the photo), a smaller 10-zone single on the right. The
/// sheet's paper runs out of frame so no paper outline competes.
/// Returns the photo and the single's painted center, photo pixels.
(img.Image, (double, double)) _sheetAndSinglePhoto() {
  final canvas = img.Image(width: 1300, height: 800, numChannels: 3);
  img.fillRect(canvas, x1: 0, y1: 0, x2: 1299, y2: 799, color: _boss);
  final sheet = paintSheet(face40Triple, cmToPx: 22);
  img.compositeImage(canvas, sheet, dstX: -14, dstY: -326);
  const singleCenter = (924.0, 399.0);
  final single = paintFace(face40Single, resolution: 150);
  img.compositeImage(
    canvas,
    single,
    dstX: (singleCenter.$1 - single.width / 2).round(),
    dstY: (singleCenter.$2 - single.height / 2).round(),
  );
  return (img.decodeJpg(img.encodeJpg(canvas, quality: 92))!, singleCenter);
}

/// The sheet alone — no target of the selected single-face type
/// exists in frame.
img.Image _sheetOnlyPhoto() {
  final canvas = img.Image(width: 1300, height: 800, numChannels: 3);
  img.fillRect(canvas, x1: 0, y1: 0, x2: 1299, y2: 799, color: _boss);
  final sheet = paintSheet(face40Triple, cmToPx: 22);
  img.compositeImage(canvas, sheet, dstX: -14, dstY: -326);
  return img.decodeJpg(img.encodeJpg(canvas, quality: 92))!;
}

/// Two same-type singles, symmetric about the canvas center and of
/// equal size — the same-type multiplicity the prior cannot break.
img.Image _twoSinglesPhoto() {
  final canvas = img.Image(width: 1300, height: 800, numChannels: 3);
  img.fillRect(canvas, x1: 0, y1: 0, x2: 1299, y2: 799, color: _boss);
  for (final center in const [(430.0, 400.0), (870.0, 400.0)]) {
    final single = paintFace(face40Single, resolution: 150);
    img.compositeImage(
      canvas,
      single,
      dstX: (center.$1 - single.width / 2).round(),
      dstY: (center.$2 - single.height / 2).round(),
    );
  }
  return img.decodeJpg(img.encodeJpg(canvas, quality: 92))!;
}

double _faceDistance(Homography homography, double x, double y) {
  final point = homography.apply(x, y);
  return math.sqrt(point.$1 * point.$1 + point.$2 * point.$2);
}

void main() {
  test('the selection picks the single over bigger wrong-type spots', () {
    final (photo, singleCenter) = _sheetAndSinglePhoto();
    final selection = selectTarget(photo, face40Single);

    expect(selection.relaxed, isFalse);
    expect(selection.ambiguous, isFalse);
    final winner = selection.candidates[selection.winner];
    expect(winner.typeVerdict, LayoutVerdict.pass);
    expect((winner.x - singleCenter.$1).abs(), lessThan(20));
    expect((winner.y - singleCenter.$2).abs(), lessThan(20));
    // The sheet's spots were enumerated and eliminated by type —
    // the single-vs-spot confusion the scorer exists to fix.
    expect(
      selection.candidates
          .where((c) => c.typeVerdict == LayoutVerdict.mismatch)
          .isNotEmpty,
      isTrue,
    );
  });

  test("today's lock lands on a spot; the seam re-aims the chain", () {
    final (photo, singleCenter) = _sheetAndSinglePhoto();

    // Today: the largest plausible contour is a sheet spot, and
    // the estimator calibrates it — confidently wrong, the exact
    // field failure. The single sits far from that lock's face
    // origin.
    final today = RingHomographyEstimator().estimate(photo);
    expect(today, isNotNull);
    expect(
      _faceDistance(today!, singleCenter.$1, singleCenter.$2),
      greaterThan(0.5),
    );

    // The seam: the chain aims at the selected single instead.
    final result = AutoCalibration().estimate(photo, face40Single);
    expect(result.stage, AutoCalibrationStage.rimContour);
    expect(result.selection?.relaxed, isFalse);
    expect(
      _faceDistance(result.homography!, singleCenter.$1, singleCenter.$2),
      lessThan(0.1),
    );
  });

  test(
    'the selection rides the calibration result across the isolate port',
    () async {
      final (photo, _) = _sheetAndSinglePhoto();
      final bytes = Uint8List.fromList(img.encodeJpg(photo));
      final result = await Isolate.run(
        faceCalibrationWork(bytes, face40Single),
      );
      expect(result, isNotNull);
      expect(result!.homography, isNotNull);
      expect(result.selection, isNotNull);
      expect(result.selection!.relaxed, isFalse);
      expect(
        result.selection!.candidates[result.selection!.winner].typeVerdict,
        LayoutVerdict.pass,
      );
    },
  );

  test('same-type multiplicity the prior cannot break reads ambiguous', () {
    final photo = _twoSinglesPhoto();
    final selection = selectTarget(photo, face40Single);

    // Both singles pass; the priors tie — the one-tap question's
    // case. The winner is still one of them (the question refines,
    // the seam does not guess past the tie).
    expect(selection.relaxed, isFalse);
    expect(selection.ambiguous, isTrue);
    expect(selection.margin, 0.0);
    expect(
      selection.candidates[selection.winner].typeVerdict,
      LayoutVerdict.pass,
    );
  });

  test('no target of the selected type relaxes to today', () {
    final photo = _sheetOnlyPhoto();
    final selection = selectTarget(photo, face40Single);

    // Every enumerated region mismatches the 10-zone table: no
    // survivor, no winner — the chain must run exactly as it
    // would without the seam.
    expect(selection.relaxed, isTrue);
    expect(selection.winner, -1);
    expect(selection.candidates, isNotEmpty);

    // The chain's behavior is unchanged: the relaxed seam locks
    // the largest contour just like the bare estimator (here, a
    // spot — #62's gate rejects it downstream, which is the
    // retype chain's to own).
    final withSeam = AutoCalibration().estimate(photo, face40Single);
    final bare = RingHomographyEstimator().estimate(photo);
    expect(withSeam.selection?.relaxed, isTrue);
    expect(withSeam.homography, isNotNull);
    if (bare != null && withSeam.homography != null) {
      expect(withSeam.homography!.matrix, bare.matrix);
    }
  });

  test('the selected single flows through recognition end to end', () async {
    // The full measure: the seam's calibration survives #62's gate
    // in recognitionWork — the wrong lock would abort the run.
    final (photo, _) = _sheetAndSinglePhoto();
    final bytes = Uint8List.fromList(img.encodeJpg(photo));
    final calibration = await Isolate.run(
      faceCalibrationWork(bytes, face40Single),
    );
    expect(calibration?.homography, isNotNull);
    final result = await Isolate.run(
      recognitionWork(
        bytes: bytes,
        face: face40Single,
        engine: const _NoopEngine(),
        spotHomographies: [calibration!.homography!],
      ),
    );
    expect(result.checks.single.verdict.name, anyOf('pass', 'cantVerify'));
  });

  test('selectSheetTarget: two equidistant sheets ask (#102)', () {
    final (photo, candidates) = _twoPaintedSheets();
    final result = selectSheetTarget(
      photo,
      face40Triple,
      hypotheses: [_sheetOf(0, 1, 2), _sheetOf(3, 4, 5)],
      candidates: candidates,
    );
    expect(result.relaxed, isFalse);
    expect(result.ambiguous, isTrue);
    expect(result.candidates, hasLength(2));
    // Both readings are real sheets — same tier, mirrored centroids.
    expect(result.candidates.every((c) => c.typeScore == 1.0), isTrue);
    expect(result.candidates[0].x, closeTo(400, 1));
    expect(result.candidates[1].x, closeTo(1200, 1));
  });

  test('selectSheetTarget: strict-min — a non-spot rim drags its sheet '
      'below the true one (#102)', () {
    final (photo, candidates) = _twoPaintedSheets();
    // The decoy hypothesis reads B's top and middle rims plus the
    // background decoy as its third spot: whatever the decoy's
    // verdict, the composition takes the WORST rim's tier.
    final result = selectSheetTarget(
      photo,
      face40Triple,
      hypotheses: [_sheetOf(0, 1, 2), _sheetOf(3, 4, 6)],
      candidates: candidates,
    );
    expect(result.relaxed, isFalse);
    expect(result.ambiguous, isFalse);
    expect(result.winnerPoolIndex, 0);
    expect(result.candidates[0].typeScore, 1.0);
    expect(result.candidates[1].typeScore, lessThan(1.0));
  });

  test('selectSheetTarget: a sheet speaks once — equivalents and '
      'fragments dedup, original indices survive (#102)', () {
    final (photo, candidates) = _twoPaintedSheets();
    // A rotational equivalent of sheet A (same rims, permuted spots)
    // and a fragment of A (two of its rims) both collapse into A's
    // single candidate; the scored pool keeps one entry per distinct
    // sheet, and every poolIndex still points into the original
    // enumeration the question's pick indexes.
    final equivalent = SheetHypothesis(
      assignment: const {0: 2, 1: 1, 2: 0},
      similarity: const SheetSimilarity(-1, 0, 1, 0, 0),
      residual: 0,
    );
    final fragment = _sheetOf(0, 1);
    final result = selectSheetTarget(
      photo,
      face40Triple,
      hypotheses: [equivalent, _sheetOf(0, 1, 2), fragment, _sheetOf(3, 4, 6)],
      candidates: candidates,
    );
    expect(result.candidates, hasLength(2));
    // The equivalent arrived first, so it speaks for sheet A.
    expect(result.candidates[0].poolIndex, 0);
    expect(result.candidates[0].x, closeTo(400, 1));
    expect(result.candidates[1].poolIndex, 3);
    expect(result.winnerPoolIndex, 0);
    expect(result.ambiguous, isFalse);
  });
}

/// An engine that finds nothing — the recognition run's arrow
/// output is not this test's subject; surviving the layout gate is.
class _NoopEngine implements ArrowRecognitionEngine {
  const _NoopEngine();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// #102's sheet scorer, unit level: hand-placed rim candidates over
/// two painted sheets — real spots, real type verdicts, hypotheses
/// fully controlled. The estimate-level mixed-frame tests (sheet
/// calibration) cover the enumeration and the composed system; these
/// pin the scorer's rules: strict-min composition, the sheet dedup,
/// the equidistant ask, and the original-index contract the
/// question's pick relies on.
(img.Image, Map<int, RimCandidate>) _twoPaintedSheets() {
  // Two vertical 3-spot sheets mirrored about the canvas center:
  // spot columns at x=400 and x=1200, spots at y=330/750/1170. The
  // painter's cmToPx = 20 puts adjacent spot centers 2.1 rim radii
  // apart (420 px), each rim 200 px in radius — the real flow's
  // proportions, so the zone measurement has resolution to speak.
  const cmToPx = 20.0;
  final canvas = img.Image(width: 1600, height: 1500, numChannels: 3);
  img.fillRect(canvas, x1: 0, y1: 0, x2: 1599, y2: 1499, color: _boss);
  final sheet = paintSheet(face40Triple, cmToPx: cmToPx);
  // The painted sheet centers its spot column at its own midline;
  // the middle spot sits at the sheet's vertical center.
  final halfWidth = sheet.width / 2;
  final halfHeight = sheet.height / 2;
  for (final columnX in [400.0, 1200.0]) {
    img.compositeImage(
      canvas,
      sheet,
      dstX: (columnX - halfWidth).round(),
      dstY: (750 - halfHeight).round(),
    );
  }
  RimCandidate spot(double x, double y) => RimCandidate(
    ellipse: cv.RotatedRect(cv.Point2f(x, y), (400, 400), 0),
    area: 125660,
  );
  // A background decoy: an ellipse over plain boss — not a spot,
  // whatever the zone measurement says about it (mismatch or
  // can't-verify), its verdict is not a pass.
  final decoy = RimCandidate(
    ellipse: cv.RotatedRect(cv.Point2f(800, 200), (400, 400), 0),
    area: 125660,
  );
  return (
    canvas,
    {
      0: spot(400, 330),
      1: spot(400, 750),
      2: spot(400, 1170),
      3: spot(1200, 330),
      4: spot(1200, 750),
      5: spot(1200, 1170),
      6: decoy,
    },
  );
}

/// A full-sheet hypothesis over candidate indices [a], [b], [c].
SheetHypothesis _sheetOf(int a, int b, [int? c]) => SheetHypothesis(
  assignment: {0: a, 1: b, 2: ?c},
  similarity: const SheetSimilarity(1, 0, 1, 0, 0),
  residual: 0,
);
