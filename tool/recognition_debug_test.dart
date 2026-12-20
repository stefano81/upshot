/// Recognition-pipeline debug harness (tooling, not app code).
///
/// Runs the EXACT app pipeline on a real photo — processPhoto →
/// calibration → rectifyToFace → both engines — and instruments
/// every stage:
///
/// - console numbers, for whoever reads logs (stage-by-stage stats,
///   per-blob filter verdicts, rejection tallies);
/// - annotated images in the output directory, for human eyes
///   (rectified face, response heatmaps, threshold masks, blob
///   verdict overlays, candidate overlays, calibration overlay).
///
/// Usage (native assets only build under `flutter test`):
///
/// ```
/// flutter test tool/recognition_debug_test.dart \
///   --dart-define=PHOTO=debug_photos/target.jpg
/// ```
///
/// Config, all via --dart-define:
/// - PHOTO  (required) path to the photo, relative to the repo root;
/// - FACE   40 | 60 | 80 | 122 | 3spot | 3spot-tri (default 40) —
///          the face being shot. `3spot` is the VERTICAL layout,
///          `3spot-tri` the triangular — the sheet fit matches the
///          PRINTED layout, so the arrangement must match the photo
///          (a vertical template on a triangular photo matches the
///          base pair as a column and derives the third spot into a
///          corner — measured). For pinned-rim CALIB modes the two
///          are identical to the engines (arrow coordinates are
///          spot-local), so CALIB must single out ONE spot's rim;
/// - CALIB  auto (default) | vote | zone | none | rim:cx,cy,r | manual:px,py;px,py;px,py;px,py
///          (rim/manual coordinates are PROCESSED-photo pixels; the manual
///          order is top, right, bottom, left of the outer ring; `auto` runs
///          the chain — contour estimator first, gradient voting second,
///          zone-color radial profile third; `vote`/`zone` force one
///          estimator alone, trace printed either way);
/// - ENGINE dart | opencv | both (default both);
/// - RAW    1 = skip processPhoto (analyze the file as-is);
/// - THRESH override the engines' contrastThreshold;
/// - RES    override the rectification resolution;
/// - OUT    output directory (default `debug_out/<photo basename>`).
///
/// The instrumented passes are verbatim copies of the engine
/// algorithms (peak_engine.dart `_detect`/`_diskZncc`, dart_cv_engine
/// .dart `_detect`/`_blobs`/`_plausible`, open_cv_engine.dart
/// `_detect`, ring_homography.dart `estimate`) plus logging; the real
/// engines run too and their outputs are cross-checked against the
/// instrumented verdicts — a mismatch means the copy drifted and its
/// tables cannot be trusted.
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/dart_cv_engine.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/gradient_voting.dart';
import 'package:upshot/recognition/layout_check.dart';
import 'package:upshot/recognition/noise_prefilter.dart';
import 'package:upshot/recognition/open_cv_engine.dart';
import 'package:upshot/recognition/peak_engine.dart';
import 'package:upshot/recognition/ring_homography.dart';
import 'package:upshot/recognition/sheet_calibration.dart';
import 'package:upshot/recognition/zone_profile.dart';

/// One calibrated spot from the harness's calibration stage: the
/// spot index (candidate tables stamp it), its photo → face-space
/// homography, and how the sheet fit obtained it.
class _CalibratedSpot {
  const _CalibratedSpot(this.spot, this.homography, this.provenance);

  final int spot;
  final Homography homography;
  final String provenance;
}

const _photoPath = String.fromEnvironment('PHOTO');
const _faceArg = String.fromEnvironment('FACE', defaultValue: '40');
const _calibArg = String.fromEnvironment('CALIB', defaultValue: 'auto');
const _engineArg = String.fromEnvironment('ENGINE', defaultValue: 'both');
const _rawArg = String.fromEnvironment('RAW', defaultValue: '');
const _outArg = String.fromEnvironment('OUT', defaultValue: '');
const _threshArg = String.fromEnvironment('THRESH', defaultValue: '');
const _resArg = String.fromEnvironment('RES', defaultValue: '');
const _cannyArg = String.fromEnvironment('CANNY', defaultValue: '80,160');
const _peaksArg = String.fromEnvironment('PEAKS', defaultValue: '1');
const _scoreArg = String.fromEnvironment('SCORE', defaultValue: '0.45');
const _voteQuantileArg = String.fromEnvironment(
  'VOTE_QUANTILE',
  defaultValue: '0.95',
);
const _voteSupportArg = String.fromEnvironment(
  'VOTE_SUPPORT',
  defaultValue: '4',
);
const _voteArcArg = String.fromEnvironment('VOTE_ARC', defaultValue: '0.2');

void main() {
  test('recognition pipeline debug run', () async {
    await _run();
  }, timeout: const Timeout(Duration(minutes: 10)));
}

TargetFace _faceFor(String arg) => switch (arg) {
  '40' => face40Single,
  '60' => metricFace60,
  '80' => metricFace80,
  '122' => metricFace122,
  '3spot' => face40Triple,
  '3spot-tri' => face40TripleTriangle,
  _ => throw ArgumentError(
    'FACE must be 40, 60, 80, 122 or 3spot (got "$arg")',
  ),
};

