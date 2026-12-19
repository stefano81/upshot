/// Homography estimation: the perspective correction behind photo
/// scoring (docs/DESIGN.md, "tap-to-score on the photo").
///
/// A target photo taken off-axis shows the face's concentric rings as
/// ellipses; a projective transform maps points in the photo back to
/// the face plane. Four point correspondences (user-tapped photo
/// positions ↔ known face positions, e.g. the outer ring's top,
/// right, bottom and left extremes) determine the transform — the
/// same eight degrees of freedom an automatic detector will solve in
/// Phase 2, so this is also its correction UI.
library;

/// One calibration correspondence: a position in the photo (in
/// whatever widget-space the taps arrive in) and the matching
/// face-normalized position.
class HomographyPointPair {
  const HomographyPointPair({
    required this.photoX,
    required this.photoY,
    required this.faceX,
    required this.faceY,
  });

  final double photoX;
  final double photoY;
  final double faceX;
  final double faceY;
}

/// A 3×3 projective transform, photo space → face space.
class Homography {
  Homography._(this._m);

  /// Row-major [h11, h12, h13, h21, h22, h23, h31, h32, h33].
  final List<double> _m;

  /// Estimates the transform from exactly four point pairs (direct
  /// linear transform with h33 fixed to 1). Throws [ArgumentError]
  /// for degenerate configurations (any three near-collinear points).
  factory Homography.fromPointPairs(List<HomographyPointPair> pairs) {
    if (pairs.length != 4) {
      throw ArgumentError('exactly four point pairs are required');
    }
    final a = <List<double>>[];
    final b = <double>[];
    for (final pair in pairs) {
      final x = pair.photoX;
      final y = pair.photoY;
      final u = pair.faceX;
      final v = pair.faceY;
      a.add([x, y, 1, 0, 0, 0, -u * x, -u * y]);
      b.add(u);
      a.add([0, 0, 0, x, y, 1, -v * x, -v * y]);
      b.add(v);
    }
    final h = solveLinearSystem(a, b);
    return Homography._([...h, 1]);
  }

  /// Estimates the transform from four OR MORE point pairs — the
  /// same direct linear transform with h33 fixed to 1, accumulated
  /// into the 8×8 normal equations so extra pairs average instead
  /// of being ignored. The sheet-level calibration (#24) merges
  /// rim evidence this way. Throws [ArgumentError] for degenerate
  /// configurations, exactly like the four-point factory.
  factory Homography.fromPointPairsLeastSquares(
    List<HomographyPointPair> pairs,
  ) {
    if (pairs.length < 4) {
      throw ArgumentError('at least four point pairs are required');
    }
    final a = <List<double>>[];
    final b = <double>[];
    for (final pair in pairs) {
      final x = pair.photoX;
      final y = pair.photoY;
      final u = pair.faceX;
      final v = pair.faceY;
      a.add([x, y, 1, 0, 0, 0, -u * x, -u * y]);
      b.add(u);
      a.add([0, 0, 0, x, y, 1, -v * x, -v * y]);
      b.add(v);
    }
    // Normal equations (AᵀA) h = Aᵀ b — same shape the four-point
    // factory solves directly.
    final ata = List.generate(8, (_) => List.filled(8, 0.0));
    final atb = List.filled(8, 0.0);
    for (var row = 0; row < a.length; row++) {
      for (var i = 0; i < 8; i++) {
        atb[i] += a[row][i] * b[row];
        for (var j = 0; j < 8; j++) {
          ata[i][j] += a[row][i] * a[row][j];
        }
      }
    }
    final h = solveLinearSystem(ata, atb);
    return Homography._([...h, 1]);
  }

  /// The identity transform.
  Homography.identity() : this._([1, 0, 0, 0, 1, 0, 0, 0, 1]);

  /// The matrix as row-major [h11, h12, h13, h21, …, h33] — the run
  /// record's serialization form.
  List<double> get matrix => List<double>.of(_m);

