/// Classical relabel of an external COCO pool (task B, session 1).
///
/// Runs the app's LEAN single-face pipeline — processPhoto →
/// AutoCalibration → rectifyToFace → checkLayout — over every photo
/// of a COCO-format pool and emits verdict-gated rim-keypoint
/// labels: the four outer-ring extremes in face space — top
/// (0,-1), right (1,0), bottom (0,1), left (-1,0) — mapped through
/// the calibrated homography into PROCESSED-photo pixels.
///
/// Why: the pool's annotations offer only a target bbox, and the
/// circle pseudo-labels derived from it taught nothing (a model
/// trained on them converges to the trivial predict-center
/// baseline). The experiment here: the classical chain plus the
/// #62 layout check as the gate yields true, ellipse-aware rim
/// keypoints. Photos whose target is not a 10-zone single face
/// fail the check and drop — that is the intended filter. The face
/// is `face40Single`: the 10-zone zone fractions are
/// size-independent, so this geometry serves any physical
/// single-face size.
///
/// LEAN mode by design: no engines, no overlays, no candidate
/// detection — calibration + layout check only (target well under
/// 5 s per photo; the full debug harness spends 30–60 s per photo
/// on things this pass skips).
///
/// Privacy: pools are private data living outside the repo; this
/// tool takes the pool path as a define and encodes nothing about
/// any specific pool. Outputs default under gitignored debug_out/.
///
/// Usage (native assets only build under `flutter test`):
///
/// ```
/// flutter test tool/pool_relabel_test.dart \
///   --dart-define=POOL='debug_photos/<coco dir>'
/// ```
///
/// Config, all via --dart-define:
/// - POOL  (required) COCO root holding train/ valid/ test/ splits,
///         each with `_annotations.coco.json`;
/// - OUT   output dir (default `debug_out/pool-relabel`);
/// - LIMIT cap on photos, after the deterministic source-name sort
///         (smoke runs).
///
/// Outputs in OUT:
/// - `labels.json` — a JSON array with one record per KEPT photo:
///   file (relative to the pool root), split, the four keypoints
///   (top/right/bottom/left, processed-photo pixels), the
///   homography (photo→face, row-major), the processed photo's
///   dimensions, the check's reason, and
///   `"provenance": "classical"`;
/// - `report.txt` — per-split outcome counts, rejection-reason
///   histograms, wall-time stats, and the GT cross-check: the
///   keypoint diamond vs the pool's own target bbox (center
///   offset / size ratio, medians and p90s; gross mismatches
///   listed by filename). GT validates the labels; it never makes
///   them;
/// - `progress.log` — one line per photo, written as the run goes.
library;

// print() is the harness's output interface, not stray app logging.
// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/photos/photo_processing.dart';
import 'package:upshot/photos/rectify.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/layout_check.dart';

// -- Config ----------------------------------------------------------------

const _poolArg = String.fromEnvironment('POOL');
const _outArg = String.fromEnvironment(
  'OUT',
  defaultValue: 'debug_out/pool-relabel',
);
const _limitArg = String.fromEnvironment('LIMIT', defaultValue: '');

/// A GT size-ratio excursion beyond 20% is a gross mismatch worth
/// listing by filename in the report.
const _grossSizeRatio = 0.20;

void main() {
  test(
    'pool classical relabel',
    _run,
    timeout: const Timeout(Duration(minutes: 60)),
  );
}

// -- Pool model ------------------------------------------------------------

/// The pool's target annotation: an axis-aligned box around the
/// (possibly sheared) face, in ORIGINAL-photo pixels.
class _TargetBox {
  const _TargetBox(this.x, this.y, this.w, this.h);

  final double x;
  final double y;
  final double w;
  final double h;

  double get cx => x + w / 2;
  double get cy => y + h / 2;
}

