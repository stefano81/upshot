/// Rectification: photo pixels → face space (docs/DESIGN.md,
/// "Input strategy").
///
/// Recognition engines work on the *perspective-corrected* face, so
/// the recognition flow warps the end photo through the calibrated
/// homography before handing it to an engine. The output is a square
/// image in face-normalized coordinates: `(u, v) = (-1, -1)` is the
/// top-left of the calibrated spot's bounding square and `(1, 1)` the
/// bottom-right, mapping to output pixels as
/// `x_px = (u + 1) / 2 * (width - 1)` (y likewise, downwards — face
/// space and image space share the screen-down convention).
///
/// Regions of the face square that fall outside the photo — a tight
/// crop, or a wayward calibration — come out fully transparent, so
/// detectors can tell "no data" apart from "paper".
library;

import 'package:image/image.dart' as img;

import 'homography.dart';

/// Warps [photo] into face space through [homography] (photo-pixel →
/// face, as estimated by the calibration or, later, a ring detector).
///
/// [resolution] is the output square's side in pixels; the caller
/// picks it so an arrow hole stays comfortably detectable (see
/// `RecognitionImage.holeDiameterPx`).
img.Image rectifyToFace(
  img.Image photo,
  Homography homography, {
  int resolution = 1024,
}) {
  assert(resolution >= 2, 'resolution below 2 has no interior');
  final rectified = img.Image(width: resolution, height: resolution,
      numChannels: 4);
  final toPhoto = homography.inverse;
  final transparent = img.ColorRgba8(0, 0, 0, 0);
  for (var y = 0; y < resolution; y++) {
    final v = 2 * y / (resolution - 1) - 1;
    for (var x = 0; x < resolution; x++) {
      final u = 2 * x / (resolution - 1) - 1;
      final (px, py) = toPhoto.apply(u, v);
      if (px < 0 || py < 0 || px > photo.width - 1 || py > photo.height - 1) {
        rectified.setPixel(x, y, transparent);
      } else {
        rectified.setPixel(x, y, photo.getPixelInterpolate(px, py));
      }
    }
  }
  return rectified;
}
