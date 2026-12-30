/// Dumps the production calibration for a list of photos.
///
/// Runs `arbitratedCalibrationWork` (classical chain + learned rim
/// proposer, verify/refine gate, arbitration) on each job and writes
/// every candidate's homography, verdict and the winner as JSON, so a
/// Python script can compare it with the conic estimator or with
/// ground truth. Homographies are photo → face (rim = 1) in the pixel
/// frame of the decoded photo, whose size is recorded per job.
///
/// Usage:
/// ```
/// flutter test tool/calibration_dump_test.dart \
///   --dart-define=JOBS=debug_out/taskb-compare/jobs.json \
///   --dart-define=OUT=debug_out/taskb-compare/production.json
/// ```
///
/// JOBS is a JSON list of `{id, path, face}` with face one of
/// `face40Single`, `metricFace60`, `metricFace80`, `metricFace122`.
///
/// `--dart-define=CONIC=true` adds the learned-conic proposer (the app's
/// `LEARNED_CONIC` arm) from the ring-edge models in `assets/models`.
library;

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/learned_inference.dart';
import 'package:upshot/recognition/learned_rim.dart';
import 'package:upshot/recognition/ring_edge_evidence.dart';

const _jobsArg = String.fromEnvironment('JOBS');
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/taskb-compare/production.json',
);

const _conicArg = bool.fromEnvironment('CONIC');

const _faces = <String, TargetFace>{
  'face40Single': face40Single,
  'metricFace60': metricFace60,
  'metricFace80': metricFace80,
  'metricFace122': metricFace122,
};

Map<String, Object?> _candidate(CalibrationCandidate c) => {
  'stage': c.stage.name,
  'accepted': c.accepted,
  'verdict': c.verdict?.name,
  'refinement_scale_error': c.refinementScaleError,
  'failure_reason': c.failureReason,
  'geometric_disagreement': c.geometricDisagreement,
  'matrix': c.homography?.matrix,
};

Future<void> main() async {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('production calibration dump', () async {
    if (_jobsArg.isEmpty) throw ArgumentError('JOBS is required');
    if (!liteRtAvailable) {
      throw StateError('the LiteRT native library is unavailable');
    }
    final jobs = (json.decode(File(_jobsArg).readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    final model = File(learnedRimModelAsset).readAsBytesSync();
    final learned = LearnedRimEstimator(inference: learnedRimInference(model));

    final conic = _conicArg
        ? RingEdgeEvidence(
            photoInference: ringEdgeInference(
              File('assets/models/ring_edge_640.litert').readAsBytesSync(),
            ),
            faceInference: ringEdgeInference(
              File('assets/models/ring_edge_384.litert').readAsBytesSync(),
            ),
          )
        : null;

    final rows = <Map<String, Object?>>[];
    for (final job in jobs) {
      final row = <String, Object?>{'id': job['id'], 'path': job['path']};
      try {
        final bytes = File(job['path'] as String).readAsBytesSync();
        final photo = decodePhotoBytes(bytes);
        if (photo == null) throw StateError('undecodable photo');
        row['width'] = photo.width;
        row['height'] = photo.height;
        final watch = Stopwatch()..start();
        final result = await arbitratedCalibrationWork(
          bytes,
          _faces[job['face']]!,
          learned: learned,
          learnedConic: conic,
        )();
        row['ms'] = watch.elapsedMilliseconds;
        row['candidates'] = [
          for (final c in result?.candidates ?? const <CalibrationCandidate>[])
            _candidate(c),
        ];
        row['winner'] = result?.winner == null
            ? null
            : _candidate(result!.winner!);
      } on Object catch (error) {
        row['error'] = error.runtimeType.toString();
      }
      rows.add(row);
      final winner = row['winner'] as Map<String, Object?>?;
      print('${job['id']}: ${row['error'] ?? winner?['stage'] ?? 'no winner'}');
    }

    final out = File(_outArg)..parent.createSync(recursive: true);
    out.writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({'rows': rows})}\n',
    );
    print('wrote ${out.path}');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