Future<void> _run() async {
  if (_photoPath.isEmpty) {
    throw ArgumentError(
      'PHOTO is required — see the library docs of this file for usage',
    );
  }
  final face = _faceFor(_faceArg);
  final threshold = _threshArg.isEmpty ? 24.0 : double.parse(_threshArg);
  final resolution = _resArg.isEmpty
      ? recognitionResolution(face)
      : int.parse(_resArg);

  final baseName = _photoPath
      .split(Platform.pathSeparator)
      .last
      .replaceAll(RegExp(r'\.[^.]+$'), '');
  final outDir = Directory(_outArg.isEmpty ? 'debug_out/$baseName' : _outArg)
    ..createSync(recursive: true);
  final files = <String>[];

  void section(String title) =>
      print('\n================ $title ================');

  // -- 1. Load and process --------------------------------------------

  section('1. photo → processPhoto');
  final originalBytes = File(_photoPath).readAsBytesSync();
  print('input: $_photoPath (${originalBytes.length} bytes)');
  final rawDecoded = img.decodeImage(originalBytes);
  if (rawDecoded == null) {
    throw ArgumentError(
      'the pure-Dart image package cannot decode this file '
      '(exactly what processPhoto would reject on-device)',
    );
  }
  print('decoded: ${rawDecoded.width}x${rawDecoded.height}');
  final processedBytes = _rawArg.isEmpty
      ? processPhoto(originalBytes)
      : originalBytes;
  final photo = img.decodeImage(processedBytes)!;
  print(
    'processed: ${photo.width}x${photo.height} '
    '(${processedBytes.length} bytes, RAW=${_rawArg.isNotEmpty})',
  );
  files.add(_save(outDir, '01_photo.png', img.encodePng(photo)));

  // -- 2. Calibration ---------------------------------------------------

  section('2. calibration (${_calibArg.split(':').first})');
  final calibrations = _calibrate(photo, face, outDir, files);

  // -- 3-6. Per-spot pipelines -------------------------------------------
  // One calibration, one pipeline. Single-spot faces and pinned-rim
  // runs use the output root (the established artifact names); a
  // sheet fit fans out into spot0/spot1/spot2 subdirectories.
  final wantDart = _engineArg == 'dart' || _engineArg == 'both';
  final wantOpenCv = _engineArg == 'opencv' || _engineArg == 'both';
  final wantPeak = _engineArg == 'peak' || _engineArg == 'all';
  final spotFiles = <String>[];
  for (final calibration in calibrations) {
    final perSpot = calibrations.length > 1;
    if (perSpot) {
      section(
        'spots ${calibration.spot} (${calibration.provenance}) '
        '— artifacts in spot${calibration.spot}/',
      );
    }
    final spotOut = perSpot
        ? (Directory('${outDir.path}/spot${calibration.spot}')
            ..createSync(recursive: true))
        : outDir;
    final tracked = perSpot ? spotFiles : files;

    // -- 3. Rectify -----------------------------------------------------

    section('3. rectifyToFace (resolution $resolution)');
    final rectified = rectifyToFace(
      photo,
      calibration.homography,
      resolution: resolution,
    );
    tracked.add(_save(spotOut, '02_rectified.png', img.encodePng(rectified)));
    final recognition = RecognitionImage(image: rectified, face: face);
    final hole = recognition.holeDiameterPx;
    final holeArea = math.pi * hole * hole / 4;
    print(
      'hole diameter: ${hole.toStringAsFixed(1)} px, '
      'hole area: ${holeArea.toStringAsFixed(0)} px²',
    );
    _grayStats(rectified);
    // #62's layout check, the same call the flow makes per spot —
    // the harness doubles as the eval rig's verdict column.
    final layout = checkLayout(rectified, face);
    print(
      'layout check: ${layout.verdict.name} — ${layout.reason} '
      '(rate ${(100 * layout.bandMatchRate).round()}%, '
      'unclassifiable ${(100 * layout.unclassifiableShare).round()}%)',
    );

    // -- 4. The real engines --------------------------------------------

    section('4. real engines (contrastThreshold $threshold)');
    // The engines see one rectified spot; this loop stamps the
    // index — the same contract the app's flow applies.
    List<ArrowCandidate> stamped(List<ArrowCandidate> found) => [
      for (final candidate in found)
        ArrowCandidate(
          spot: calibration.spot,
          x: candidate.x,
          y: candidate.y,
          confidence: candidate.confidence,
        ),
    ];

    var dartCandidates = const <ArrowCandidate>[];
    if (wantDart) {
      dartCandidates = stamped(
        await DartCvEngine(contrastThreshold: threshold)
            .detectArrows(recognition),
      );
      print('\nDartCvEngine: ${dartCandidates.length} candidates');
      _printCandidates(dartCandidates);
      tracked.add(
        _save(
          spotOut,
          '09_candidates_dart.png',
          _encodeCandidateOverlay(rectified, dartCandidates, hole),
        ),
      );
    }
    if (wantOpenCv) {
      final cvCandidates = stamped(
        await OpenCvEngine(contrastThreshold: threshold)
            .detectArrows(recognition),
      );
      print('\nOpenCvEngine: ${cvCandidates.length} candidates');
      _printCandidates(cvCandidates);
      tracked.add(
        _save(
          spotOut,
          '10_candidates_opencv.png',
          _encodeCandidateOverlay(rectified, cvCandidates, hole),
        ),
      );
    }

    if (wantPeak) {
      final peakScore = _scoreArg.isEmpty ? 0.45 : double.parse(_scoreArg);
      final peakCandidates = stamped(
        await PeakEngine(
          contrastThreshold: threshold,
          scoreThreshold: peakScore,
        ).detectArrows(recognition),
      );
      print(
        '\nPeakEngine (score $peakScore): ${peakCandidates.length} candidates',
      );
      _printCandidates(peakCandidates);
      tracked.add(
        _save(
          spotOut,
          '15_candidates_peak.png',
          _encodeCandidateOverlay(rectified, peakCandidates, hole),
        ),
      );
    }

    // -- 5. Instrumented Dart pass ----------------------------------------

    section('5. instrumented Dart pass');
    final dartVerdicts = _instrumentedDartPass(
      rectified,
      hole,
      threshold,
      spotOut,
      tracked,
    );
    if (wantDart) {
      _crossCheck('Dart', dartVerdicts, dartCandidates);
    }

    // -- 5b. Instrumented PeakEngine pass -----------------------------------

    if (_peaksArg == '1') {
      section('5b. instrumented PeakEngine pass');
      final peakScore = _scoreArg.isEmpty ? 0.45 : double.parse(_scoreArg);
      final realPeak = stamped(
        await PeakEngine(
          contrastThreshold: threshold,
          scoreThreshold: peakScore,
        ).detectArrows(recognition),
      );
      final instrumentedPeak = _instrumentedPeakPass(
        rectified,
        face,
        hole,
        threshold,
        peakScore,
        spotOut,
        tracked,
      );
      _crossCheckPeak(
        instrumentedPeak,
        realPeak,
        rectified.width,
        rectified.height,
      );
    }

    // -- 6. Instrumented OpenCV pass --------------------------------------

    if (wantOpenCv) {
      section('6. instrumented OpenCV pass');
      _instrumentedOpenCvPass(rectified, hole, threshold, spotOut, tracked);
    }
  }
  files.addAll(spotFiles);

  // -- Manifest ----------------------------------------------------------

  section('artifacts');
  for (final file in files) {
    print('  $file');
  }
  print(
    '\nLook at: 02 (rectified face — is the calibration right?), '
    '07/08 (blob verdicts — do green blobs sit on holes?), '
    '09/10 (final candidates).',
  );
}

// -- Calibration ----------------------------------------------------------

