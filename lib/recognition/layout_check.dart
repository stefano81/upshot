/// Post-rectification layout check (#62): does the rectified face
/// match the selected face type's printed zone layout?
///
/// Runs on the rectified image (the rim spans the canvas edge, per
/// `rectifyToFace`'s contract) after calibration, before scoring.
/// The measurement is the radial zone-color profile — circles
/// sampled at face radii 0.05…0.95, each sample classified against
/// the WA zone palette — compared against the boundaries implied by
/// the selected [TargetFace]: the metric family paints two zones
/// per color from gold inward (gold 10+9, red 8+7, blue 6+5, black
/// 4+3, white 2+1), so a face's expected boundaries derive from
/// `zoneCount` alone. The 5-zone 3-spot spot (gold to 0.4, red to
/// 0.8, blue to the rim) and the 6-zone compound face (thirds) are
/// the same rule at smaller zone counts.
///
/// Verdicts (#62's three):
///
/// - **pass** — the measured boundaries sit within tolerance of the
///   expected ones; proceed.
/// - **mismatch** — *positive* evidence of the wrong target or type
///   (a boundary displaced beyond tolerance, a non-gold classified
///   center, an inverted color order, or gold running past its zone
///   into classified colors): hard reject into the recovery sheet.
/// - **cantVerify** — too dim to judge, or not the metric color
///   family: proceed without prompt. Dim photos must keep working;
///   they are the reason task B exists.
///
/// Mismatch is displacement-driven, not band-count-driven: on the
/// user-verified debug regression set (2026-12-20) good
/// calibrations displace boundaries by at most 0.05 of the face
/// radius (keystone smears band dominants without meaning
/// wrongness), while wrong locks — inner rings, spots locked as
/// singles — displace by 0.12 or more yet can still match most
/// bands. The tolerance sits between, at 0.075; the dim share at
/// 0.50 (a spot rectified to >50% unclassifiable is the canonical
/// can't-verify case).
library;

import 'dart:math' as math;

import 'package:image/image.dart' as img;

import '../domain/target_face.dart';
import 'face_contracts.dart';

/// One expected color boundary: [color] becomes dominant at [at]
/// (a fraction of the face radius).
typedef LayoutBoundary = ({String color, double at});

/// The check's verdicts. See the library docs for semantics.
enum LayoutVerdict { pass, mismatch, cantVerify }

/// Whether the check measures [face] at all: non-metric color
/// families (maxValue ≠ 10) have no zone table to verify against.
/// The check operationalizes the step-aside as can't-verify
/// (proceed, no prompt — #62's philosophy); the telemetry records
/// it as [SpotLayoutVerdict.skipped].
bool layoutCheckStepsAside(TargetFace face) => face.maxValue != 10;

/// Tunable thresholds; the defaults are tuned on the debug
/// regression set — see the library docs before changing them.
class LayoutCheckThresholds {
  const LayoutCheckThresholds({
    this.boundaryTolerance = 0.075,
    this.dimShare = 0.50,
  });

  /// How far a measured boundary may sit from its expected
  /// position, in face radii. Verified-good ≤ 0.05, wrong locks
  /// ≥ 0.12.
  final double boundaryTolerance;

  /// Above this share of unclassifiable samples the check gives up
  /// (cantVerify) rather than judges.
  final double dimShare;
}

/// What the check found, for the chain's decision and the run
/// record's telemetry (#62 records the verdict per spot, on pass
/// too — the field-success rate needs its denominator).
class LayoutCheckResult {
  const LayoutCheckResult({
    required this.verdict,
    required this.reason,
    required this.expected,
    required this.measured,
    required this.unclassifiableShare,
    required this.bandMatchRate,
  });

  final LayoutVerdict verdict;

  /// Human-readable one-liner for logs and the recovery sheet.
  final String reason;

  /// The expected boundaries for the selected face, in order.
  final List<LayoutBoundary> expected;

  /// The measured first-dominance radius per color, where readable.
  final Map<String, double> measured;

  /// Share of samples that classified against no palette color.
  final double unclassifiableShare;

  /// Share of sampled bands whose dominant color matched the
  /// expectation — telemetry only; the verdict is
  /// displacement-driven (see the library docs).
  final double bandMatchRate;
}

/// The telemetry verdict vocabulary (#63's run-record v2): the
/// check's three operational verdicts plus `skipped` — the check
/// stepping aside entirely for a face it cannot measure. The
/// flow's decisions stay on [LayoutVerdict]; this vocabulary is
/// the record's.
enum SpotLayoutVerdict { pass, mismatch, cantVerify, skipped }

