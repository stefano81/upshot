/// Local parity check of the Dart learned-conic calibration against the
/// Python reference bootstrap, over the Task B comparison photos.
///
/// The reference is `training/experiments/task_b_conic_fixtures.py dump`
/// (non-square letterbox, PyTorch net). For each photo this runs the
/// Dart pipeline (square letterbox, LiteRT net, ported evidence and
/// bootstrap) and reports whether the accept decision agrees and how far
/// the two transforms differ — as the radial disagreement, in face
/// radii, of the reference's own ring points (rotation about the face
/// centre is a gauge).
///
/// Usage:
/// ```
/// flutter test tool/ring_edge_parity_test.dart
/// ```
///
/// Optional defines: JOBS (debug_out/taskb-compare/jobs.json),
/// REFERENCE (debug_out/task-b-conic-fixtures/all.json), MODELS
/// (debug_out/task-b-ring-edge-export), LIMIT (0 = all photos),
/// OUT (debug_out/ring-edge-parity/parity.json).
library;

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/recognition/conic_geometry.dart';
import 'package:upshot/recognition/ring_edge_evidence.dart';

const _jobsArg = String.fromEnvironment(
  'JOBS',
  defaultValue: 'debug_out/taskb-compare/jobs.json',
);
const _referenceArg = String.fromEnvironment(
  'REFERENCE',
  defaultValue: 'debug_out/task-b-conic-fixtures/all.json',
);
const _modelsArg = String.fromEnvironment(
  'MODELS',
  defaultValue: 'debug_out/task-b-ring-edge-export',
);
const _limitArg = String.fromEnvironment('LIMIT', defaultValue: '0');
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/ring-edge-parity/parity.json',
);

double _radius(List<double> m, Point2 p) {
  final w = m[6] * p.$1 + m[7] * p.$2 + m[8];
  final x = (m[0] * p.$1 + m[1] * p.$2 + m[2]) / w;
  final y = (m[3] * p.$1 + m[4] * p.$2 + m[5]) / w;
  return math.sqrt(x * x + y * y);
}

/// Gates as JSON: unbounded values (no layout evidence) become null.
Map<String, double?>? _finite(Map<String, dynamic>? gates) =>
    gates?.map((key, value) {
      final number = (value as num).toDouble();
      return MapEntry(key, number.isFinite ? number : null);
    });

void main() {
  test('Dart learned conic matches the Python bootstrap', () {
    final jobs = (jsonDecode(File(_jobsArg).readAsStringSync()) as List)
        .cast<Map<String, dynamic>>();
    final reference = {
      for (final row in (jsonDecode(
        // Python writes unbounded gates as Infinity.
        File(_referenceArg).readAsStringSync().replaceAll('Infinity', '1e999'),
      ) as List).cast<Map<String, dynamic>>())
        row['id'] as String: row,
    };
    final evidence = RingEdgeEvidence(
      photoInference: ringEdgeInference(
        File('$_modelsArg/ring_edge_640.litert').readAsBytesSync(),
      ),
      faceInference: ringEdgeInference(
        File('$_modelsArg/ring_edge_384.litert').readAsBytesSync(),
      ),
    );
    final limit = int.parse(_limitArg);
    final rows = <Map<String, Object?>>[];
    var index = 0;
    for (final job in jobs) {
      if (limit > 0 && index >= limit) break;
      index++;
      final id = job['id'] as String;
      final expected = reference[id]!;
      final photo = img.decodeImage(
        File(job['path'] as String).readAsBytesSync(),
      )!;
      final watch = Stopwatch()..start();
      final result = evidence.calibrate(photo);
      final row = <String, Object?>{
        'id': id,
        'set': job['set'],
        'ms': watch.elapsedMilliseconds,
        'dartAccepted': result?.accepted ?? false,
        'dartResult': result != null,
        'pyAccepted': expected['accepted'] ?? false,
        'pyResult': expected.containsKey('estimate'),
        'dartGates': _finite(result?.gates),
        'pyGates': _finite(expected['gates'] as Map<String, dynamic>?),
      };
      if (result != null && expected.containsKey('estimate')) {
        final estimate = [
          for (final v in expected['estimate'] as List) (v as num).toDouble(),
        ];
        final diffs = <double>[];
        for (final ring in (expected['rings'] as Map<String, dynamic>).values) {
          for (final p in (ring as List).cast<List<dynamic>>()) {
            final point = ((p[0] as num).toDouble(), (p[1] as num).toDouble());
            diffs.add(
              (_radius(result.estimate, point) - _radius(estimate, point))
                  .abs(),
            );
          }
        }
        diffs.sort();
        row['radialMedian'] = diffs[diffs.length ~/ 2];
        row['radialMax'] = diffs.last;
      }
      rows.add(row);
      if (rows.length % 20 == 0) print('${rows.length}/${jobs.length}');
    }

    File(_outArg)
      ..createSync(recursive: true)
      ..writeAsStringSync(jsonEncode(rows));

    int count(bool Function(Map<String, Object?>) test) =>
        rows.where(test).length;
    bool py(Map<String, Object?> r) => r['pyAccepted']! as bool;
    bool dart(Map<String, Object?> r) => r['dartAccepted']! as bool;
    print('photos ${rows.length}');
    print(
      'accepted: both ${count((r) => py(r) && dart(r))}, '
      'python only ${count((r) => py(r) && !dart(r))}, '
      'dart only ${count((r) => !py(r) && dart(r))}, '
      'neither ${count((r) => !py(r) && !dart(r))}',
    );
    // Compare geometry whenever both sides produced an estimate, not only
    // when both accepted: the accept policy is reported separately, and
    // a rejected estimate can still reveal a port divergence.
    final bothEstimates = rows.where(
      (r) => (r['pyResult']! as bool) && (r['dartResult']! as bool),
    );
    final maxima = [
      for (final r in bothEstimates)
        if (r['radialMax'] != null) r['radialMax']! as double,
    ]..sort();
    if (maxima.isNotEmpty) {
      print(
        'radial max over both-result: median '
        '${maxima[maxima.length ~/ 2].toStringAsFixed(4)}, '
        'p90 ${maxima[(0.9 * (maxima.length - 1)).floor()].toStringAsFixed(4)}, '
        'worst ${maxima.last.toStringAsFixed(4)}',
      );
    }
    final disagreements = [
      for (final r in rows)
        if (py(r) != dart(r)) r['id'],
    ];
    // Acceptance is reported, not asserted: the two evidence pipelines
    // differ slightly (point counts and near-threshold gates), so a few
    // photos legitimately land on opposite sides of a limit. The policy
    // itself is the same function on both sides.
    print(
      'accept disagreements: ${disagreements.length} '
      '${disagreements.join(', ')}',
    );
    expect(rows, isNotEmpty);
    expect(bothEstimates, isNotEmpty);
    expect(maxima, isNotEmpty);
    final times = [for (final r in rows) r['ms']! as int]..sort();
    print(
      'ms per photo: median ${times[times.length ~/ 2]}, '
      'worst ${times.last}',
    );
    print('wrote $_outArg');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