List<_CalibratedSpot> _calibrate(
  img.Image photo,
  TargetFace face,
  Directory outDir,
  List<String> files,
) {
  // All calibration overlays in this routine draw the face's own
  // zone count (5 rings per 3-spot spot, 10 on full faces).
  Uint8List calibOverlay(
    Homography homography, {
    cv.RotatedRect? ellipse,
    FittedEllipse? voteEllipse,
  }) => _encodeCalibOverlay(
    photo,
    homography,
    zoneCount: face.zoneCount,
    ellipse: ellipse,
    voteEllipse: voteEllipse,
  );
  final spec = _calibArg.split(':');
  switch (spec.first) {
    case 'auto':
      // The sheet-level joint fit owns multi-spot faces (#24):
      // every rim matched to the printed layout, unseen spots
      // placed from it, per-spot tables below.
      if (face.spotCount > 1) {
        final sheet = const SheetCalibrationEstimator().estimate(photo, face);
        if (!sheet.accepted) {
          throw StateError(
            'the sheet fit rejected the photo '
            '(${sheet.rejection}) — rerun with CALIB=rim:cx,cy,r '
            'to pin one spot',
          );
        }
        print(
          'sheet: ${sheet.candidateCount} rim candidates; '
          'matched per spot ${sheet.matchedCandidateIndices}; '
          'dropped ${sheet.droppedCandidates}',
        );
        for (var spot = 0; spot < sheet.spots.length; spot++) {
          print(
            'sheet: spot $spot — ${sheet.spots[spot].provenance.name} '
            '(rim candidate ${sheet.matchedCandidateIndices[spot]})',
          );
        }
        files.add(
          _save(
            outDir,
            '11_calib.png',
            _encodeCalibOverlay(
              photo,
              sheet.sheetHomography!,
              zoneCount: face.zoneCount,
              spotHomographies: [
                for (final spot in sheet.spots) spot.homography,
              ],
            ),
          ),
        );
        return [
          for (var spot = 0; spot < sheet.spots.length; spot++)
            _CalibratedSpot(
              spot,
              sheet.spots[spot].homography,
              sheet.spots[spot].provenance.name,
            ),
        ];
      }
      // The chain, mirroring the app: contour estimator first,
      // gradient voting when the contour fails. The replay mirrors
      // ring_homography.dart's estimate() step by step, printing why
      // each stage rejects — and yields the ellipse for the
      // calibration overlay even when both real estimators said no.
      final replay = _ringEstimatorReplay(photo);
      final real = const RingHomographyEstimator().estimate(photo);
      if (real != null) {
        print('real estimator: homography accepted (chain stage 1: contour)');
      } else {
        print(
          'real estimator: REJECTED (see replay reasons above) — '
          'falling through to gradient voting (chain stage 2)',
        );
        final voted = _votingEstimator().estimateDetailed(photo);
        _printVoteTrace(voted);
        if (voted.homography != null) {
          files.add(
            _save(
              outDir,
              '11_calib.png',
              calibOverlay(voted.homography!, voteEllipse: voted.ellipse),
            ),
          );
          return [_CalibratedSpot(0, voted.homography!, 'vote')];
        }
        print('falling through to the zone-color profile (chain stage 3)');
        final zoned = const ZoneProfileEstimator().estimateDetailed(
          photo,
          face,
        );
        _printZoneTrace(zoned);
        if (zoned.homography != null) {
          files.add(
            _save(
              outDir,
              '11_calib.png',
              calibOverlay(zoned.homography!, voteEllipse: zoned.ellipse),
            ),
          );
          return [_CalibratedSpot(0, zoned.homography!, 'zone')];
        }
        if (replay == null) {
          throw StateError(
            'automatic calibration found nothing usable (contour, voting '
            'and zone profile all rejected) — rerun with CALIB=rim:cx,cy,r '
            'or CALIB=manual:px,py;px,py;px,py;px,py',
          );
        }
        print(
          'PROCEEDING with the replay ellipse for debugging; the app '
          'would have fallen back to manual taps here',
        );
      }
      final homography = real ?? replay!.homography;
      files.add(
        _save(
          outDir,
          '11_calib.png',
          calibOverlay(homography, ellipse: replay?.ellipse),
        ),
      );
      return [_CalibratedSpot(0, homography, 'auto:contour')];
    case 'vote':
      final voted = _votingEstimator().estimateDetailed(photo);
      _printVoteTrace(voted);
      if (voted.homography == null) {
        throw StateError(
          'gradient voting rejected the photo — rerun with CALIB=auto, '
          'CALIB=zone, CALIB=rim:cx,cy,r or '
          'CALIB=manual:px,py;px,py;px,py;px,py',
        );
      }
      files.add(
        _save(
          outDir,
          '11_calib.png',
          calibOverlay(voted.homography!, voteEllipse: voted.ellipse),
        ),
      );
      return [_CalibratedSpot(0, voted.homography!, 'vote')];
    case 'zone':
      final zoned = const ZoneProfileEstimator().estimateDetailed(photo, face);
      _printZoneTrace(zoned);
      if (zoned.homography == null) {
        throw StateError(
          'the zone-color profile rejected the photo — rerun with '
          'CALIB=auto, CALIB=vote, CALIB=rim:cx,cy,r or '
          'CALIB=manual:px,py;px,py;px,py;px,py',
        );
      }
      files.add(
        _save(
          outDir,
          '11_calib.png',
          calibOverlay(zoned.homography!, voteEllipse: zoned.ellipse),
        ),
      );
      return [_CalibratedSpot(0, zoned.homography!, 'zone')];
    case 'none':
      print('identity transform: the photo is treated as rectified');
      return [_CalibratedSpot(0, Homography.identity(), 'none')];
    case 'rim':
      final parts = spec[1].split(',').map(double.parse).toList();
      final (cx, cy, r) = (parts[0], parts[1], parts[2]);
      final homography = _homographyFromCircle(cx, cy, r);
      print('rim circle calibration: center ($cx, $cy), radius $r');
      files.add(_save(outDir, '11_calib.png', calibOverlay(homography)));
      return [_CalibratedSpot(0, homography, 'rim')];
    case 'manual':
      final points = spec[1]
          .split(';')
          .map((p) => p.split(',').map(double.parse).toList())
          .toList();
      if (points.length != 4) {
        throw ArgumentError('manual calibration needs 4 points');
      }
      const facePoints = [(0.0, -1.0), (1.0, 0.0), (0.0, 1.0), (-1.0, 0.0)];
      final homography = Homography.fromPointPairs([
        for (var i = 0; i < 4; i++)
          HomographyPointPair(
            photoX: points[i][0],
            photoY: points[i][1],
            faceX: facePoints[i].$1,
            faceY: facePoints[i].$2,
          ),
      ]);
      print('manual calibration: 4 points accepted');
      files.add(_save(outDir, '11_calib.png', calibOverlay(homography)));
      return [_CalibratedSpot(0, homography, 'manual')];
    default:
      throw ArgumentError('unknown CALIB "${spec.first}"');
  }
}

Homography _homographyFromCircle(double cx, double cy, double r) =>
    Homography.fromPointPairs([
      HomographyPointPair(photoX: cx, photoY: cy - r, faceX: 0, faceY: -1),
      HomographyPointPair(photoX: cx + r, photoY: cy, faceX: 1, faceY: 0),
      HomographyPointPair(photoX: cx, photoY: cy + r, faceX: 0, faceY: 1),
      HomographyPointPair(photoX: cx - r, photoY: cy, faceX: -1, faceY: 0),
    ]);

/// The voting estimator with the harness's VOTE_* knobs.
GradientVotingEstimator _votingEstimator() => GradientVotingEstimator(
  voterQuantile: double.parse(_voteQuantileArg),
  rimBackgroundFactor: double.parse(_voteSupportArg),
  minArcFraction: double.parse(_voteArcArg),
);

/// The voting estimator's stage numbers — the eyes-on verdict's
/// quantitative counterpart (per the recognition debugging
/// protocol: harness numbers out, overlay verdicts back).
void _printVoteTrace(GradientVotingResult result) {
  print(
    'vote: working ${result.workingWidth}x${result.workingHeight}, '
    '${result.voterCount} voters',
  );
  final center = result.center;
  if (center != null) {
    print(
      'vote: center (${center.$1.toStringAsFixed(1)}, '
      '${center.$2.toStringAsFixed(1)}) working px, peak ratio '
      '${result.centerPeakRatio.toStringAsFixed(1)}',
    );
  }
  final rim = result.rimRadius;
  if (rim != null) {
    print(
      'vote: rim radius ${rim.toStringAsFixed(1)} working px '
      '(${result.rimSupport!.toStringAsFixed(1)}× background), '
      '${result.colorAnchor == null ? 'COLOR-BLIND FALLBACK (no ink classified)' : 'color anchor ${result.colorAnchor!.toStringAsFixed(0)} px (ink run end)'} '
      '— peaks (radius px, × background): ${result.radiusPeaks.map((p) => '(${p.$1.toStringAsFixed(0)}, ${p.$2.toStringAsFixed(1)})').join(' ')}',
    );
  }
  if (result.inlierCount != null) {
    print(
      'vote: fit ${result.inlierCount} inliers '
      '(${result.rayCount ?? '-'} rays found), arc '
      '${(100 * result.arcFraction!).round()}% of bins / '
      '${result.arcSpanDeg!.round()}° span, mean |residual| '
      '${result.fitMeanAbsResidual!.toStringAsFixed(4)} rim radii',
    );
  }
  print(
    result.homography != null
        ? 'vote: homography accepted'
        : 'vote: REJECTED — ${result.rejection}',
  );
}

/// The zone-profile estimator's stage numbers — same protocol as
/// the vote trace: harness numbers out, overlay verdicts back.
void _printZoneTrace(ZoneProfileResult result) {
  print(
    'zone: working ${result.workingWidth}x${result.workingHeight}, '
    '${result.inkSampleCount} ink samples '
    '(${(100 * result.inkShare).toStringAsFixed(2)}% of the photo)',
  );
  final center = result.center;
  if (center != null) {
    print(
      'zone: center (${center.$1.toStringAsFixed(1)}, '
      '${center.$2.toStringAsFixed(1)}) working px'
      '${result.centerRefined == true ? ' (refined by the first fit)' : ''}',
    );
  }
  if (result.runEnd != null) {
    print(
      'zone: ink annulus [${result.runStart!.toStringAsFixed(1)}, '
      '${result.runEnd!.toStringAsFixed(1)}] working px (ring-share run)',
    );
  }
  if (result.boundaryMedian != null) {
    print(
      'zone: ink-run end median ${result.boundaryMedian!.toStringAsFixed(1)} '
      'working px from ${result.rayCount} rays',
    );
  }
  if (result.inlierCount != null) {
    print(
      'zone: fit ${result.inlierCount} inliers, arc '
      '${(100 * result.arcFraction!).round()}% of bins / '
      '${result.arcSpanDeg!.round()}° span, mean |residual| '
      '${result.fitMeanAbsResidual?.toStringAsFixed(4) ?? '-'} boundary radii',
    );
  }
  print(
    result.homography != null
        ? 'zone: homography accepted (rim derived as boundary ÷ 0.6)'
        : 'zone: REJECTED — ${result.rejection}',
  );
}