/// One spot's layout-check telemetry, in the run record's shape
/// (#63's v2 `layoutChecks` entry): the compact, sendable summary
/// of a [LayoutCheckResult] — the verdict, the reason, the
/// unclassifiable share, and the measured boundary positions, the
/// measurement layer's quantitative payload (docs/TRAINING.md).
///
/// Pure data: it crosses the recognition isolate's port inside
/// the work result, and the scoring view maps it into the run
/// record.
class SpotLayoutCheck {
  const SpotLayoutCheck({
    required this.spot,
    required this.verdict,
    required this.reason,
    required this.unclassifiableShare,
    required this.measured,
  });

  /// Summarizes [result] as spot [spot] of [face] — the check's
  /// own verdict vocabulary translated to the telemetry's: a face
  /// the check steps aside for ([layoutCheckStepsAside]) reads
  /// `skipped`, not the can't-verify the check operationalizes it
  /// as.
  factory SpotLayoutCheck.fromResult({
    required int spot,
    required TargetFace face,
    required LayoutCheckResult result,
  }) => SpotLayoutCheck(
    spot: spot,
    verdict: layoutCheckStepsAside(face)
        ? SpotLayoutVerdict.skipped
        : switch (result.verdict) {
            LayoutVerdict.pass => SpotLayoutVerdict.pass,
            LayoutVerdict.mismatch => SpotLayoutVerdict.mismatch,
            LayoutVerdict.cantVerify => SpotLayoutVerdict.cantVerify,
          },
    reason: result.reason,
    unclassifiableShare: result.unclassifiableShare,
    measured: result.measured,
  );

  /// The spot this check judged (0 on single faces).
  final int spot;

  final SpotLayoutVerdict verdict;

  /// [LayoutCheckResult.reason], verbatim.
  final String reason;

  /// [LayoutCheckResult.unclassifiableShare] — the field-dimness
  /// proxy (#63: its distribution across real usage is task B's
  /// contingency trigger, as data instead of assertion).
  final double unclassifiableShare;

  /// [LayoutCheckResult.measured]: the measured first-dominance
  /// radius per zone color, in face radii, where readable.
  final Map<String, double> measured;
}

/// The WA zone palette with black and white — the full set the
/// check verifies. Unlike `wa_ink.dart`'s colored-ink-only palette
/// (kept background-safe for calibration anchoring), the check runs
/// on the rectified canvas where the rim is the canvas edge: the
/// black and white bands are part of what must be verified on
/// 10-zone faces.
/// The boundaries the metric family implies for [face]: gold ends
/// at 2/zoneCount, red at 4/zoneCount, blue at its ink-run end,
/// black (10-zone faces only) at 8/zoneCount. White begins where
/// black ends and runs to the rim.
List<LayoutBoundary> expectedBoundaries(TargetFace face) {
  final zc = face.zoneCount;
  final boundaries = <LayoutBoundary>[
    (color: 'R', at: math.min(2 / zc, 1.0)),
    (color: 'B', at: math.min(4 / zc, 1.0)),
  ];
  if (zc > 6) {
    boundaries.add((color: 'K', at: math.min(6 / zc, 1.0)));
    boundaries.add((color: 'W', at: math.min(8 / zc, 1.0)));
  }
  return boundaries;
}

/// Classifies a pixel against [palette] within [tolerance] — the
/// appearance profile's data, threaded from the face type (#185);
/// the palette no longer lives here as an anonymous WA constant.
String? _classify(
  int r,
  int g,
  int b,
  Map<String, (int, int, int)> palette,
  double tolerance,
) {
  String? best;
  var bestDistance = tolerance;
  for (final entry in palette.entries) {
    final (zr, zg, zb) = entry.value;
    final d = math.sqrt(
      (r - zr) * (r - zr) + (g - zg) * (g - zg) + (b - zb) * (b - zb),
    );
    if (d < bestDistance) {
      bestDistance = d;
      best = entry.key;
    }
  }
  return best;
}