/// One pool photo: where it lives, its original dimensions, and its
/// single GT target box — everything the cross-check needs.
class _PoolPhoto {
  const _PoolPhoto({
    required this.split,
    required this.fileName,
    required this.sourceName,
    required this.target,
    required this.photoWidth,
    required this.photoHeight,
  });

  final String split;
  final String fileName;
  final String sourceName;
  final _TargetBox target;
  final int photoWidth;
  final int photoHeight;

  String get relativePath => '$split/$fileName';
}

class _PoolLoad {
  const _PoolLoad(this.photos, this.skipped);

  final List<_PoolPhoto> photos;
  final Map<String, int> skipped;
}

/// Strips the export suffix: `foo_jpg.rf.<hash>` → `foo` (augmented
/// copies of one source share the stripped name). First occurrence
/// wins, split order train/valid/test — the training adapter's
/// `load_coco` semantics, so labels cover exactly the photo set the
/// training side would consume.
String _sourceNameOf(String fileName) {
  final name = fileName.replaceAll(
    RegExp(r'\.(jpg|jpeg|png|webp)$', caseSensitive: false),
    '',
  );
  return name.replaceAll(
    RegExp(r'_(jpg|jpeg|png|webp)\.rf\.[0-9a-f]+$', caseSensitive: false),
    '',
  );
}

/// Parses the COCO splits: dedupe augmented copies, keep
/// single-target photos. The target box feeds ONLY the report's
/// cross-check — the labels themselves never read it.
_PoolLoad _loadPool(Directory root) {
  final photos = <_PoolPhoto>[];
  final seen = <String>{};
  final skipped = <String, int>{};
  void skip(String reason) => skipped[reason] = (skipped[reason] ?? 0) + 1;
  for (final split in ['train', 'valid', 'test']) {
    final file = File('${root.path}/$split/_annotations.coco.json');
    if (!file.existsSync()) {
      skip('missing split $split');
      continue;
    }
    final coco = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final idToName = <int, String>{
      for (final c in coco['categories'] as List)
        (c as Map<String, dynamic>)['id'] as int: c['name'] as String,
    };
    final targetId = idToName.entries
        .firstWhere((e) => e.value == 'target')
        .key;
    final images = <int, Map<String, dynamic>>{
      for (final i in coco['images'] as List)
        (i as Map<String, dynamic>)['id'] as int: i,
    };
    final byImage = <int, List<Map<String, dynamic>>>{};
    for (final a in coco['annotations'] as List) {
      final ann = a as Map<String, dynamic>;
      byImage.putIfAbsent(ann['image_id'] as int, () => []).add(ann);
    }
    for (final entry in images.entries) {
      final fileName = entry.value['file_name'] as String;
      final sourceName = _sourceNameOf(fileName);
      if (!seen.add(sourceName)) {
        continue; // augmented copy of an already-seen source
      }
      final anns = byImage[entry.key] ?? const [];
      final targets = anns.where((a) => a['category_id'] == targetId).toList();
      if (targets.length != 1) {
        skip(
          targets.isEmpty ? 'no target box' : '${targets.length} target boxes',
        );
        continue;
      }
      final b = targets[0]['bbox'] as List;
      photos.add(
        _PoolPhoto(
          split: split,
          fileName: fileName,
          sourceName: sourceName,
          target: _TargetBox(
            (b[0] as num).toDouble(),
            (b[1] as num).toDouble(),
            (b[2] as num).toDouble(),
            (b[3] as num).toDouble(),
          ),
          photoWidth: entry.value['width'] as int,
          photoHeight: entry.value['height'] as int,
        ),
      );
    }
  }
  return _PoolLoad(photos, skipped);
}

// -- Per-photo results -----------------------------------------------------

/// Where a photo landed: the four outcome buckets the report
/// tracks, plus two robustness buckets that keep a long run alive
/// on bad input.
enum _Outcome {
  kept,
  chainRejected,
  checkMismatch,
  checkCantVerify,
  decodeFailed,
  error,
}

