/// Luminance plane and impulse-noise prefilter for the
/// contrast-detection family: `DartCvEngine` and the debug
/// harness's instrumented copy of its pass. Extracted from the
/// engine (577e188) so the two cannot drift apart again — the
/// harness's KEEP IN SYNC verbatim copies of these two are
/// retired, following the ring_fit.dart / wa_ink.dart precedent.
library;

import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Rec. 601 luminance of [image] as a row-major plane.
Float32List luminancePlane(img.Image image) {
  final values = Float32List(image.width * image.height);
  var i = 0;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      final p = image.getPixel(x, y);
      values[i++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    }
  }
  return values;
}

/// 3×3 median with edge-replicated borders. A pixel survives as an
/// impulse value only when at least 5 of its 9-window are impulses
/// too, so isolated salt-and-pepper specks vanish while step edges
/// (hole rims, zone boundaries) pass through at full contrast.
Float32List medianFilter3(Float32List values, int width, int height) {
  final out = Float32List(values.length);
  final window = List<double>.filled(9, 0);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      var i = 0;
      for (var dy = -1; dy <= 1; dy++) {
        final wy = (y + dy).clamp(0, height - 1);
        for (var dx = -1; dx <= 1; dx++) {
          final wx = (x + dx).clamp(0, width - 1);
          window[i++] = values[wy * width + wx];
        }
      }
      window.sort();
      out[y * width + x] = window[4];
    }
  }
  return out;
}