/// Verbatim replay of `RingHomographyEstimator.estimate` with the
/// decisions printed. KEEP IN SYNC with ring_homography.dart.
class _RingReplay {
  const _RingReplay(this.homography, this.ellipse);
  final Homography homography;
  final cv.RotatedRect ellipse;
}

_RingReplay? _ringEstimatorReplay(img.Image photo) {
  final width = photo.width;
  final height = photo.height;
  final gray = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, [
    for (final p in photo) (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round(),
  ]);
  final canny = _cannyArg.split(',').map(double.parse).toList();
  final blurred = cv.gaussianBlur(gray, (5, 5), 0);
  final edges = cv.canny(blurred, canny[0], canny[1]);
  final (contours, hierarchy) = cv.findContours(
    edges,
    cv.RETR_LIST,
    cv.CHAIN_APPROX_SIMPLE,
  );
  try {
    print(
      'replay: ${contours.length} contours from '
      'Canny(${canny[0]},${canny[1]})',
    );
    final areas = [for (final contour in contours) cv.contourArea(contour)]
      ..sort((a, b) => b.compareTo(a));
    print(
      'replay: top contour areas: '
      '${areas.take(6).map((a) => a.toStringAsFixed(0)).join(', ')} '
      '(photo area ${width * height})',
    );

    cv.VecPoint? rim;
    var rimArea = 0.0;
    for (final contour in contours) {
      final area = cv.contourArea(contour);
      if (area > rimArea) {
        rimArea = area;
        rim = contour;
      }
    }
    if (rim == null || rim.length < 5) {
      print('replay: no rim candidate (no contours, or < 5 points)');
      return null;
    }
    print('replay: largest contour area ${rimArea.toStringAsFixed(0)}');

    final ellipse = cv.fitEllipse(rim);
    final center = ellipse.center;
    final major = math.max(ellipse.size.width, ellipse.size.height);
    final minor = math.min(ellipse.size.width, ellipse.size.height);
    print(
      'replay: ellipse center (${center.x.toStringAsFixed(0)}, '
      '${center.y.toStringAsFixed(0)}), axes '
      '${major.toStringAsFixed(0)}x${minor.toStringAsFixed(0)}, '
      'angle ${ellipse.angle.toStringAsFixed(1)}°',
    );

    if (minor <= 0 || major / minor > 2.0) {
      print('replay: REJECTED — axis ratio > 2.0');
      return null;
    }
    if (major < math.min(width, height) / 8) {
      print('replay: REJECTED — major axis < min(w,h)/8');
      return null;
    }
    final margin = major;
    if (center.x < -margin ||
        center.x > width + margin ||
        center.y < -margin ||
        center.y > height + margin) {
      print('replay: REJECTED — center outside photo');
      return null;
    }
    return _RingReplay(_homographyFromEllipseCopy(ellipse), ellipse);
  } finally {
    gray.dispose();
    blurred.dispose();
    edges.dispose();
    contours.dispose();
    hierarchy.dispose();
  }
}

/// Verbatim copy of RingHomographyEstimator._homographyFromEllipse.
/// KEEP IN SYNC with ring_homography.dart.
Homography _homographyFromEllipseCopy(cv.RotatedRect ellipse) {
  final center = ellipse.center;
  var majorAngle = ellipse.angle * math.pi / 180;
  var majorLength = ellipse.size.width;
  var minorLength = ellipse.size.height;
  if (ellipse.size.height > ellipse.size.width) {
    majorAngle += math.pi / 2;
    majorLength = ellipse.size.height;
    minorLength = ellipse.size.width;
  }
  final ux = (
    majorLength / 2 * math.cos(majorAngle),
    majorLength / 2 * math.sin(majorAngle),
  );
  final uy = (
    -minorLength / 2 * math.sin(majorAngle),
    minorLength / 2 * math.cos(majorAngle),
  );
  return Homography.fromPointPairs([
    HomographyPointPair(
      photoX: center.x + ux.$1,
      photoY: center.y + ux.$2,
      faceX: 1,
      faceY: 0,
    ),
    HomographyPointPair(
      photoX: center.x - ux.$1,
      photoY: center.y - ux.$2,
      faceX: -1,
      faceY: 0,
    ),
    HomographyPointPair(
      photoX: center.x + uy.$1,
      photoY: center.y + uy.$2,
      faceX: 0,
      faceY: 1,
    ),
    HomographyPointPair(
      photoX: center.x - uy.$1,
      photoY: center.y - uy.$2,
      faceX: 0,
      faceY: -1,
    ),
  ]);
}

// -- Instrumented Dart pass ------------------------------------------------

class _DiagBlob {
  const _DiagBlob({
    required this.area,
    required this.centroidX,
    required this.centroidY,
    required this.eccentricity,
    required this.peak,
    required this.light,
  });

  final int area;
  final double centroidX;
  final double centroidY;
  final double eccentricity;
  final double peak;
  final bool light;

  /// null = accepted; otherwise the rejection reason.
  String? verdict(double holeArea, double center) {
    if (area < 0.05 * holeArea) return 'area<0.05x';
    if (area > 3 * holeArea) return 'area>3x';
    if (eccentricity > 2.2) return 'ecc>2.2';
    final dx = centroidX - center;
    final dy = centroidY - center;
    if (math.sqrt(dx * dx + dy * dy) > center * 1.15) return 'outside-face';
    return null;
  }
}