/// GT agreement of the classical keypoints against the pool's own
/// target box, in processed-photo pixels.
class _CrossCheck {
  const _CrossCheck({
    required this.centerOffset,
    required this.sizeRatio,
    required this.radialRatio,
  });

  /// |keypoint-diamond bbox center − GT box center|, in GT radii.
  final double centerOffset;

  /// (diamond bbox w + h) / (GT box w + h).
  final double sizeRatio;

  /// Mean keypoint distance from the GT box center, in GT radii —
  /// the rotation-invariant size measure (a rotated diamond's
  /// axis-aligned bbox sits below the GT box by geometry).
  final double radialRatio;
}

class _PhotoResult {
  const _PhotoResult({
    required this.photo,
    required this.outcome,
    required this.reason,
    required this.elapsed,
    this.stage,
    this.keypoints,
    this.homography,
    this.cross,
    this.processedSize,
  });

  final _PoolPhoto photo;
  final _Outcome outcome;
  final String reason;
  final Duration elapsed;

  /// The chain stage that produced the calibration — or the stage
  /// that failed last on chain rejection.
  final String? stage;

  /// Top/right/bottom/left rim keypoints in processed-photo pixels;
  /// set whenever the chain calibrated, whatever the check said.
  final List<(double, double)>? keypoints;

  /// Photo→face homography, set whenever the chain calibrated.
  final Homography? homography;

  /// GT agreement, set whenever the chain calibrated.
  final _CrossCheck? cross;

  /// The processed photo's dimensions (the keypoints' pixel space).
  final ({int width, int height})? processedSize;
}

// -- Run ---------------------------------------------------------------------

void _run() {
  if (_poolArg.isEmpty) {
    throw ArgumentError(
      'POOL is required — see the library docs of this file for usage',
    );
  }
  final pool = Directory(_poolArg);
  if (!pool.existsSync()) {
    throw ArgumentError('POOL directory not found: ${pool.path}');
  }
  final face = face40Single;
  final resolution = recognitionResolution(face);
  final outDir = Directory(_outArg)..createSync(recursive: true);

  final load = _loadPool(pool);
  final photos = [...load.photos]
    ..sort((a, b) => a.sourceName.compareTo(b.sourceName));
  final limit = _limitArg.isEmpty ? null : int.parse(_limitArg);
  if (limit != null && photos.length > limit) {
    photos.removeRange(limit, photos.length);
  }

  final report = <String>[];
  void line(String text) {
    report.add(text);
    print(text);
  }

  line('==============================================================');
  line('pool classical relabel — ${pool.path}');
  line(
    'face ${face.id} (10-zone fractions are size-independent), '
    'rectify resolution $resolution',
  );
  line(
    'pool: ${load.photos.length} single-target photos, '
    '${photos.length} to run${limit != null ? ' (LIMIT=$limit)' : ''}; '
    'skipped by parsing: ${_skippedLine(load.skipped)}',
  );
  line('==============================================================');

  final results = <_PhotoResult>[];
  final progress = File('${outDir.path}/progress.log');
  if (progress.existsSync()) {
    progress.deleteSync();
  }
  final started = DateTime.now();
  for (var i = 0; i < photos.length; i++) {
    final result = _relabelOne(photos[i], pool.path, face, resolution);
    results.add(result);
    progress.writeAsStringSync(_progressLine(i, result), mode: FileMode.append);
    if ((i + 1) % 25 == 0) {
      print('  … ${i + 1}/${photos.length} photos');
    }
  }
  final total = DateTime.now().difference(started);

  final labels = <Map<String, Object>>[
    for (final result in results)
      if (result.outcome == _Outcome.kept)
        {
          'file': result.photo.relativePath,
          'split': result.photo.split,
          'keypoints': [
            for (final point in result.keypoints!) [point.$1, point.$2],
          ],
          'homography': result.homography!.matrix,
          'processed_width': result.processedSize!.width,
          'processed_height': result.processedSize!.height,
          'stage': result.stage!,
          'reason': result.reason,
          'provenance': 'classical',
        },
  ];
  final labelsFile = File('${outDir.path}/labels.json');
  labelsFile.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(labels),
  );

  _reportResults(line, results, labels.length, total, labelsFile);
  File('${outDir.path}/report.txt').writeAsStringSync('${report.join('\n')}\n');
}

