/// The impact-density field of one spot's arrows (#78): a Gaussian
/// kernel density estimate over the spot's face-normalized square
/// [-1, 1]², sampled on a fixed grid and normalized to its own hot
/// point. Pure math, no rendering — the view turns the field into
/// pixels, the tests turn it into numbers.
///
/// The bandwidth is a *cluster* scale, not the arrow's physical
/// width: one tight group reads as a single hot spot, two groups a
/// rim apart stay resolved. Density answers "where do my arrows
/// land", which is magnitude — the view renders it as one
/// single-hue sequential ramp, never a rainbow.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'session.dart';

/// The kernel's sigma, in face-normalized units (1.0 = the rim):
/// roughly a tenth of the spot's radius — a shaft-diameter-scale
/// cluster reads as one hot spot, groups ~0.4 apart stay two.
const double densityBandwidth = 0.12;

/// The minimum positioned arrows before a kernel estimate reads as
/// anything but noise wearing a chart costume. Below it the density
/// view falls back to plain points — the honest form for small n.
const int minDensityArrows = 6;

/// The normalization percentile: the field saturates at the 98th
/// percentile of its occupied cells, not at the absolute peak, so a
/// single tight cluster does not erase every lighter region.
const double _clipPercentile = 0.98;

/// A normalized density field over [-1, 1]²: [resolution]² samples,
/// row-major, y growing downward (the tap convention). Values are
/// 0..1, clipped at the normalization point.
class DensityField {
  const DensityField({required this.values, required this.resolution});

  final Float32List values;
  final int resolution;

  /// The sample at grid cell ([x], [y]), 0-based from the top-left.
  double valueAt(int x, int y) => values[y * resolution + x];

  /// The continuous field at a face-normalized position — bilinear
  /// between samples; the domain tests' reading point.
  double at(double x, double y) {
    final gx = (x + 1) / 2 * (resolution - 1);
    final gy = (y + 1) / 2 * (resolution - 1);
    final x0 = gx.floor().clamp(0, resolution - 1);
    final y0 = gy.floor().clamp(0, resolution - 1);
    final x1 = math.min(x0 + 1, resolution - 1);
    final y1 = math.min(y0 + 1, resolution - 1);
    final fx = gx - x0;
    final fy = gy - y0;
    return valueAt(x0, y0) * (1 - fx) * (1 - fy) +
        valueAt(x1, y0) * fx * (1 - fy) +
        valueAt(x0, y1) * (1 - fx) * fy +
        valueAt(x1, y1) * fx * fy;
  }
}

/// The density field of one spot's positioned arrows, or null when
/// the spot has fewer than [minDensityArrows] of them (the view
/// falls back to points). [arrows] are the spot's own — spot-local
/// coordinates, callers already filtered by spot.
DensityField? spotDensity(
  List<ScoredArrow> arrows, {
  int resolution = 96,
  double bandwidth = densityBandwidth,
}) {
  final positioned = [
    for (final arrow in arrows)
      if (arrow.hasPosition) arrow,
  ];
  if (positioned.length < minDensityArrows) return null;

  final values = Float32List(resolution * resolution);
  final step = 2.0 / (resolution - 1);
  final sigma2 = 2 * bandwidth * bandwidth;
  // Beyond 3 sigma a kernel contributes under 1% — cut the write
  // range there.
  final cutoff = 3 * bandwidth;
  for (final arrow in positioned) {
    final cx = (arrow.x! + 1) / step;
    final cy = (arrow.y! + 1) / step;
    final xStart = ((cx - cutoff / step).ceil().clamp(0, resolution - 1));
    final xEnd = ((cx + cutoff / step).floor().clamp(0, resolution - 1));
    final yStart = ((cy - cutoff / step).ceil().clamp(0, resolution - 1));
    final yEnd = ((cy + cutoff / step).floor().clamp(0, resolution - 1));
    for (var gy = yStart; gy <= yEnd; gy++) {
      final dy = gy * step - arrow.y! - 1;
      for (var gx = xStart; gx <= xEnd; gx++) {
        final dx = gx * step - arrow.x! - 1;
        values[gy * resolution + gx] += math.exp(-(dx * dx + dy * dy) / sigma2);
      }
    }
  }

  // Normalize at the clip percentile of the occupied cells.
  final occupied = [
    for (final value in values)
      if (value > 0) value,
  ]..sort();
  final clip =
      occupied[(occupied.length * _clipPercentile).floor().clamp(
        0,
        occupied.length - 1,
      )];
  if (clip <= 0) return null;
  for (var i = 0; i < values.length; i++) {
    values[i] = math.min(1, values[i] / clip);
  }
  return DensityField(values: values, resolution: resolution);
}
