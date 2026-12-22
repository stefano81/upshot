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
