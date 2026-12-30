/// Sweeps the gradient-voting rim window over the FITA photos.
///
/// The estimator pins the rim to the strongest radius peak inside
/// [anchor / anchorLow, anchor / anchorHigh] of the colour anchor. Hand
/// taps put its rim about 7% beyond the printed one, so this runs the
/// estimator with several windows and writes each homography, for a
/// script to score against the taps.
///
/// Usage:
/// ```
/// flutter test tool/gradient_window_probe_test.dart \
///   --dart-define=JOBS=debug_out/taskb-compare/jobs.json \
///   --dart-define=OUT=debug_out/taskb-compare/gradient_window.json
/// ```
///
/// VARIANTS is a comma-separated list of `low:high` multiples of the
/// anchor (default: the shipped 1.6:1.887 and three narrower windows).
library;

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/recognition/gradient_voting.dart';

const _jobsArg = String.fromEnvironment(
  'JOBS',
  defaultValue: 'debug_out/taskb-compare/jobs.json',
);
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/taskb-compare/gradient_window.json',
);
const _variantsArg = String.fromEnvironment(
  'VARIANTS',
  defaultValue: '1.6:1.887,1.6:1.75,1.6:1.7,1.55:1.7',
);

void main() {
  test('gradient-voting window sweep', () {
    final jobs = (json.decode(File(_jobsArg).readAsStringSync()) as List)
        .cast<Map<String, dynamic>>()
        .where((j) => (j['set'] as String).startsWith('fita'));
    final variants = [
      for (final v in _variantsArg.split(','))
        (
          name: v,
          low: double.parse(v.split(':')[0]),
          high: double.parse(v.split(':')[1]),
        ),
    ];
    final rows = <Map<String, Object?>>[];
    for (final job in jobs) {
      final photo = img.decodeImage(
        File(job['path'] as String).readAsBytesSync(),
      )!;
      final row = <String, Object?>{'id': job['id']};
      for (final v in variants) {
        final result = GradientVotingEstimator(
          anchorLow: 1 / v.low,
          anchorHigh: 1 / v.high,
        ).estimateDetailed(photo);
        row[v.name] = {
          'matrix': result.homography?.matrix,
          'rejection': result.rejection,
          'rim': result.rimRadius,
          'anchor': result.colorAnchor,
          'rays': result.rayCount,
        };
      }
      rows.add(row);
      print(job['id']);
    }
    File(_outArg)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(json.encode({'rows': rows}));
    print('wrote $_outArg');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
