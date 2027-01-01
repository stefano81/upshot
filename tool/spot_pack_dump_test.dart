/// Rectifies the spots of your own 3-spot photos for hole labelling
/// (tooling, not app code).
///
/// Runs the app's own path — `processPhoto` (the 1600 px cap),
/// the sheet fit, `verifySpotCalibration` — and writes each spot's
/// rectified face, exactly as the recognition engine would see it,
/// plus an annotator manifest (`kind: hole-eval`) with the bundled
/// engine's detections as gray suggestions to accept or ignore.
///
/// The engine's frame puts the rim on the image border, so a few
/// percent of calibration error clips the outer zone and the misses
/// beside it. Labelling therefore happens on a padded view
/// (`<id>-spotN.png`, [_padScale]× the face radius through the same
/// homography); the engine-frame image (`<id>-spotN.engine.png`) is
/// what gets evaluated. Each item records `pad_scale` and the
/// engine-frame path; labels map back with
/// `engine = (pad_norm * pad_scale + 1) / 2 * (engine_size - 1)`,
/// where `pad_norm = 2 * pad_px / (pad_size - 1) - 1`.
///
/// Usage:
/// ```
/// flutter test tool/spot_pack_dump_test.dart \
///   --dart-define=JOBS=debug_out/own-photos/jobs.json \
///   --dart-define=OUT=debug_out/annotation/own-photos
/// ```
///
/// `JOBS` is a JSON list of `{"id", "path", "layout"}` with layout
/// `3spot` (vertical) or `3spot-tri` (triangular).
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/learned_engine.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/sheet_calibration.dart';

const _jobsArg = String.fromEnvironment('JOBS');
const _outArg = String.fromEnvironment('OUT');

/// How much more of the face radius the labelling view shows.
const _padScale = 1.25;

/// [homography] seeing [_padScale]× the face radius: face coordinates
/// shrink before the rectifier's unit-radius frame is applied.
Homography _padded(Homography homography) {
  final m = homography.matrix;
  return Homography.fromMatrix([
    for (var i = 0; i < 6; i++) m[i] / _padScale,
    m[6],
    m[7],
    m[8],
  ]);
}

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('rectify spots for labelling', () async {
    if (_jobsArg.isEmpty || _outArg.isEmpty) {
      throw ArgumentError('JOBS and OUT are required');
    }
    if (!liteRtAvailable) {
      throw StateError('the LiteRT native library is unavailable');
    }
    Future<Uint8List> asset(String name) async {
      final data = await rootBundle.load(name);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }

    final engine = LearnedArrowEngine(
      inference: learnedInference(await asset(learnedModelAsset)).call,
      inputSize: learnedModelInputSize,
      spotInference: learnedInference(await asset(learnedSpotModelAsset)).call,
      spotInputSize: learnedSpotModelInputSize,
    );
    final out = Directory(_outArg)..createSync(recursive: true);
    final jobs = (json.decode(File(_jobsArg).readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    final items = <Map<String, Object?>>[];

    for (final job in jobs) {
      final id = job['id'] as String;
      final layout = job['layout'] as String;
      final face = layout == '3spot-tri' ? face40TripleTriangle : face40Triple;
      final photo = decodePhotoBytes(
        processPhoto(File(job['path'] as String).readAsBytesSync()),
      );
      if (photo == null) {
        print('$id: photo did not decode');
        continue;
      }
      final sheet = const SheetCalibrationEstimator().estimate(photo, face);
      if (!sheet.accepted) {
        print('$id: sheet fit rejected (${sheet.rejection})');
        continue;
      }
      final resolution = recognitionResolution(face);
      for (var spot = 0; spot < sheet.spots.length; spot++) {
        final verification = verifySpotCalibration(
          photo,
          face,
          sheet.spots[spot].homography,
          resolution: resolution,
          spot: spot,
        );
        print(
          '$id spot $spot: ${sheet.spots[spot].provenance.name}, '
          'layout ${verification.layout.verdict.name}',
        );
        if (!verification.accepted) continue;
        final rectified = verification.rectified;
        final engineFile = File('${out.path}/$id-spot$spot.engine.png')
          ..writeAsBytesSync(img.encodePng(rectified));
        final padSize = (resolution * _padScale).round();
        final file = File('${out.path}/$id-spot$spot.png')
          ..writeAsBytesSync(
            img.encodePng(
              rectifyToFace(
                photo,
                _padded(verification.rectifiedHomography),
                resolution: padSize,
              ),
            ),
          );
        final detections = await engine.detectArrows(
          RecognitionImage(image: rectified, face: face),
        );
        // Engine frame -> padded frame, per axis.
        double toPad(double engine) =>
            ((2 * engine / (rectified.width - 1) - 1) / _padScale + 1) /
            2 *
            (padSize - 1);
        items.add({
          'id': '$id-spot$spot',
          'path': file.absolute.path,
          'face_type': 'spot',
          'layout': layout == '3spot-tri'
              ? '3spot-triangular'
              : '3spot-vertical',
          'source_id': id,
          'photo_path': job['path'] as String,
          'spot': 0,
          'width': padSize,
          'height': padSize,
          'pad_scale': _padScale,
          'engine_path': engineFile.absolute.path,
          'engine_size': rectified.width,
          'verdict': verification.layout.verdict.name,
          'initial': {
            'status': 'unreviewed',
            'holes': <Object>[],
            'damage': <Object>[],
            'note': '',
          },
          'suggestions': [
            for (final d in detections)
              [
                0,
                toPad((d.x + 1) * (rectified.width - 1) / 2),
                toPad((d.y + 1) * (rectified.width - 1) / 2),
              ],
          ],
        });
      }
    }
    File('${out.path}/manifest.json').writeAsStringSync(
      const JsonEncoder.withIndent(' ')
          .convert({'version': 1, 'kind': 'hole-eval', 'items': items}),
    );
    print('wrote ${items.length} spots to ${out.path}/manifest.json');
  });
}