/// The lean per-photo pipeline: process → calibrate → rectify →
/// check. All sync — no engines, no overlays, no candidates.
_PhotoResult _relabelOne(
  _PoolPhoto photo,
  String poolPath,
  TargetFace face,
  int resolution,
) {
  final watch = Stopwatch()..start();
  try {
    final bytes = File('$poolPath/${photo.relativePath}').readAsBytesSync();
    final processed = processPhoto(bytes);
    final image = img.decodeImage(processed);
    if (image == null) {
      return _PhotoResult(
        photo: photo,
        outcome: _Outcome.decodeFailed,
        reason: 'processed bytes did not decode',
        elapsed: watch.elapsed,
      );
    }
    final calibration = const AutoCalibration().estimate(image, face);
    final homography = calibration.homography;
    if (homography == null) {
      return _PhotoResult(
        photo: photo,
        outcome: _Outcome.chainRejected,
        reason: calibration.failureReason ?? '(the chain named no reason)',
        elapsed: watch.elapsed,
        stage: calibration.stage.name,
      );
    }
    // The four rim extremes, face space → processed-photo pixels.
    final inverse = homography.inverse;
    final keypoints = [
      inverse.apply(0, -1), // top
      inverse.apply(1, 0), // right
      inverse.apply(0, 1), // bottom
      inverse.apply(-1, 0), // left
    ];
    for (final point in keypoints) {
      if (!point.$1.isFinite || !point.$2.isFinite) {
        return _PhotoResult(
          photo: photo,
          outcome: _Outcome.error,
          reason: 'a rim keypoint maps outside the finite plane',
          elapsed: watch.elapsed,
          stage: calibration.stage.name,
        );
      }
    }
    final rectified = rectifyToFace(image, homography, resolution: resolution);
    final layout = checkLayout(rectified, face);
    return _PhotoResult(
      photo: photo,
      outcome: switch (layout.verdict) {
        LayoutVerdict.pass => _Outcome.kept,
        LayoutVerdict.mismatch => _Outcome.checkMismatch,
        LayoutVerdict.cantVerify => _Outcome.checkCantVerify,
      },
      reason: layout.reason,
      elapsed: watch.elapsed,
      stage: calibration.stage.name,
      keypoints: keypoints,
      homography: homography,
      cross: _crossCheck(keypoints, photo, image.width, image.height),
      processedSize: (width: image.width, height: image.height),
    );
  } catch (error) {
    return _PhotoResult(
      photo: photo,
      outcome: _Outcome.error,
      reason: '$error',
      elapsed: watch.elapsed,
    );
  }
}

/// GT agreement of the classical keypoints. The GT box lives in
/// ORIGINAL-photo pixels, so it is scaled by processPhoto's resize
/// into processed space first.
_CrossCheck _crossCheck(
  List<(double, double)> keypoints,
  _PoolPhoto photo,
  int processedWidth,
  int processedHeight,
) {
  final sx = processedWidth / photo.photoWidth;
  final sy = processedHeight / photo.photoHeight;
  final gw = photo.target.w * sx;
  final gh = photo.target.h * sy;
  final gtCx = photo.target.cx * sx;
  final gtCy = photo.target.cy * sy;
  final gtRadius = (gw + gh) / 4;
  var minX = keypoints.first.$1;
  var maxX = minX;
  var minY = keypoints.first.$2;
  var maxY = minY;
  var distance = 0.0;
  for (final point in keypoints) {
    minX = math.min(minX, point.$1);
    maxX = math.max(maxX, point.$1);
    minY = math.min(minY, point.$2);
    maxY = math.max(maxY, point.$2);
    distance += math.sqrt(
      (point.$1 - gtCx) * (point.$1 - gtCx) +
          (point.$2 - gtCy) * (point.$2 - gtCy),
    );
  }
  final dcx = (minX + maxX) / 2 - gtCx;
  final dcy = (minY + maxY) / 2 - gtCy;
  return _CrossCheck(
    centerOffset: math.sqrt(dcx * dcx + dcy * dcy) / gtRadius,
    sizeRatio: ((maxX - minX) + (maxY - minY)) / (gw + gh),
    radialRatio: distance / keypoints.length / gtRadius,
  );
}

