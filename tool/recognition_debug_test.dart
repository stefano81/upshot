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
/// - FACE   40 | 60 | 80 | 122 (default 40) — the face being shot;
/// - CALIB  auto (default) | none | rim:cx,cy,r | manual:px,py;px,py;px,py;px,py
///          (rim/manual coordinates are PROCESSED-photo pixels; the manual
///          order is top, right, bottom, left of the outer ring);
/// - ENGINE dart | opencv | both (default both);
/// - RAW    1 = skip processPhoto (analyze the file as-is);
/// - THRESH override the engines' contrastThreshold;
/// - RES    override the rectification resolution;
/// - OUT    output directory (default `debug_out/<photo basename>`).
///
/// The instrumented passes are verbatim copies of the engine
/// algorithms (dart_cv_engine.dart `_detect`/`_blobs`/`_plausible`,
/// open_cv_engine.dart `_detect`, ring_homography.dart `estimate`)
/// plus logging; the real engines run too and their outputs are
/// cross-checked against the instrumented verdicts — a mismatch
/// means the copy drifted and its tables cannot be trusted.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'package:archery_scorer/domain/rounds.dart';
import 'package:archery_scorer/domain/target_face.dart';
import 'package:archery_scorer/photos/homography.dart';
import 'package:archery_scorer/photos/photo_processing.dart';
import 'package:archery_scorer/photos/rectify.dart';
import 'package:archery_scorer/recognition/dart_cv_engine.dart';
import 'package:archery_scorer/recognition/engine.dart';
import 'package:archery_scorer/recognition/open_cv_engine.dart';
import 'package:archery_scorer/recognition/peak_engine.dart';
import 'package:archery_scorer/recognition/ring_homography.dart';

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
const _moatArg = String.fromEnvironment('MOAT', defaultValue: '');
const _responseArg = String.fromEnvironment('RESPONSE', defaultValue: 'dob');
const _scoreArg = String.fromEnvironment('SCORE', defaultValue: '0.45');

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
  _ => throw ArgumentError('FACE must be 40, 60, 80 or 122 (got "$arg")'),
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
  final homography = _calibrate(photo, outDir, files);

  // -- 3. Rectify -------------------------------------------------------

  section('3. rectifyToFace (resolution $resolution)');
  final rectified = rectifyToFace(photo, homography, resolution: resolution);
  files.add(_save(outDir, '02_rectified.png', img.encodePng(rectified)));
  final recognition = RecognitionImage(image: rectified, face: face);
  final hole = recognition.holeDiameterPx;
  final holeArea = math.pi * hole * hole / 4;
  print(
    'hole diameter: ${hole.toStringAsFixed(1)} px, '
    'hole area: ${holeArea.toStringAsFixed(0)} px²',
  );
  _grayStats(rectified);

  // -- 4. The real engines ----------------------------------------------

  section('4. real engines (contrastThreshold $threshold)');
  final wantDart = _engineArg == 'dart' || _engineArg == 'both';
  final wantOpenCv = _engineArg == 'opencv' || _engineArg == 'both';
  final wantPeak = _engineArg == 'peak' || _engineArg == 'all';

  var dartCandidates = const <ArrowCandidate>[];
  if (wantDart) {
    dartCandidates = await DartCvEngine(contrastThreshold: threshold)
        .detectArrows(recognition);
    print('\nDartCvEngine: ${dartCandidates.length} candidates');
    _printCandidates(dartCandidates);
    files.add(
      _save(
        outDir,
        '09_candidates_dart.png',
        _encodeCandidateOverlay(rectified, dartCandidates, hole),
      ),
    );
  }
  if (wantOpenCv) {
    final cvCandidates = await OpenCvEngine(contrastThreshold: threshold)
        .detectArrows(recognition);
    print('\nOpenCvEngine: ${cvCandidates.length} candidates');
    _printCandidates(cvCandidates);
    files.add(
      _save(
        outDir,
        '10_candidates_opencv.png',
        _encodeCandidateOverlay(rectified, cvCandidates, hole),
      ),
    );
  }

  if (wantPeak) {
    final peakScore = _scoreArg.isEmpty ? 0.45 : double.parse(_scoreArg);
    final peakCandidates = await PeakEngine(
      contrastThreshold: threshold,
      scoreThreshold: peakScore,
    ).detectArrows(recognition);
    print(
      '\nPeakEngine (score $peakScore): ${peakCandidates.length} candidates',
    );
    _printCandidates(peakCandidates);
    files.add(
      _save(
        outDir,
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
    outDir,
    files,
  );
  if (wantDart) {
    _crossCheck('Dart', dartVerdicts, dartCandidates);
  }

  // -- 5b. Experimental peak-based detection -----------------------------

  if (_peaksArg == '1') {
    section('5b. experimental peak detection (zone-aware sign)');
    _experimentalPeakPass(rectified, face, hole, threshold, outDir, files);
  }

  // -- 6. Instrumented OpenCV pass --------------------------------------

  if (wantOpenCv) {
    section('6. instrumented OpenCV pass');
    _instrumentedOpenCvPass(rectified, hole, threshold, outDir, files);
  }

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

Homography _calibrate(img.Image photo, Directory outDir, List<String> files) {
  final spec = _calibArg.split(':');
  switch (spec.first) {
    case 'auto':
      // The replay mirrors ring_homography.dart's estimate() step by
      // step, printing why each stage rejects — and yields the
      // ellipse for the calibration overlay even when the real
      // estimator said no.
      final replay = _ringEstimatorReplay(photo);
      final real = const RingHomographyEstimator().estimate(photo);
      if (real == null && replay == null) {
        throw StateError(
          'automatic calibration found nothing usable — rerun with '
          'CALIB=rim:cx,cy,r or CALIB=manual:px,py;px,py;px,py;px,py',
        );
      }
      if (real == null) {
        print(
          'real estimator: REJECTED (see replay reasons above) — '
          'PROCEEDING with the replay ellipse for debugging; the app '
          'would have fallen back to manual taps here',
        );
      } else {
        print('real estimator: homography accepted');
      }
      final homography = real ?? replay!.homography;
      files.add(
        _save(
          outDir,
          '11_calib.png',
          _encodeCalibOverlay(photo, homography, ellipse: replay?.ellipse),
        ),
      );
      return homography;
    case 'none':
      print('identity transform: the photo is treated as rectified');
      return Homography.identity();
    case 'rim':
      final parts = spec[1].split(',').map(double.parse).toList();
      final (cx, cy, r) = (parts[0], parts[1], parts[2]);
      final homography = _homographyFromCircle(cx, cy, r);
      print('rim circle calibration: center ($cx, $cy), radius $r');
      files.add(
        _save(outDir, '11_calib.png', _encodeCalibOverlay(photo, homography)),
      );
      return homography;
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
      files.add(
        _save(outDir, '11_calib.png', _encodeCalibOverlay(photo, homography)),
      );
      return homography;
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
  final integral = _IntegralImage(rectified);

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

/// Prefix sums of Rec. 601 luminance. Verbatim copy of
/// DartCvEngine._IntegralImage. KEEP IN SYNC.
class _IntegralImage {
  _IntegralImage(img.Image image)
    : _width = image.width,
      _height = image.height,
      _sum = _build(image);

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

// -- Experimental peak-based detection --------------------------------------

/// v2 detection prototype (tool-only; see the session notes in this
/// file's header). Instead of thresholding the response into blobs
/// and shape-filtering them — which merges clustered holes into
/// blobs that die on the area/eccentricity filters — detect local
/// maxima of the response directly:
///
/// - the sign is chosen per ZONE (the rectification tells us where
///   the black zone is): dark response on gold/red/blue/white, light
///   response only inside the black annulus — creases and tears in
///   the outer zones no longer fire the light sign;
/// - non-maximum suppression at ~0.8 hole diameters separates
///   touching holes;
/// - optional moat test (MOAT=1): a real hole's response collapses
///   just outside it; a ridge (zone line) keeps burning along its
///   length.
List<ArrowCandidate> _experimentalPeakPass(
  img.Image rectified,
  TargetFace face,
  double hole,
  double threshold,
  Directory outDir,
  List<String> files,
) {
  final width = rectified.width;
  final height = rectified.height;
  final integral = _IntegralImage(rectified);

  final innerHalf = math.max(1, (hole / 2).round());
  final outerHalf = math.max(innerHalf + 1, (1.5 * hole).round());

  final center = (math.min(width, height) - 1) / 2;
  final faceRadius = center;
  final sep = math.max(1, (0.8 * hole).floor());
  final wantMoat = _moatArg == '1';
  final useZncc = _responseArg == 'zncc';
  final effectiveThreshold = useZncc ? double.parse(_scoreArg) : threshold;

  // The black zone of a 10-zone WA face: radial 0.6–0.8 (padded a
  // little for calibration slop). Light-on-dark detection is only
  // legitimate there.
  bool blackZone(double radial) => radial >= 0.55 && radial <= 0.85;

  // The box-contrast (DoB) response is always computed: it is the
  // detector in DoB mode, and the contrast gate over ZNCC peaks in
  // ZNCC mode (ZNCC alone lights up on noise in near-flat regions,
  // where its local-std denominator collapses).
  final dob = Float32List(width * height);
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
      dob[y * width + x] = outer - inner;
    }
  }
  final response = useZncc ? _diskZncc(rectified, hole) : dob;

  double responseAt(int x, int y) {
    final v = response[y * width + x];
    final dx = x - center;
    final dy = y - center;
    final radial = math.sqrt(dx * dx + dy * dy) / faceRadius;
    if (useZncc) {
      // ZNCC is negative for a DARK disk, positive for a LIGHT one:
      // flip outside the black zone so holes are always positive.
      return blackZone(radial) ? v : -v;
    }
    return blackZone(radial) ? -v : v;
  }

  final peaks = <(int, int, double)>[];
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final v = responseAt(x, y);
      if (v < effectiveThreshold) continue;
      final dx = x - center;
      final dy = y - center;
      final distance = math.sqrt(dx * dx + dy * dy);
      if (distance > faceRadius * 1.02) continue;

      // Contrast gate (ZNCC mode): a peak must also clear the
      // box-contrast threshold with the zone-corrected sign.
      if (useZncc) {
        final radial = distance / faceRadius;
        final contrast = blackZone(radial)
            ? -dob[y * width + x]
            : dob[y * width + x];
        if (contrast < threshold) continue;
      }

      // Local maximum in the suppression window; equal values fall
      // to the lexicographically first pixel, so plateaus (ridge
      // tops) yield one peak, not hundreds.
      var isMax = true;
      for (
        var wy = math.max(0, y - sep);
        wy <= math.min(height - 1, y + sep) && isMax;
        wy++
      ) {
        for (
          var wx = math.max(0, x - sep);
          wx <= math.min(width - 1, x + sep);
          wx++
        ) {
          final w = responseAt(wx, wy);
          if (w > v || (w == v && (wy < y || (wy == y && wx < x)))) {
            isMax = false;
            break;
          }
        }
      }
      if (!isMax) continue;

      if (wantMoat) {
        // The response just outside a true hole collapses; a ridge
        // keeps burning along its length. Sample a ring at ~1.1
        // hole diameters and require most of it to be quiet.
        var quiet = 0;
        const samples = 12;
        for (var i = 0; i < samples; i++) {
          final a = 2 * math.pi * i / samples;
          final sx = (x + 1.1 * hole * math.cos(a)).round();
          final sy = (y + 1.1 * hole * math.sin(a)).round();
          if (sx < 0 || sy < 0 || sx >= width || sy >= height) continue;
          if (responseAt(sx, sy) < threshold) quiet++;
        }
        if (quiet < samples * 0.6) continue;
      }

      peaks.add((x, y, v));
    }
  }

  // Zone breakdown: which ring each peak landed in.
  final byZone = <int, int>{};
  for (final (x, y, _) in peaks) {
    final radial =
        math.sqrt((x - center) * (x - center) + (y - center) * (y - center)) /
        faceRadius;
    final zone = math.min(9, (radial * 10).floor());
    final value = 10 - zone;
    byZone[value] = (byZone[value] ?? 0) + 1;
  }
  final zoneText = byZone.entries.toList()
    ..sort((a, b) => b.key.compareTo(a.key));
  print(
    'peaks: ${peaks.length} '
    '(by ring: ${zoneText.map((e) => '${e.key}×${e.value}').join(' ')})',
  );
  final sortedPeaks = peaks.toList()..sort((a, b) => b.$3.compareTo(a.$3));
  for (final (x, y, v) in sortedPeaks) {
    final radial =
        math.sqrt((x - center) * (x - center) + (y - center) * (y - center)) /
        faceRadius;
    print(
      '  face(${(2 * x / (width - 1) - 1).toStringAsFixed(3)}, '
      '${(2 * y / (height - 1) - 1).toStringAsFixed(3)})  '
      'peak ${v.toStringAsFixed(0)}  ring '
      '${10 - math.min(9, (radial * 10).floor())}',
    );
  }

  final candidates = [
    for (final (x, y, v) in sortedPeaks)
      ArrowCandidate(
        spot: 0,
        x: 2 * x / (width - 1) - 1,
        y: 2 * y / (height - 1) - 1,
        confidence: useZncc ? v : (v / 96).clamp(0.0, 1.0),
      ),
  ];
  files.add(
    _save(
      outDir,
      '14_candidates_peaks.png',
      _encodeCandidateOverlay(rectified, candidates, hole),
    ),
  );
  return candidates;
}

/// Zero-mean normalized cross-correlation of the grayscale image
/// with a hole-diameter disk template: +1 where a bright disk of
/// exactly the hole scale sits (a light hole in the black zone), −1
/// for a dark disk (a hole on the light zones), ~0 for flat areas
/// and for thin lines (creases, zone boundaries), which cannot
/// correlate with a disk.
Float32List _diskZncc(img.Image rectified, double hole) {
  final width = rectified.width;
  final height = rectified.height;

  // Window = the template's bounding box (odd side, hole-sized).
  var box = math.max(3, hole.ceil());
  if (box.isEven) box += 1;
  final half = box ~/ 2;
  final radius = hole / 2;

  // Gray + prefix sums of g and g².
  final g = Float32List(width * height);
  final sum = Float64List((width + 1) * (height + 1));
  final sumSq = Float64List((width + 1) * (height + 1));
  for (var y = 0; y < height; y++) {
    var rowSum = 0.0;
    var rowSumSq = 0.0;
    for (var x = 0; x < width; x++) {
      final p = rectified.getPixel(x, y);
      final v = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      g[y * width + x] = v;
      rowSum += v;
      rowSumSq += v * v;
      sum[(y + 1) * (width + 1) + x + 1] =
          sum[y * (width + 1) + x + 1] + rowSum;
      sumSq[(y + 1) * (width + 1) + x + 1] =
          sumSq[y * (width + 1) + x + 1] + rowSumSq;
    }
  }
  double boxSum(Float64List integral, int x0, int y0, int x1, int y1) {
    final stride = width + 1;
    return integral[(y1 + 1) * stride + x1 + 1] -
        integral[y0 * stride + x1 + 1] -
        integral[(y1 + 1) * stride + x0] +
        integral[y0 * stride + x0];
  }

  // Disk row spans and the template normalization constants.
  final spans = <int>[];
  final spanRows = <int>[];
  var diskArea = 0.0;
  for (var dy = -half; dy <= half; dy++) {
    final w = math.sqrt(math.max(0, radius * radius - dy * dy)).floor();
    if (w < 0) continue;
    spans.add(w);
    spanRows.add(dy);
    diskArea += 2 * w + 1;
  }
  final boxArea = (2 * half + 1) * (2 * half + 1);
  final meanT = diskArea / boxArea;
  // Σ(t−t̄)² for the 0/1 disk template.
  final normT = math.sqrt(
    diskArea * (1 - meanT) * (1 - meanT) + (boxArea - diskArea) * meanT * meanT,
  );

  final score = Float32List(width * height);
  for (var y = half; y < height - half; y++) {
    for (var x = half; x < width - half; x++) {
      final boxG = boxSum(sum, x - half, y - half, x + half, y + half);
      final boxGSq = boxSum(sumSq, x - half, y - half, x + half, y + half);
      final variance = boxGSq / boxArea - (boxG / boxArea) * (boxG / boxArea);
      if (variance <= 1e-6) continue;
      // Σ g·(t−t̄) = Σ_disk g − t̄·Σ_box g.
      var diskG = 0.0;
      for (var i = 0; i < spanRows.length; i++) {
        final dy = spanRows[i];
        final w = spans[i];
        diskG += boxSum(sum, x - w, y + dy, x + w, y + dy);
      }
      final numerator = diskG - meanT * boxG;
      score[y * width + x] =
          numerator / (math.sqrt(variance * boxArea) * normT);
    }
  }
  return score;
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
      '  face(${candidate.x.toStringAsFixed(3)}, '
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
  cv.RotatedRect? ellipse,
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
  // inner zone boundaries yellow.
  const zoneCount = 10;
  final toPhoto = homography.inverse;
  for (var zone = 1; zone <= zoneCount; zone++) {
    final color = zone == zoneCount
        ? img.ColorRgb8(0, 255, 0)
        : img.ColorRgb8(255, 255, 0);
    _drawWarpedCircle(overlay, toPhoto, zone / zoneCount, color);
  }
  if (ellipse != null) {
    // The fitted rim ellipse in white.
    final center = ellipse.center;
    var majorAngle = ellipse.angle * math.pi / 180;
    var majorLength = ellipse.size.width;
    var minorLength = ellipse.size.height;
    if (ellipse.size.height > ellipse.size.width) {
      majorAngle += math.pi / 2;
      majorLength = ellipse.size.height;
      minorLength = ellipse.size.width;
    }
    for (var i = 0; i <= 96; i++) {
      final t = 2 * math.pi * i / 96;
      final x =
          center.x +
          majorLength / 2 * math.cos(t) * math.cos(majorAngle) -
          minorLength / 2 * math.sin(t) * math.sin(majorAngle);
      final y =
          center.y +
          majorLength / 2 * math.cos(t) * math.sin(majorAngle) +
          minorLength / 2 * math.sin(t) * math.cos(majorAngle);
      _setPixelClamped(overlay, x, y, img.ColorRgb8(255, 255, 255));
    }
  }
  return img.encodePng(overlay);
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

String _save(Directory dir, String name, Uint8List bytes) {
  final file = File('${dir.path}/$name');
  file.writeAsBytesSync(bytes);
  return file.path;
}