/// Runs DartCvEngine's algorithm verbatim (KEEP IN SYNC with
/// dart_cv_engine.dart `_detect`/`_blobs`/`_plausible`), logging a
/// per-blob verdict table and writing response/mask/blob overlays.
List<_DiagBlob> _instrumentedDartPass(
  img.Image rectified,
  double hole,
  double threshold,
  Directory outDir,
  List<String> files,
) {
  final width = rectified.width;
  final height = rectified.height;
  // The engine's noise-aware pipeline (577e188): luminance, median,
  // integral — shared code now, so this copy cannot drift again.
  final integral = _IntegralImage.fromLuminance(
    medianFilter3(luminancePlane(rectified), width, height),
    width,
    height,
  );

  final innerHalf = math.max(1, (hole / 2).round());
  final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());

  final dark = Float32List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final inner = integral.boxMean(
        x - innerHalf,
        y - innerHalf,
        x + innerHalf,
        y + innerHalf,
      );
      final outer = integral.boxMean(
        x - outerHalf,
        y - outerHalf,
        x + outerHalf,
        y + outerHalf,
      );
      dark[y * width + x] = outer - inner;
    }
  }

  final holeArea = math.pi * hole * hole / 4;
  final center = (math.min(width, height) - 1) / 2;
  final blobs = <_DiagBlob>[];
  final accepted = <_DiagBlob>[];

  for (final light in [false, true]) {
    final blobCountBefore = blobs.length;
    final labelOf = Int32List(width * height);
    var pixelsAbove = 0;

    double signed(int i) => light ? -dark[i] : dark[i];

    // Verbatim connected-components walk from _blobs, plus labels.
    final visited = Uint8List(width * height);
    final stack = <int>[];
    for (var start = 0; start < dark.length; start++) {
      if (visited[start] != 0 || signed(start) < threshold) continue;
      var area = 0;
      var weight = 0.0;
      var xSum = 0.0, ySum = 0.0;
      var xxSum = 0.0, xySum = 0.0, yySum = 0.0;
      var peak = 0.0;
      visited[start] = 1;
      stack.add(start);
      final label = blobs.length + 1;
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        final x = i % width;
        final y = i ~/ width;
        final r = signed(i);
        area++;
        weight += r;
        xSum += x * r;
        ySum += y * r;
        xxSum += x * x * r;
        xySum += x * y * r;
        yySum += y * y * r;
        if (r > peak) peak = r;
        labelOf[i] = label;
        pixelsAbove++;
        void push(int neighbor) {
          if (visited[neighbor] == 0 && signed(neighbor) >= threshold) {
            visited[neighbor] = 1;
            stack.add(neighbor);
          }
        }

        if (x > 0) push(i - 1);
        if (x < width - 1) push(i + 1);
        if (y > 0) push(i - width);
        if (y < height - 1) push(i + width);
      }
      final blob = _DiagBlob(
        area: area,
        centroidX: xSum / weight,
        centroidY: ySum / weight,
        eccentricity: _eccentricityCopy(
          weight,
          xSum,
          ySum,
          xxSum,
          xySum,
          yySum,
        ),
        peak: peak,
        light: light,
      );
      blobs.add(blob);
      if (blob.verdict(holeArea, center) == null) accepted.add(blob);
    }

    final signBlobs = blobs.sublist(blobCountBefore);
    final signName = light ? 'light' : 'dark';
    print(
      '\n[$signName sign] pixels ≥ threshold: $pixelsAbove '
      '(${(100 * pixelsAbove / dark.length).toStringAsFixed(2)}% of '
      'image), blobs: ${signBlobs.length}',
    );

    // Rejection tally.
    final tally = <String, int>{};
    var acceptedCount = 0;
    for (final blob in signBlobs) {
      final verdict = blob.verdict(holeArea, center);
      if (verdict == null) {
        acceptedCount++;
      } else {
        tally[verdict] = (tally[verdict] ?? 0) + 1;
      }
    }
    print(
      '[$signName sign] accepted: $acceptedCount; rejected: '
      '${tally.isEmpty ? 'none' : tally.entries.map((e) => '${e.key}×${e.value}').join(', ')}',
    );

    // Per-blob table, strongest first.
    final sorted = signBlobs.toList()..sort((a, b) => b.peak.compareTo(a.peak));
    print(
      '[$signName sign] top blobs by peak '
      '(peak, area×holeArea, ecc, radial% of limit, position):',
    );
    for (final blob in sorted.take(20)) {
      final dx = blob.centroidX - center;
      final dy = blob.centroidY - center;
      final radialPct = 100 * math.sqrt(dx * dx + dy * dy) / (center * 1.15);
      final fx = 2 * blob.centroidX / (width - 1) - 1;
      final fy = 2 * blob.centroidY / (height - 1) - 1;
      print(
        '  ${blob.peak.toStringAsFixed(0).padLeft(3)}  '
        '${(blob.area / holeArea).toStringAsFixed(2).padLeft(6)}x  '
        'ecc ${blob.eccentricity.toStringAsFixed(2).padLeft(5)}  '
        'rad ${radialPct.toStringAsFixed(0).padLeft(3)}%  '
        'px(${blob.centroidX.toStringAsFixed(0)}, '
        '${blob.centroidY.toStringAsFixed(0)})  '
        'face(${fx.toStringAsFixed(2)}, ${fy.toStringAsFixed(2)})  '
        '${blob.verdict(holeArea, center) ?? 'ACCEPT'}',
      );
    }

    // Artifacts: response heatmap, threshold mask, verdict overlay.
    final response = img.Image(width: width, height: height, numChannels: 3);
    final maskOnly = img.Image(width: width, height: height, numChannels: 3);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final v = light ? -dark[y * width + x] : dark[y * width + x];
        final g = (255 * v / (2 * threshold)).clamp(0, 255).round();
        response.setPixelRgba(x, y, g, g, g, 255);
        final on = labelOf[y * width + x] != 0;
        maskOnly.setPixelRgba(
          x,
          y,
          on ? 255 : 0,
          on ? 255 : 0,
          on ? 255 : 0,
          255,
        );
      }
    }
    files.add(
      _save(
        outDir,
        '0${light ? 4 : 3}_response_$signName.png',
        img.encodePng(response),
      ),
    );
    files.add(
      _save(
        outDir,
        '0${light ? 6 : 5}_mask_$signName.png',
        img.encodePng(maskOnly),
      ),
    );

    // Color each blob by verdict: green accepted, red rejected.
    final overlay = _grayToRgb(rectified);
    final acceptedLabel = <int, bool>{
      for (var i = blobCountBefore; i < blobs.length; i++)
        i + 1: blobs[i].verdict(holeArea, center) == null,
    };
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final label = labelOf[y * width + x];
        if (label == 0) continue;
        if (acceptedLabel[label] ?? false) {
          overlay.setPixelRgba(x, y, 0, 220, 0, 255);
        } else {
          overlay.setPixelRgba(x, y, 255, 60, 60, 255);
        }
      }
    }
    files.add(
      _save(
        outDir,
        '0${light ? 8 : 7}_blobs_$signName.png',
        img.encodePng(overlay),
      ),
    );
  }

  print(
    '\ninstrumented Dart total: ${accepted.length} accepted '
    '(${accepted.where((b) => !b.light).length} dark, '
    '${accepted.where((b) => b.light).length} light)',
  );
  return accepted;
}

/// Verbatim copy of DartCvEngine._eccentricity. KEEP IN SYNC.
double _eccentricityCopy(
  double weight,
  double xSum,
  double ySum,
  double xxSum,
  double xySum,
  double yySum,
) {
  final mx = xSum / weight;
  final my = ySum / weight;
  final cxx = xxSum / weight - mx * mx;
  final cxy = xySum / weight - mx * my;
  final cyy = yySum / weight - my * my;
  final trace = cxx + cyy;
  final det = math.sqrt((cxx - cyy) * (cxx - cyy) / 4 + cxy * cxy);
  final large = trace / 2 + det;
  final small = trace / 2 - det;
  if (small <= 0) return 1;
  return math.sqrt(large / small);
}

/// Prefix sums of a luminance plane. Verbatim copy of
/// DartCvEngine._IntegralImage (the luminance and median stages
/// are shared code now — noise_prefilter.dart — so only this
/// prefix-sum half remains a copy). KEEP IN SYNC.
class _IntegralImage {
  _IntegralImage(img.Image image)
    : _width = image.width,
      _height = image.height,
      _sum = _build(image);

  _IntegralImage.fromLuminance(Float32List luminance, int width, int height)
    : _width = width,
      _height = height,
      _sum = _buildLuminance(luminance, width, height);

  final int _width;
  final int _height;
  final Float64List _sum;

  static Float64List _build(img.Image image) {
    final w = image.width;
    final h = image.height;
    final sum = Float64List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      final rowBase = (y + 1) * (w + 1);
      final previousBase = y * (w + 1);
      var rowSum = 0.0;
      for (var x = 0; x < w; x++) {
        final p = image.getPixel(x, y);
        rowSum += 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        sum[rowBase + x + 1] = sum[previousBase + x + 1] + rowSum;
      }
    }
    return sum;
  }

  static Float64List _buildLuminance(Float32List luminance, int w, int h) {
    final sum = Float64List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      final rowBase = (y + 1) * (w + 1);
      final previousBase = y * (w + 1);
      var rowSum = 0.0;
      for (var x = 0; x < w; x++) {
        rowSum += luminance[y * w + x];
        sum[rowBase + x + 1] = sum[previousBase + x + 1] + rowSum;
      }
    }
    return sum;
  }

  double boxMean(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, _width - 1);
    final xb = x1.clamp(0, _width - 1);
    final ya = y0.clamp(0, _height - 1);
    final yb = y1.clamp(0, _height - 1);
    final stride = _width + 1;
    final total =
        _sum[(yb + 1) * stride + (xb + 1)] -
        _sum[ya * stride + (xb + 1)] -
        _sum[(yb + 1) * stride + xa] +
        _sum[ya * stride + xa];
    final count = (xb - xa + 1) * (yb - ya + 1);
    return total / count;
  }
}

// -- Instrumented PeakEngine pass -------------------------------------------

class _PeakDiag {
  const _PeakDiag({
    required this.x,
    required this.y,
    required this.shape,
    required this.contrast,
    required this.radialPct,
    required this.confidence,
  });

  final int x;
  final int y;
  final double shape;
  final double contrast;
  final double radialPct;
  final double confidence;
}

