/// Hole tracking: positions of already-counted arrows on the physical
/// face in use (docs/DESIGN.md, "Hole subtraction"), and matching of
/// detected hole candidates against them.
///
/// A photo of the face shows *every* hole since the paper was last
/// changed, so recognition results must be reconciled with history
/// before they become arrows. Crucially, that reconciliation is
/// *visible and reversible*: arrows sometimes land in an old hole (or
/// very close to one), so a candidate matching a known hole is dimmed
/// in the confirmation UI but can be promoted back to "new" by the
/// user. Matching therefore lives here, in the confirmation layer —
/// never hidden inside a recognition engine.
library;

import 'dart:math' as math;

import 'session.dart';
import 'target_face.dart';

/// An already-counted arrow hole on the face in use: where it is, which
/// spot, and what it scored (rendering context for the confirmation UI).
class ArrowHole {
  const ArrowHole({
    required this.spot,
    required this.x,
    required this.y,
    required this.value,
    this.isX = false,
  });

  /// Index of the spot on a multi-spot face (0 on single-spot faces).
  final int spot;

  /// Face-normalized, spot-local position.
  final double x;
  final double y;

  final int value;
  final bool isX;
}

/// A hole detected in a (perspective-corrected) target photo. Score
/// value and X are derived by the confirmation layer via `scoreArrow`;
/// the engine only reports geometry.
class ArrowCandidate {
  const ArrowCandidate({
    required this.spot,
    required this.x,
    required this.y,
    this.confidence = 1,
  });

  final int spot;

  /// Face-normalized, spot-local position.
  final double x;
  final double y;

  /// Engine self-assessment, 0..1.
  final double confidence;
}

/// A candidate paired with its verdict: [knownHole] is null when the
/// candidate is a new arrow; otherwise the candidate sits on/near that
/// already-counted hole and the user decides whether to promote it.
class CandidateMatch {
  const CandidateMatch({required this.candidate, this.knownHole});

  final ArrowCandidate candidate;
  final ArrowHole? knownHole;

  /// True when this looks like an already-counted hole.
  bool get matchesKnown => knownHole != null;
}

/// Hole-matching tolerance in face-normalized units: roughly one hole
/// diameter (two shaft radii) relative to the face radius.
double holeTolerance(TargetFace face) =>
    2 * face.shaftRadiusMm / (face.radiusCm * 10);

/// Matches detected candidates against the known holes on the face.
///
/// Each candidate is paired with its nearest known hole on the same
/// spot within [holeTolerance] of [face]; each known hole matches at
/// most one candidate (closest first, greedy). Unmatched candidates
/// are new arrows. The result preserves the candidate order.
List<CandidateMatch> matchAgainstKnownHoles({
  required List<ArrowCandidate> candidates,
  required List<ArrowHole> knownHoles,
  required TargetFace face,
}) {
  final tolerance = holeTolerance(face);

  // All (candidate, hole) pairs within tolerance, closest first.
  final pairs = <(int candidate, int hole, double distance)>[];
  for (var ci = 0; ci < candidates.length; ci++) {
    final candidate = candidates[ci];
    for (var hi = 0; hi < knownHoles.length; hi++) {
      final hole = knownHoles[hi];
      if (hole.spot != candidate.spot) continue;
      final distance = math.sqrt(
        math.pow(candidate.x - hole.x, 2) + math.pow(candidate.y - hole.y, 2),
      );
      if (distance <= tolerance) {
        pairs.add((ci, hi, distance));
      }
    }
  }
  pairs.sort((a, b) => a.$3.compareTo(b.$3));

  final matchedHole = List<int?>.filled(candidates.length, null);
  final holeTaken = List<bool>.filled(knownHoles.length, false);
  for (final (ci, hi, _) in pairs) {
    if (matchedHole[ci] == null && !holeTaken[hi]) {
      matchedHole[ci] = hi;
      holeTaken[hi] = true;
    }
  }

  return [
    for (var ci = 0; ci < candidates.length; ci++)
      CandidateMatch(
        candidate: candidates[ci],
        knownHole: matchedHole[ci] == null
            ? null
            : knownHoles[matchedHole[ci]!],
      ),
  ];
}

/// Positions of already-counted arrows on the current physical face.
///
/// Pass the session's ends *before* the end being scored. Holes
/// accumulate across ends until an end marked [ShootingEnd.isNewFace]
/// (fresh paper), which resets tracking; only arrows with positions
/// can be tracked — value-picker arrows are invisible to this
/// (documented limitation, see DESIGN.md).
///
/// Scope: face lifetime is tracked within one session. Holes from an
/// earlier session shot on the same paper are not included.
List<ArrowHole> knownHoles(List<ShootingEnd> ends) {
  final holes = <ArrowHole>[];
  for (final end in ends) {
    if (end.isNewFace) {
      holes.clear();
    }
    for (final arrow in end.arrows) {
      if (arrow.hasPosition) {
        holes.add(
          ArrowHole(
            spot: arrow.spot,
            x: arrow.x!,
            y: arrow.y!,
            value: arrow.value,
            isX: arrow.isX,
          ),
        );
      }
    }
  }
  return holes;
}
