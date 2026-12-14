/// Hole tracking: positions of already-counted arrows on the physical
/// face in use (docs/DESIGN.md, "Hole subtraction").
///
/// A photo of the face shows *every* hole since the paper was last
/// changed, so recognition must be told which holes are old news. This
/// library computes that set from the session's ends.
library;

import 'session.dart';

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