/// Runs PeakEngine's algorithm verbatim (KEEP IN SYNC with
/// peak_engine.dart `_detect`), logging where pixels die and a
/// per-candidate table, so a bad run can be explained stage by
/// stage. The engine's own constants (separation, zone padding,
/// surround luminance) are copied, not parameterized — this pass
/// explains the shipped engine, it does not tune a variant.
List<_PeakDiag> _instrumentedPeakPass(
  img.Image rectified,
  TargetFace face,
  double hole,
  double contrastThreshold,
  double scoreThreshold,
  Directory outDir,
  List<String> files,
) {
  final width = rectified.width;
  final height = rectified.height;

  final innerHalf = math.max(1, (hole / 2).round());
  final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());
  final faceRadius = (math.min(width, height) - 1) / 2;
  final centerX = faceRadius;
  final centerY = faceRadius;

  final gray = _peakLuminance(rectified);
  final integral = _PeakIntegral(gray, width, height);
  final zncc = _peakDiskZncc(integral, width, height, hole);

  final contrast = Float32List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      contrast[y * width + x] =
          integral.boxMean(
            x - outerHalf,
            y - outerHalf,
            x + outerHalf,
            y + outerHalf,
          ) -
          integral.boxMean(
            x - innerHalf,
            y - innerHalf,
            x + innerHalf,
            y + innerHalf,
          );
    }
  }

  final zoneSigned = face.zoneCount == 10 && face.maxValue == 10;
  bool lightHoleExpected(int x, int y) {
    if (zoneSigned) {
      final dx = x - centerX;
      final dy = y - centerY;
      final radial = math.sqrt(dx * dx + dy * dy) / faceRadius;
      return radial >= 0.55 && radial <= 0.85;
    }
    return zncc[y * width + x] > 0;
  }

  double shapeAt(int x, int y) {
    final i = y * width + x;
    return lightHoleExpected(x, y) ? zncc[i] : -zncc[i];
  }

  double contrastAt(int x, int y) {
    final i = y * width + x;
    return lightHoleExpected(x, y) ? -contrast[i] : contrast[i];
  }

  final separation = math.max(1, (0.8 * hole).floor());
  var belowScore = 0;
  var outsideRadius = 0;
  var belowContrast = 0;
  var brightSurround = 0;
  var suppressed = 0;
  final candidates = <_PeakDiag>[];
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final shape = shapeAt(x, y);
      if (shape < scoreThreshold) {
        belowScore++;
        continue;
      }
      final dx = x - centerX;
      final dy = y - centerY;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance > faceRadius * 1.02) {
        outsideRadius++;
        continue;
      }
      final holeContrast = contrastAt(x, y);
      if (holeContrast < contrastThreshold) {
        belowContrast++;
        continue;
      }
      if (lightHoleExpected(x, y) &&
          integral.boxMean(
                x - outerHalf,
                y - outerHalf,
                x + outerHalf,
                y + outerHalf,
              ) >
              120) {
        brightSurround++;
        continue;
      }

      var isPeak = true;
      for (
        var wy = math.max(0, y - separation);
        wy <= math.min(height - 1, y + separation) && isPeak;
        wy++
      ) {
        for (
          var wx = math.max(0, x - separation);
          wx <= math.min(width - 1, x + separation);
          wx++
        ) {
          final w = shapeAt(wx, wy);
          if (w > shape || (w == shape && (wy < y || (wy == y && wx < x)))) {
            isPeak = false;
            break;
          }
        }
      }
      if (!isPeak) {
        suppressed++;
        continue;
      }

      candidates.add(
        _PeakDiag(
          x: x,
          y: y,
          shape: shape,
          contrast: holeContrast,
          radialPct: 100 * distance / faceRadius,
          confidence: (shape * (holeContrast / 96).clamp(0.0, 1.0)).clamp(
            0.0,
            1.0,
          ),
        ),
      );
    }
  }

  print(
    '\nPeakEngine stages: $belowScore below score, '
    '$outsideRadius outside the face, $belowContrast below contrast, '
    '$brightSurround on bright surround, $suppressed not local maxima '
    '-> ${candidates.length} candidates',
  );
  final sorted = candidates.toList()
    ..sort((a, b) => b.confidence.compareTo(a.confidence));
  print('PeakEngine candidates (confidence, shape, contrast, ring%):');
  for (final c in sorted) {
    print(
      '  ${c.confidence.toStringAsFixed(2)}  '
      'shape ${c.shape.toStringAsFixed(2)}  '
      'contrast ${c.contrast.toStringAsFixed(0)}  '
      'ring ${c.radialPct.toStringAsFixed(0)}%  '
      'face(${(2 * c.x / (width - 1) - 1).toStringAsFixed(3)}, '
      '${(2 * c.y / (height - 1) - 1).toStringAsFixed(3)})',
    );
  }

  files.add(
    _save(
      outDir,
      '14_candidates_peaks.png',
      _encodeCandidateOverlay(rectified, [
        for (final c in sorted)
          ArrowCandidate(
            spot: 0,
            x: 2 * c.x / (width - 1) - 1,
            y: 2 * c.y / (height - 1) - 1,
            confidence: c.confidence,
          ),
      ], hole),
    ),
  );
  return sorted;
}

