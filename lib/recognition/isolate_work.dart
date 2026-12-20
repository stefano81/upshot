/// The photo-scoring work that runs in a background isolate, built
/// where nothing unsendable can leak into it.
///
/// `Isolate.run` sends the work closure across a port, and the send
/// refuses anything rooted in the widget tree. The trap: Dart gives
/// every closure created in the same method scope one shared
/// context, so a closure that only reads its locals still carries
/// `this` when any sibling closure in that method — a `setState`
/// callback, say — needs it. Work closures written inline in the
/// State's methods therefore drag the element tree along, and the
/// isolate dies at spawn with "object is unsendable".
///
/// Building them here — top level, from arguments alone — is the
/// guarantee. The view hands these to its runner instead of writing
/// the closures inline; a test pins the contract by sending each
/// builder's closure through a real `Isolate.run`.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import '../photos/homography.dart';
import '../photos/rectify.dart';
import 'auto_calibration.dart';
import 'engine.dart';
import 'layout_check.dart';
import 'sheet_calibration.dart';

/// Multi-spot calibration: the sheet-level joint fit — every rim
/// matched to the printed layout, unseen spots placed from it.
FutureOr<SheetEstimateResult?> Function() sheetCalibrationWork(
  Uint8List bytes,
  TargetFace face,
) => () {
  final photo = img.decodeImage(bytes);
  return photo == null
      ? null
      : const SheetCalibrationEstimator().estimate(photo, face);
};

/// Single-spot calibration: the homography from the face's rings.
FutureOr<AutoCalibrationResult?> Function() faceCalibrationWork(
  Uint8List bytes,
  TargetFace face,
) => () {
  final photo = img.decodeImage(bytes);
  return photo == null ? null : const AutoCalibration().estimate(photo, face);
};

/// Recognition: decode once, rectify per spot, run the engine per
/// rectified spot. The engines are spot-agnostic (they see one
/// rectified spot); the spot index is this loop's to assign.
///
/// [requireLayoutPass] names spots whose calibration nothing has
/// measured — the sheet fit's derived placements (#62's gate): a
/// rim-confirmed or hand-tapped spot tolerates the check's
/// can't-verify, but a spot placed by geometry alone must earn a
/// pass, because an unverifiable derivation is an unconfirmed
/// calibration. Defaults to none (every existing caller), and a
/// list shorter than the spot count reads as false beyond its end.
FutureOr<List<ArrowCandidate>> Function() recognitionWork({
  required Uint8List bytes,
  required TargetFace face,
  required ArrowRecognitionEngine engine,
  required List<Homography> spotHomographies,
  List<bool> requireLayoutPass = const [],
}) => () async {
  final photo = img.decodeImage(bytes);
  if (photo == null) throw ArgumentError('undecodable photo');
  final found = <ArrowCandidate>[];
  for (var spot = 0; spot < spotHomographies.length; spot++) {
    final rectified = rectifyToFace(
      photo,
      spotHomographies[spot],
      resolution: recognitionResolution(face),
    );
    // #62: the rectified face must agree with the selected
    // type before the engine scores it — mismatch aborts the
    // run into the flow's failure path (retype, another
    // target, retake, or recalibrate); too-dim-to-verify
    // proceeds by design, and the verdict is per spot.
    final layout = checkLayout(rectified, face);
    if (layout.verdict == LayoutVerdict.mismatch) {
      throw LayoutMismatchException(spot: spot, result: layout);
    }
    // The derived-spot gate: a spot placed by geometry alone must
    // earn a pass — can't-verify is enough for a rim-confirmed or
    // hand-tapped spot, never for an unconfirmed derivation.
    final requiresPass =
        spot < requireLayoutPass.length && requireLayoutPass[spot];
    if (requiresPass && layout.verdict != LayoutVerdict.pass) {
      throw LayoutMismatchException(
        spot: spot,
        result: layout,
        reason: 'derived calibration unverifiable — ${layout.reason}',
      );
    }
    final spotCandidates = await engine.detectArrows(
      RecognitionImage(image: rectified, face: face),
    );
    found.addAll([
      for (final candidate in spotCandidates)
        ArrowCandidate(
          spot: spot,
          x: candidate.x,
          y: candidate.y,
          confidence: candidate.confidence,
        ),
    ]);
  }
  return found;
};