// -- Reporting ----------------------------------------------------------------

void _reportResults(
  void Function(String) line,
  List<_PhotoResult> results,
  int labelCount,
  Duration total,
  File labelsFile,
) {
  final byOutcome = _Outcome.values.map(
    (outcome) => (outcome, results.where((r) => r.outcome == outcome).toList()),
  );

  line('');
  line('==============================================================');
  line('OUTCOMES');
  for (final split in ['train', 'valid', 'test']) {
    final inSplit = results.where((r) => r.photo.split == split).toList();
    if (inSplit.isEmpty) {
      continue;
    }
    line('  $split (${inSplit.length} photos):');
    for (final (outcome, _) in byOutcome) {
      final n = inSplit.where((r) => r.outcome == outcome).length;
      if (n > 0) {
        line('    ${n.toString().padLeft(4)}  ${outcome.name}');
      }
    }
  }
  line('  TOTAL (${results.length} photos):');
  for (final (outcome, bucket) in byOutcome) {
    line('    ${bucket.length.toString().padLeft(4)}  ${outcome.name}');
  }

  line('');
  line('REJECTION HISTOGRAMS');
  line('  chain rejections (reason from the chain):');
  _histogram(
    line,
    results
        .where((r) => r.outcome == _Outcome.chainRejected)
        .map((r) => r.reason),
  );
  line('  check mismatches:');
  _histogram(
    line,
    results
        .where((r) => r.outcome == _Outcome.checkMismatch)
        .map((r) => r.reason),
  );
  line('  check cant-verifies:');
  _histogram(
    line,
    results
        .where((r) => r.outcome == _Outcome.checkCantVerify)
        .map((r) => r.reason),
  );
  line('  kept labels by chain stage:');
  _histogram(
    line,
    results
        .where((r) => r.outcome == _Outcome.kept)
        .map((r) => r.stage ?? '(no stage)'),
  );

  final kept = byOutcome.firstWhere((entry) => entry.$1 == _Outcome.kept).$2;
  line('');
  line('==============================================================');
  line('GT CROSS-CHECK — kept labels vs pool target boxes');
  line('  (${kept.length} photos; GT validates, never labels)');
  _crossStats(line, '  ', kept);
  final gross =
      kept
          .where((r) => (r.cross!.sizeRatio - 1).abs() > _grossSizeRatio)
          .toList()
        ..sort(
          (a, b) => (b.cross!.sizeRatio - 1).abs().compareTo(
            (a.cross!.sizeRatio - 1).abs(),
          ),
        );
  line(
    '  gross size mismatches '
    '(>${(100 * _grossSizeRatio).round()}% off): ${gross.length}',
  );
  for (final result in gross) {
    final cross = result.cross!;
    line(
      '    ${result.photo.relativePath}: '
      'size ${cross.sizeRatio.toStringAsFixed(2)}, '
      'center ${cross.centerOffset.toStringAsFixed(2)}, '
      'radial ${cross.radialRatio.toStringAsFixed(2)}',
    );
  }
  // What the check removed, for the false-reject question: if these
  // buckets agree with GT as well as the kept ones do, the gate is
  // discarding good labels; if they disagree, it is doing its job.
  for (final (outcome, bucket) in byOutcome) {
    if (outcome != _Outcome.checkMismatch &&
        outcome != _Outcome.checkCantVerify) {
      continue;
    }
    line('  $outcome bucket (${bucket.length} photos), for comparison:');
    _crossStats(line, '    ', bucket);
  }

  line('');
  line('==============================================================');
  final times = [for (final r in results) r.elapsed.inMilliseconds]..sort();
  line(
    'TIMING — ${results.length} photos in ${total.inSeconds} s '
    '(${(total.inMilliseconds / math.max(results.length, 1)).round()} ms avg)',
  );
  if (times.isNotEmpty) {
    line(
      '  per photo: median ${times[times.length ~/ 2]} ms, '
      'p90 ${times[(0.9 * (times.length - 1)).floor()]} ms, '
      'max ${times.last} ms (raw lines in progress.log)',
    );
  }
  line('labels.json: $labelCount records → ${labelsFile.path}');
}