/// Verbatim copy of PeakEngine._luminance. KEEP IN SYNC.
Float32List _peakLuminance(img.Image image) {
  final gray = Float32List(image.width * image.height);
  var i = 0;
  for (final p in image) {
    gray[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
  }
  return gray;
}

/// Verbatim copy of PeakEngine._diskZncc (soft two-disk template).
/// KEEP IN SYNC with peak_engine.dart.
Float32List _peakDiskZncc(
  _PeakIntegral integral,
  int width,
  int height,
  double hole,
) {
  var box = math.max(3, (1.35 * hole).ceil());
  if (box.isEven) box += 1;
  final half = box ~/ 2;

  List<int> spansFor(double radius) => [
    for (var dy = -half; dy <= half; dy++)
      math.sqrt(math.max(0, radius * radius - dy * dy)).floor(),
  ];
  final softness = 0.15 * hole;
  final innerSpans = spansFor(math.max(0.5, hole / 2 - softness));
  final outerSpans = spansFor(hole / 2 + softness);

  double diskAreaFor(List<int> spans) =>
      spans.fold(0.0, (sum, span) => sum + 2 * span + 1);
  final innerArea = diskAreaFor(innerSpans);
  final outerArea = diskAreaFor(outerSpans);

  final boxArea = (2 * half + 1) * (2 * half + 1);
  final sumT = 0.5 * innerArea + 0.5 * outerArea;
  final sumTSq = innerArea + 0.25 * (outerArea - innerArea);
  final meanT = sumT / boxArea;
  final normT = math.sqrt(sumTSq - sumT * sumT / boxArea);

  final score = Float32List(width * height);
  for (var y = half; y < height - half; y++) {
    for (var x = half; x < width - half; x++) {
      final boxSum = integral.boxSum(x - half, y - half, x + half, y + half);
      final boxSumSq = integral.boxSumSq(
        x - half,
        y - half,
        x + half,
        y + half,
      );
      final mean = boxSum / boxArea;
      final variance = boxSumSq / boxArea - mean * mean;
      if (variance <= 1e-6) continue;

      var templateSum = 0.0;
      for (var dy = -half; dy <= half; dy++) {
        final row = y + dy;
        templateSum +=
            0.5 *
            integral.boxSum(
              x - innerSpans[dy + half],
              row,
              x + innerSpans[dy + half],
              row,
            );
        templateSum +=
            0.5 *
            integral.boxSum(
              x - outerSpans[dy + half],
              row,
              x + outerSpans[dy + half],
              row,
            );
      }
      final numerator = templateSum - meanT * boxSum;
      score[y * width + x] =
          numerator / (math.sqrt(variance * boxArea) * normT);
    }
  }
  return score;
}

/// Verbatim copy of PeakEngine._IntegralImage. KEEP IN SYNC.
class _PeakIntegral {
  _PeakIntegral(this.gray, this.width, this.height)
    : _sum = Float64List((width + 1) * (height + 1)),
      _sumSq = Float64List((width + 1) * (height + 1)) {
    for (var y = 0; y < height; y++) {
      var rowSum = 0.0;
      var rowSumSq = 0.0;
      for (var x = 0; x < width; x++) {
        final v = gray[y * width + x];
        rowSum += v;
        rowSumSq += v * v;
        _sum[(y + 1) * (width + 1) + x + 1] =
            _sum[y * (width + 1) + x + 1] + rowSum;
        _sumSq[(y + 1) * (width + 1) + x + 1] =
            _sumSq[y * (width + 1) + x + 1] + rowSumSq;
      }
    }
  }

  final Float32List gray;
  final int width;
  final int height;
  final Float64List _sum;
  final Float64List _sumSq;

  double boxSum(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final stride = width + 1;
    return _sum[(yb + 1) * stride + xb + 1] -
        _sum[ya * stride + xb + 1] -
        _sum[(yb + 1) * stride + xa] +
        _sum[ya * stride + xa];
  }

  double boxSumSq(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final stride = width + 1;
    return _sumSq[(yb + 1) * stride + xb + 1] -
        _sumSq[ya * stride + xb + 1] -
        _sumSq[(yb + 1) * stride + xa] +
        _sumSq[ya * stride + xa];
  }

  double boxMean(int x0, int y0, int x1, int y1) {
    final xa = x0.clamp(0, width - 1);
    final xb = x1.clamp(0, width - 1);
    final ya = y0.clamp(0, height - 1);
    final yb = y1.clamp(0, height - 1);
    final count = (xb - xa + 1) * (yb - ya + 1);
    return boxSum(xa, ya, xb, yb) / count;
  }
}

/// Loud comparison of the instrumented copy against the real
/// engine: a mismatch means the copy drifted (or the engine changed
/// without the harness) and the tables above cannot be trusted.
void _crossCheckPeak(
  List<_PeakDiag> instrumented,
  List<ArrowCandidate> real,
  int width,
  int height,
) {
  if (instrumented.length != real.length) {
    print(
      '\n!! PeakEngine CROSS-CHECK MISMATCH: instrumented '
      '${instrumented.length} vs engine ${real.length} candidates — '
      'the instrumented copy has drifted; do not trust its tables',
    );
    return;
  }
  for (var i = 0; i < real.length; i++) {
    final a = instrumented[i];
    final b = real[i];
    // Both lists are confidence-sorted; the engine's face
    // coordinates map back to pixels for the comparison.
    final bxPx = (b.x + 1) / 2 * (width - 1);
    final byPx = (b.y + 1) / 2 * (height - 1);
    if ((bxPx - a.x).abs() > 1 || (byPx - a.y).abs() > 1) {
      print(
        '\n!! PeakEngine CROSS-CHECK MISMATCH at candidate $i: '
        'instrumented px(${a.x}, ${a.y}) vs engine '
        'face(${b.x.toStringAsFixed(3)}, ${b.y.toStringAsFixed(3)}) — '
        'the instrumented copy has drifted; do not trust its tables',
      );
      return;
    }
  }
  print(
    '\nPeakEngine cross-check: instrumented == engine '
    '(${real.length} candidates)',
  );
}

// -- Instrumented OpenCV pass ----------------------------------------------

/// Runs OpenCvEngine's algorithm verbatim (KEEP IN SYNC with
/// open_cv_engine.dart `_detect`), logging a per-contour verdict
/// table and drawing contour verdict overlays.
void _instrumentedOpenCvPass(
  img.Image rectified,
  double hole,
  double threshold,
  Directory outDir,
  List<String> files,
) {
  final width = rectified.width;
  final height = rectified.height;

  final innerHalf = math.max(1, (hole / 2).round());
  final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());

  final dispose = <void Function()>[];
  try {
    final gray = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, [
      for (final p in rectified)
        (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round(),
    ]);
    dispose.add(gray.dispose);

    final inner = cv.boxFilter(gray, cv.MatType.CV_8U, (
      2 * innerHalf + 1,
      2 * innerHalf + 1,
    ));
    dispose.add(inner.dispose);
    final outer = cv.boxFilter(gray, cv.MatType.CV_8U, (
      2 * outerHalf + 1,
      2 * outerHalf + 1,
    ));
    dispose.add(outer.dispose);
    final responses = [outer.subtractMat(inner), inner.subtractMat(outer)];
    dispose.addAll([for (final r in responses) r.dispose]);

    final holeArea = math.pi * hole * hole / 4;
    final center = (math.min(width, height) - 1) / 2;

    for (var sign = 0; sign < responses.length; sign++) {
      final response = responses[sign];
      final (_, mask) = cv.threshold(
        response,
        threshold,
        255,
        cv.THRESH_BINARY,
      );
      dispose.add(mask.dispose);
      final (contours, hierarchy) = cv.findContours(
        mask,
        cv.RETR_LIST,
        cv.CHAIN_APPROX_SIMPLE,
      );
      dispose.addAll([contours.dispose, hierarchy.dispose]);

      var accepted = 0;
      final tally = <String, int>{};
      final rows = <String>[];
      final overlay = _grayToRgb(rectified);

      for (final contour in contours) {
        final area = cv.contourArea(contour);
        String? verdict;
        var ratio = 0.0, fill = 0.0, peak = 0.0;
        var cx = 0.0, cy = 0.0;
        if (area < 0.05 * holeArea) {
          verdict = 'area<0.05x';
        } else if (area > 3 * holeArea) {
          verdict = 'area>3x';
        } else if (contour.length < 5) {
          verdict = 'contour<5pts';
        } else {
          final ellipse = cv.fitEllipse(contour);
          final major = math.max(ellipse.size.width, ellipse.size.height);
          final minor = math.min(ellipse.size.width, ellipse.size.height);
          ratio = major / math.max(1.0, minor);
          final rect = cv.minAreaRect(contour);
          fill = area / math.max(1e-9, rect.size.width * rect.size.height);
          final shapeCenter = ellipse.center;
          cx = shapeCenter.x;
          cy = shapeCenter.y;
          final dx = cx - center;
          final dy = cy - center;
          peak = response
              .atNum(
                cy.round().clamp(0, height - 1),
                cx.round().clamp(0, width - 1),
              )
              .toDouble();
          if (minor <= 0 || ratio > 2.2) {
            verdict = 'axis-ratio>2.2';
          } else if (fill < 0.4) {
            verdict = 'rect-fill<0.4';
          } else if (math.sqrt(dx * dx + dy * dy) > center * 1.15) {
            verdict = 'outside-face';
          }
        }
        if (verdict == null) {
          accepted++;
        } else {
          tally[verdict] = (tally[verdict] ?? 0) + 1;
        }

        // Draw the contour on the overlay: green accepted, red
        // rejected.
        final color = verdict == null
            ? img.ColorRgb8(0, 220, 0)
            : img.ColorRgb8(255, 60, 60);
        for (var i = 0; i < contour.length; i++) {
          _setPixelClamped(overlay, contour[i].x, contour[i].y, color);
        }

        if (peak > 0 && (rows.length < 20 || verdict == null)) {
          rows.add(
            '  ${peak.toStringAsFixed(0).padLeft(3)}  '
            '${(area / holeArea).toStringAsFixed(2).padLeft(6)}x  '
            'ratio ${ratio.toStringAsFixed(2).padLeft(5)}  '
            'fill ${fill.toStringAsFixed(2).padLeft(4)}  '
            'px(${cx.toStringAsFixed(0)}, ${cy.toStringAsFixed(0)})  '
            '${verdict ?? 'ACCEPT'}',
          );
        }
      }

      final signName = sign == 0 ? 'dark' : 'light';
      print(
        '\nOpenCV [$signName]: ${contours.length} contours, '
        'accepted $accepted, rejected: '
        '${tally.isEmpty ? 'none' : tally.entries.map((e) => '${e.key}×${e.value}').join(', ')}',
      );
      for (final row in rows) {
        print(row);
      }
      files.add(
        _save(
          outDir,
          '1${sign == 0 ? 2 : 3}_opencv_blobs_$signName.png',
          img.encodePng(overlay),
        ),
      );
    }
  } finally {
    for (final cleanup in dispose) {
      cleanup();
    }
  }
}

// -- Shared helpers ---------------------------------------------------------