/// Runs the layout check on [rectified] (the output of
/// `rectifyToFace`) against the selected [face].
LayoutCheckResult checkLayout(
  img.Image rectified,
  TargetFace face, {
  LayoutCheckThresholds thresholds = const LayoutCheckThresholds(),
}) {
  final profile = FaceAppearanceProfile.of(face);
  final expected = expectedBoundaries(face);
  if (layoutCheckStepsAside(face)) {
    return LayoutCheckResult(
      verdict: LayoutVerdict.cantVerify,
      reason: 'not the metric color family (maxValue ${face.maxValue})',
      expected: expected,
      measured: const {},
      unclassifiableShare: 0,
      bandMatchRate: 0,
    );
  }

  final centerX = (rectified.width - 1) / 2;
  final centerY = (rectified.height - 1) / 2;
  final faceRadius = (math.min(rectified.width, rectified.height) - 1) / 2;

  // Sample circles at 0.05…0.95 like the debug tool these rules
  // were tuned with: 19 bands × 72 samples, read as a circular
  // consensus: 12 angular sectors of 6 samples each, a sector
  // confident only when half its samples agree, a band's label the
  // modal sector label only when at least half the sectors agree.
  // The field review found whole-ring plurality fragile twice:
  // foreign ink from a neighboring target (an oversized rim pulls
  // it into the outer annulus) and dim mid-zones both flip a
  // plurality without ever being what the band is. Consensus makes
  // those bands read unconfident — unreadable — instead of wrong.
  const bands = 19;
  const samples = 72;
  const sectors = 12;
  const samplesPerSector = samples ~/ sectors;
  final dominant = List<String>.filled(bands, 'other');
  var unclassifiable = 0;
  var total = 0;
  var matches = 0;

  for (var band = 0; band < bands; band++) {
    final radius = (band + 1) * 0.05;
    final sectorLabels = List<String>.filled(sectors, 'other');
    for (var sector = 0; sector < sectors; sector++) {
      final counts = <String, int>{};
      for (
        var s = sector * samplesPerSector;
        s < (sector + 1) * samplesPerSector;
        s++
      ) {
        final angle = 2 * math.pi * s / samples;
        final x = (centerX + radius * faceRadius * math.cos(angle)).round();
        final y = (centerY + radius * faceRadius * math.sin(angle)).round();
        if (x < 0 || y < 0 || x >= rectified.width || y >= rectified.height) {
          continue;
        }
        final p = rectified.getPixel(x, y);
        final label =
            _classify(
              p.r.round(),
              p.g.round(),
              p.b.round(),
              profile.zonePalette,
              profile.inkTolerance,
            ) ??
            'other';
        counts[label] = (counts[label] ?? 0) + 1;
        total++;
        if (label == 'other') unclassifiable++;
      }
      final entries = counts.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));
      final winner = entries.isNotEmpty ? entries.first.key : 'other';
      sectorLabels[sector] =
          entries.isNotEmpty && entries.first.value * 2 > samplesPerSector
          ? winner
          : 'other';
    }
    final sectorCounts = <String, int>{};
    for (final label in sectorLabels) {
      if (label == 'other') continue;
      sectorCounts[label] = (sectorCounts[label] ?? 0) + 1;
    }
    final sectorEntries = sectorCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final bandLabel =
        sectorEntries.isNotEmpty && sectorEntries.first.value * 2 >= sectors
        ? sectorEntries.first.key
        : 'other';
    dominant[band] = bandLabel;
    if (bandLabel != 'other' &&
        bandLabel == _expectedColorAt(radius, expected)) {
      matches++;
    }
  }

  // Boundary positions from confident runs: a transition is
  // measured at the midpoint of the mixed run separating the last
  // confident band of the old color from the first confident band
  // of the new one — boundary bands are mixed by nature, so
  // first-confidence alone would read every transition one band
  // late. A mixed run longer than three bands means the boundary
  // is genuinely lost: unmeasured, not guessed.
  final measured = <String, double>{};
  var lastLabel = 'other';
  var lastConfidentBand = -1;
  for (var band = 0; band < bands; band++) {
    final label = dominant[band];
    if (label == 'other') continue;
    if (label == lastLabel) {
      lastConfidentBand = band;
      continue;
    }
    if (lastLabel != 'other' && !measured.containsKey(label)) {
      final runLength = band - lastConfidentBand - 1;
      if (runLength <= 3) {
        measured[label] = (lastConfidentBand + band + 2) * 0.025;
      }
    }
    lastLabel = label;
    lastConfidentBand = band;
  }

  final unclassifiableShare = total == 0 ? 1.0 : unclassifiable / total;
  final bandMatchRate = matches / bands;
  LayoutCheckResult result({
    required LayoutVerdict verdict,
    required String reason,
  }) => LayoutCheckResult(
    verdict: verdict,
    reason: reason,
    expected: expected,
    measured: measured,
    unclassifiableShare: unclassifiableShare,
    bandMatchRate: bandMatchRate,
  );

  if (unclassifiableShare > thresholds.dimShare) {
    return result(
      verdict: LayoutVerdict.cantVerify,
      reason:
          'too dim to judge: '
          '${(100 * unclassifiableShare).round()}% unclassifiable',
    );
  }

  // Positive wrongness — any one of these is a mismatch.

  // The center must be gold — within the inner three bands, because
  // a shot-up face's very center can legitimately read black (a
  // cluster of arrow holes) while gold dominates around it.
  final centerColors = dominant.take(3).toSet();
  if (!centerColors.contains('G') && centerColors.any((c) => c != 'other')) {
    return result(
      verdict: LayoutVerdict.mismatch,
      reason: 'center reads ${dominant[0]}, not gold',
    );
  }

  // The measured colors must appear in palette order — considering
  // only the colors this face actually has: a spurious black inside
  // the gold is a cluster of arrow holes, not a ring.
  final expectedColors = {'G', ...expected.map((b) => b.color)};
  final measuredOrder = measured.keys.where(expectedColors.contains).toList();
  for (var i = 1; i < measuredOrder.length; i++) {
    if (profile.paletteOrder.indexOf(measuredOrder[i]) <=
        profile.paletteOrder.indexOf(measuredOrder[i - 1])) {
      return result(
        verdict: LayoutVerdict.mismatch,
        reason: 'color order inverted: ${measuredOrder.join('→')}',
      );
    }
  }

  // Every readable boundary must sit within tolerance.
  for (final boundary in expected) {
    final at = measured[boundary.color];
    if (at == null) continue;
    // The epsilon: midpoint positions are multiples of 0.025, so a
    // displacement of exactly the tolerance must not flip on
    // binary floating point (0.325 - 0.4 is not exactly 0.075).
    if ((at - boundary.at).abs() > thresholds.boundaryTolerance + 1e-9) {
      return result(
        verdict: LayoutVerdict.mismatch,
        reason:
            '${_boundaryName(boundary.color)} at '
            '${at.toStringAsFixed(2)}, want ${boundary.at.toStringAsFixed(2)}',
      );
    }
  }

  // Gold must not run past its zone into classified colors when the
  // gold→red boundary never became readable.
  final goldEnd = expected.first.at;
  if (!measured.containsKey('R')) {
    for (var band = 0; band < bands; band++) {
      final radius = (band + 1) * 0.05;
      if (radius > goldEnd + thresholds.boundaryTolerance &&
          dominant[band] == 'G') {
        return result(
          verdict: LayoutVerdict.mismatch,
          reason:
              'gold runs past ${goldEnd.toStringAsFixed(2)} '
              'with no red boundary',
        );
      }
    }
  }

  // Pass requires EVERY expected boundary readable. The field
  // review found the partial-readability pass admitting a ~25%
  // scale error whose disproving boundary sat in an unclassifiable
  // region: a pass the check could not fully verify is a lie the
  // record repeats. Partial readability with no contradiction is
  // can't-verify — honest, and behaviorally identical (both
  // verdicts proceed; only the derived-spot gate treats them
  // differently, where strictness is the point).
  final readable = expected.where((b) => measured[b.color] != null).length;
  if (readable < expected.length) {
    return result(
      verdict: LayoutVerdict.cantVerify,
      reason: 'only $readable of ${expected.length} boundaries readable',
    );
  }

  return result(
    verdict: LayoutVerdict.pass,
    reason: 'all ${expected.length} boundaries within tolerance',
  );
}