void _crossStats(
  void Function(String) line,
  String indent,
  List<_PhotoResult> results,
) {
  final calibrated = results.where((r) => r.cross != null).toList();
  if (calibrated.isEmpty) {
    line('$indent(none calibrated)');
    return;
  }
  final center = [for (final r in calibrated) r.cross!.centerOffset]..sort();
  final size = [for (final r in calibrated) r.cross!.sizeRatio]..sort();
  final radial = [for (final r in calibrated) r.cross!.radialRatio]..sort();
  line(
    '${indent}center offset (GT radii): '
    'median ${_pct(center, .5)}  p90 ${_pct(center, .9)}',
  );
  line(
    '${indent}diamond/GT size ratio: '
    'median ${_pct(size, .5)}  p90 ${_pct(size, .9)}',
  );
  line(
    '${indent}radial ratio (rotation-invariant): '
    'median ${_pct(radial, .5)}  p90 ${_pct(radial, .9)}',
  );
}

/// Collapses a measured reason ("blue→black at 0.42, want 0.60")
/// into its histogram bucket ("blue→black at") — the numbers and
/// parentheticals inside rejection reasons are per-photo
/// measurements, not categories.
String _bucketOf(String reason) {
  final cut = RegExp('[0-9(]').firstMatch(reason)?.start ?? reason.length;
  return reason.substring(0, cut).trim();
}

void _histogram(void Function(String) line, Iterable<String> reasons) {
  final counts = <String, int>{};
  for (final reason in reasons) {
    final bucket = _bucketOf(reason);
    counts[bucket] = (counts[bucket] ?? 0) + 1;
  }
  if (counts.isEmpty) {
    line('    (none)');
    return;
  }
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final entry in entries) {
    line('    ${entry.value.toString().padLeft(4)}× ${entry.key}');
  }
}

String _progressLine(int index, _PhotoResult result) {
  final head =
      '[${index.toString().padLeft(3, '0')}] ${result.photo.sourceName}';
  final ms = '${result.elapsed.inMilliseconds} ms';
  final cross = result.cross;
  if (cross == null) {
    return '$head ${result.outcome.name} ($ms): ${result.reason}\n';
  }
  return ''
      '$head ${result.outcome.name} (${result.stage}, $ms) '
      'center=${cross.centerOffset.toStringAsFixed(2)} '
      'size=${cross.sizeRatio.toStringAsFixed(2)} '
      'radial=${cross.radialRatio.toStringAsFixed(2)}\n';
}

String _skippedLine(Map<String, int> skipped) {
  if (skipped.isEmpty) {
    return 'none';
  }
  return skipped.entries.map((e) => '${e.value}× ${e.key}').join(', ');
}

String _pct(List<double> sorted, double quantile) => sorted.isEmpty
    ? '—'
    : sorted[(quantile * (sorted.length - 1)).floor()].toStringAsFixed(2);