void _printCandidates(List<ArrowCandidate> candidates) {
  if (candidates.isEmpty) {
    print('  (none)');
  }
  for (final candidate in candidates) {
    print(
      '  spot ${candidate.spot}  '
      'face(${candidate.x.toStringAsFixed(3)}, '
      '${candidate.y.toStringAsFixed(3)})  '
      'confidence ${candidate.confidence.toStringAsFixed(2)}',
    );
  }
}

void _crossCheck(
  String label,
  List<_DiagBlob> accepted,
  List<ArrowCandidate> candidates,
) {
  if (accepted.length != candidates.length) {
    print(
      '\n!! $label CROSS-CHECK MISMATCH: instrumented accepted '
      '${accepted.length} vs engine ${candidates.length} — the '
      'instrumented copy has drifted; do not trust its tables',
    );
    return;
  }
  print(
    '\n$label cross-check: instrumented == engine '
    '(${candidates.length} candidates)',
  );
}

void _grayStats(img.Image rectified) {
  final values = <int>[];
  for (final p in rectified) {
    values.add((0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round());
  }
  values.sort();
  double pct(double p) => values[(p * (values.length - 1)).round()].toDouble();
  final mean = values.reduce((a, b) => a + b) / values.length;
  print(
    'gray: mean ${mean.toStringAsFixed(0)}, '
    'p5 ${pct(0.05).toStringAsFixed(0)}, '
    'p50 ${pct(0.5).toStringAsFixed(0)}, '
    'p95 ${pct(0.95).toStringAsFixed(0)}, '
    'max ${values.last}',
  );
}

img.Image _grayToRgb(img.Image source) {
  final out = img.Image(
    width: source.width,
    height: source.height,
    numChannels: 3,
  );
  for (var y = 0; y < source.height; y++) {
    for (var x = 0; x < source.width; x++) {
      final p = source.getPixel(x, y);
      final g = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round();
      out.setPixelRgba(x, y, g, g, g, 255);
    }
  }
  return out;
}

Uint8List _encodeCandidateOverlay(
  img.Image rectified,
  List<ArrowCandidate> candidates,
  double hole,
) {
  final overlay = _grayToRgb(rectified);
  final w = rectified.width;
  final h = rectified.height;
  for (final candidate in candidates) {
    final cx = (candidate.x + 1) / 2 * (w - 1);
    final cy = (candidate.y + 1) / 2 * (h - 1);
    _drawRing(overlay, cx, cy, hole / 2, img.ColorRgb8(0, 220, 0));
    _drawRing(overlay, cx, cy, hole / 2 + 2, img.ColorRgb8(0, 110, 0));
    _drawCross(overlay, cx, cy, img.ColorRgb8(255, 255, 255));
  }
  return img.encodePng(overlay);
}

Uint8List _encodeCalibOverlay(
  img.Image photo,
  Homography homography, {
  required int zoneCount,
  cv.RotatedRect? ellipse,
  FittedEllipse? voteEllipse,
  List<Homography>? spotHomographies,
}) {
  final overlay = img.Image(
    width: photo.width,
    height: photo.height,
    numChannels: 3,
  );
  for (var y = 0; y < photo.height; y++) {
    for (var x = 0; x < photo.width; x++) {
      final p = photo.getPixel(x, y);
      overlay.setPixelRgba(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt(), 255);
    }
  }
  // The face's zone rings warped through the calibration — the same
  // feedback the app paints over the photo. The rim is green, the
  // inner zone boundaries yellow. [zoneCount] rings: 10 on full
  // faces, 5 per 3-spot spot. A sheet fit passes every spot's own
  // homography (unit = that spot's radius); drawing through the
  // sheet transform instead would paint centimeter-scale rings
  // collapsed at the sheet origin — the bug the first photo-2
  // overlay shipped with.
  final ringTargets = spotHomographies ?? [homography];
  for (final target in ringTargets) {
    final toPhoto = target.inverse;
    for (var zone = 1; zone <= zoneCount; zone++) {
      final color = zone == zoneCount
          ? img.ColorRgb8(0, 255, 0)
          : img.ColorRgb8(255, 255, 0);
      _drawWarpedCircle(overlay, toPhoto, zone / zoneCount, color);
    }
  }
  if (ellipse != null) {
    // The contour fit's rim ellipse in white.
    final center = ellipse.center;
    var majorAngle = ellipse.angle * math.pi / 180;
    var majorLength = ellipse.size.width;
    var minorLength = ellipse.size.height;
    if (ellipse.size.height > ellipse.size.width) {
      majorAngle += math.pi / 2;
      majorLength = ellipse.size.height;
      minorLength = ellipse.size.width;
    }
    _drawEllipseInto(
      overlay,
      centerX: center.x,
      centerY: center.y,
      majorLength: majorLength,
      minorLength: minorLength,
      majorAngle: majorAngle,
      color: img.ColorRgb8(255, 255, 255),
    );
  }
  if (voteEllipse != null) {
    // The voting fit's rim ellipse in cyan — draw both to compare
    // the stages on one overlay.
    _drawEllipseInto(
      overlay,
      centerX: voteEllipse.centerX,
      centerY: voteEllipse.centerY,
      majorLength: voteEllipse.majorAxis,
      minorLength: voteEllipse.minorAxis,
      majorAngle: voteEllipse.angleDeg * math.pi / 180,
      color: img.ColorRgb8(0, 255, 255),
    );
  }
  return img.encodePng(overlay);
}

/// A parametric ellipse stroke.
void _drawEllipseInto(
  img.Image overlay, {
  required double centerX,
  required double centerY,
  required double majorLength,
  required double minorLength,
  required double majorAngle,
  required img.ColorRgb8 color,
}) {
  for (var i = 0; i <= 96; i++) {
    final t = 2 * math.pi * i / 96;
    final x =
        centerX +
        majorLength / 2 * math.cos(t) * math.cos(majorAngle) -
        minorLength / 2 * math.sin(t) * math.sin(majorAngle);
    final y =
        centerY +
        majorLength / 2 * math.cos(t) * math.sin(majorAngle) +
        minorLength / 2 * math.sin(t) * math.cos(majorAngle);
    _setPixelClamped(overlay, x, y, color);
  }
}

void _drawWarpedCircle(
  img.Image image,
  Homography toPhoto,
  double radius,
  img.ColorRgb8 color,
) {
  const segments = 96;
  (double, double)? previous;
  for (var i = 0; i <= segments; i++) {
    final angle = 2 * math.pi * i / segments;
    final (px, py) = toPhoto.apply(
      radius * math.sin(angle),
      -radius * math.cos(angle),
    );
    if (previous != null) {
      _drawLine(image, previous.$1, previous.$2, px, py, color);
    }
    previous = (px, py);
  }
}

void _drawLine(
  img.Image image,
  double x0,
  double y0,
  double x1,
  double y1,
  img.ColorRgb8 color,
) {
  final steps = math.max(
    1,
    (math.max((x1 - x0).abs(), (y1 - y0).abs()) * 2).ceil(),
  );
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    _setPixelClamped(image, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, color);
  }
}

void _drawRing(
  img.Image image,
  double cx,
  double cy,
  double radius,
  img.ColorRgb8 color,
) {
  const segments = 48;
  for (var i = 0; i < segments; i++) {
    final a = 2 * math.pi * i / segments;
    _setPixelClamped(
      image,
      cx + radius * math.cos(a),
      cy + radius * math.sin(a),
      color,
    );
  }
}

void _drawCross(img.Image image, double cx, double cy, img.ColorRgb8 color) {
  for (var d = -3; d <= 3; d++) {
    _setPixelClamped(image, cx + d, cy, color);
    _setPixelClamped(image, cx, cy + d, color);
  }
}

void _setPixelClamped(img.Image image, num x, num y, img.ColorRgb8 color) {
  final xi = x.round();
  final yi = y.round();
  if (xi < 0 || yi < 0 || xi >= image.width || yi >= image.height) return;
  image.setPixelRgba(xi, yi, color.r, color.g, color.b, 255);
}

String _save(Directory outDir, String name, Uint8List bytes) {
  final file = File('${outDir.path}/$name');
  file.writeAsBytesSync(bytes);
  return file.path;
}