String _expectedColorAt(double radius, List<LayoutBoundary> expected) {
  var color = 'G';
  for (final boundary in expected) {
    if (radius > boundary.at) {
      color = boundary.color;
    }
  }
  return color;
}

String _boundaryName(String code) => switch (code) {
  'R' => 'gold→red',
  'B' => 'red→blue',
  'K' => 'blue→black',
  'W' => 'black→white',
  _ => code,
};

/// Thrown by the photo flow when a spot's rectified face fails the
/// layout check — the entry into #62's recovery path (change face
/// type, analyze another target, retake, or calibrate manually).
/// The flow's existing failure handling carries it: fall back to
/// tap-to-score, show the reason in developer mode.
class LayoutMismatchException implements Exception {
  const LayoutMismatchException({
    required this.spot,
    required this.result,
    this.reason,
    this.checks = const [],
  });

  /// The spot whose rectified face mismatched (0 on single faces).
  final int spot;

  /// What the check measured.
  final LayoutCheckResult result;

  /// Overrides [result]'s reason when the failure isn't the
  /// measurement itself — the derived-spot gate names what it
  /// rejected ("derived calibration unverifiable — …").
  final String? reason;

  /// The per-spot telemetry computed before the abort, the failing
  /// spot's entry included (#63: a mismatched run is an
  /// interesting run — its verdicts ride the degraded record).
  final List<SpotLayoutCheck> checks;

  @override
  String toString() =>
      'layout mismatch on spot $spot: ${reason ?? result.reason}';
}
