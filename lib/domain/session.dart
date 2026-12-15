/// In-memory session value types.
///
/// These are the domain shapes the UI operates on; drift tables (added
/// later) map onto them. Pure Dart, no Flutter imports.
library;

/// How an arrow's score was determined (docs/DESIGN.md, "Arrow
/// provenance") — doubles later as a measure of recognizer accuracy.
enum ArrowSource { manual, recognized, corrected }

/// One scored arrow.
///
/// [x], [y] are face-normalized, spot-local coordinates (see [TargetFace]
/// docs) and are null when only a value was recorded (value-picker input,
/// or a recognized arrow the user did not position).
class ScoredArrow {
  const ScoredArrow({
    required this.value,
    this.isX = false,
    this.spot = 0,
    this.x,
    this.y,
    this.source = ArrowSource.manual,
    this.engine,
  });

  /// Points scored; 0 = miss.
  final int value;

  /// Landed in the inner-10 ring (only meaningful when value is 10).
  final bool isX;

  /// Index of the spot hit on multi-spot faces (0 on single-spot
  /// faces). Coordinates are relative to this spot.
  final int spot;

  final double? x;
  final double? y;
  final ArrowSource source;

  /// Which recognition engine was involved (a `RecognitionEngineId`
  /// name) when [source] is `recognized` or `corrected`; null for
  /// manual arrows. Records the provider behind each arrow so
  /// recognizer accuracy can be compared across engines.
  final String? engine;

  /// Scorecard notation: `X`, `M` or the plain number.
  String get notation => isX ? 'X' : (value == 0 ? 'M' : '$value');

  /// Whether positional (grouping) statistics can use this arrow.
  bool get hasPosition => x != null && y != null;
}

/// One end: a fixed number of arrows shot from the same spot.
class ShootingEnd {
  const ShootingEnd({
    required this.index,
    required this.arrows,
    this.isNewFace = false,
  });

  /// Zero-based position within the session.
  final int index;
  final List<ScoredArrow> arrows;

  /// The physical face was mounted fresh before this end (paper
  /// changed). Hole tracking (see `knownHoles`) resets here. The first
  /// end of a session implicitly starts on a fresh face.
  final bool isNewFace;

  int get total => arrows.fold(0, (sum, arrow) => sum + arrow.value);

  /// Number of inner tens. Xs also count as 10s in [countValue].
  int get xCount => arrows.where((arrow) => arrow.isX).length;

  /// Number of arrows scoring exactly [value] (an X counts as a 10).
  int countValue(int value) =>
      arrows.where((arrow) => arrow.value == value).length;

  bool get isComplete => arrows.isNotEmpty;
}

/// Aggregate statistics over a session's ends.
class SessionStats {
  const SessionStats(this.ends);

  final List<ShootingEnd> ends;

  int get endCount => ends.length;

  int get arrowCount => ends.fold(0, (sum, end) => sum + end.arrows.length);

  int get total => ends.fold(0, (sum, end) => sum + end.total);

  int get xCount => ends.fold(0, (sum, end) => sum + end.xCount);

  /// Points per arrow, 0 when nothing has been scored yet.
  double get average => arrowCount == 0 ? 0 : total / arrowCount;

  /// Number of arrows scoring exactly [value] (an X counts as a 10).
  int countValue(int value) =>
      ends.fold(0, (sum, end) => sum + end.countValue(value));

  /// Arrow value counts, value → number of arrows (an X counts as a
  /// 10). Useful for "where am I losing points" distributions.
  Map<int, int> get distribution => {
    for (var value = 0; value <= 10; value++)
      if (countValue(value) > 0) value: countValue(value),
  };
}