  /// Rebuilds a transform from the row-major matrix [matrix] emits —
  /// the run record's parse form.
  factory Homography.fromMatrix(List<double> matrix) {
    if (matrix.length != 9) {
      throw ArgumentError('a homography matrix has 9 entries');
    }
    return Homography._(List<double>.of(matrix));
  }

  /// Maps a photo-space point to face space.
  (double, double) apply(double x, double y) {
    final w = _m[6] * x + _m[7] * y + _m[8];
    if (w == 0) {
      throw ArgumentError('point maps to infinity');
    }
    return (
      (_m[0] * x + _m[1] * y + _m[2]) / w,
      (_m[3] * x + _m[4] * y + _m[5]) / w,
    );
  }

  /// The reverse transform (face space → photo space), for drawing
  /// the known face geometry over the photo.
  Homography get inverse {
    final (m0, m1, m2, m3, m4, m5, m6, m7, m8) = (
      _m[0],
      _m[1],
      _m[2],
      _m[3],
      _m[4],
      _m[5],
      _m[6],
      _m[7],
      _m[8],
    );
    final det =
        m0 * (m4 * m8 - m5 * m7) -
        m1 * (m3 * m8 - m5 * m6) +
        m2 * (m3 * m7 - m4 * m6);
    if (det.abs() < 1e-12) {
      throw ArgumentError('transform is not invertible');
    }
    return Homography._([
      (m4 * m8 - m5 * m7) / det,
      (m2 * m7 - m1 * m8) / det,
      (m1 * m5 - m2 * m4) / det,
      (m5 * m6 - m3 * m8) / det,
      (m0 * m8 - m2 * m6) / det,
      (m2 * m3 - m0 * m5) / det,
      (m3 * m7 - m4 * m6) / det,
      (m1 * m6 - m0 * m7) / det,
      (m0 * m4 - m1 * m3) / det,
    ]);
  }

  /// This transform applied after [other] — `compose(other)` maps a
  /// point through `other` first, then through this. Chaining the
  /// sheet template's spot transforms with a photo calibration
  /// (#24) builds per-spot homographies this way.
  Homography compose(Homography other) {
    final product = List.filled(9, 0.0);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        var sum = 0.0;
        for (var k = 0; k < 3; k++) {
          sum += _m[i * 3 + k] * other._m[k * 3 + j];
        }
        product[i * 3 + j] = sum;
      }
    }
    final w = product[8];
    if (w.abs() < 1e-12) {
      throw ArgumentError('composition is not invertible');
    }
    return Homography._([for (final value in product) value / w]);
  }

  /// Gaussian elimination with partial pivoting. Public because the
  /// recognition estimators solve their own small least-squares
  /// systems (e.g. the gradient-voting rim fit's conic normal
  /// equations) with the same routine.
  static List<double> solveLinearSystem(List<List<double>> a, List<double> b) {
    final n = b.length;
    for (var col = 0; col < n; col++) {
      var pivot = col;
      for (var row = col + 1; row < n; row++) {
        if (a[row][col].abs() > a[pivot][col].abs()) pivot = row;
      }
      if (a[pivot][col].abs() < 1e-10) {
        throw ArgumentError('degenerate calibration points');
      }
      if (pivot != col) {
        final tempRow = a[pivot];
        a[pivot] = a[col];
        a[col] = tempRow;
        final tempB = b[pivot];
        b[pivot] = b[col];
        b[col] = tempB;
      }
      for (var row = col + 1; row < n; row++) {
        final factor = a[row][col] / a[col][col];
        for (var k = col; k < n; k++) {
          a[row][k] -= factor * a[col][k];
        }
        b[row] -= factor * b[col];
      }
    }
    final x = List<double>.filled(n, 0);
    for (var row = n - 1; row >= 0; row--) {
      var sum = b[row];
      for (var k = row + 1; k < n; k++) {
        sum -= a[row][k] * x[k];
      }
      x[row] = sum / a[row][row];
    }
    return x;
  }
}
