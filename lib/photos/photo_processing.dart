/// Camera-photo preparation for storage (docs/DESIGN.md, "Photo
/// pipeline"): re-encode as JPEG and downscale.
library;

import 'dart:typed_data';

import 'package:image/image.dart';

/// Prepares a camera photo for storage.
///
/// Re-encoding as JPEG drops EXIF and any other metadata by
/// construction (location data in particular must not reach storage),
/// and the longest side is capped at [maxDimension] pixels — enough
/// resolution for ring detection later (a 122 cm face filling the
/// frame still gets ~130 px per scoring zone), small enough to keep
/// sessions light.
///
/// Throws [ArgumentError] for bytes that are not a decodable image —
/// capture time is the moment to fail loudly.
Uint8List processPhoto(Uint8List bytes, {int maxDimension = 1600}) {
  final decoder = findDecoderForData(bytes);
  if (decoder == null) {
    throw ArgumentError('unsupported image format');
  }
  final decoded = decoder.decode(bytes);
  if (decoded == null) {
    throw ArgumentError('undecodable image');
  }

  var result = decoded;
  final longestSide = decoded.width > decoded.height
      ? decoded.width
      : decoded.height;
  if (longestSide > maxDimension) {
    final scale = maxDimension / longestSide;
    result = copyResize(
      decoded,
      width: (decoded.width * scale).round(),
      height: (decoded.height * scale).round(),
    );
  }
  return encodeJpg(result, quality: 85);
}

/// The upload artifact (#44): the same re-encode pipeline at the
/// artifact's smaller cap, returning the dimensions alongside the
/// bytes — the run record's `photo.artifact*` fields must describe
/// exactly what the image PUT sends.
///
/// Deterministic: the same stored photo re-encodes to the same
/// bytes, so retried uploads stay verbatim and idempotent.
({Uint8List bytes, int width, int height}) processArtifact(
  Uint8List bytes, {
  int maxDimension = 1024,
}) {
  final decoder = findDecoderForData(bytes);
  if (decoder == null) {
    throw ArgumentError('unsupported image format');
  }
  final decoded = decoder.decode(bytes);
  if (decoded == null) {
    throw ArgumentError('undecodable image');
  }

  var result = decoded;
  final longestSide = decoded.width > decoded.height
      ? decoded.width
      : decoded.height;
  if (longestSide > maxDimension) {
    final scale = maxDimension / longestSide;
    result = copyResize(
      decoded,
      width: (decoded.width * scale).round(),
      height: (decoded.height * scale).round(),
    );
  }
  return (
    bytes: encodeJpg(result, quality: 85),
    width: result.width,
    height: result.height,
  );
}
