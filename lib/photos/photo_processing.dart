/// Camera-photo preparation for storage (docs/DESIGN.md, "Photo
/// pipeline"): re-encode as JPEG and downscale.
library;

import 'dart:typed_data';

import 'package:image/image.dart';

/// The ingestion boundary (#71): nothing decodes before its bytes
/// and declared dimensions pass these caps. The byte cap is
/// checked before any parsing; the dimension probe reads the
/// header only (`startDecode` parses SOF/IHDR, never the pixels),
/// so a compressed bomb is rejected before the full decode
/// allocates. The picker already bounds what it hands over (2048
/// px, session controller) — these caps are the enforcement point
/// for everything else that can reach a decode: hand-placed
/// files, a tampered store, future callers.
///
/// 32 MiB sits above every camera's full-resolution JPEG; ~67 MP
/// (64 << 20 pixels) above every real sensor — both far below
/// bomb territory, with the image package's own 2^28-pixel
/// decoder backstop beyond them.
const int maxPhotoInputBytes = 32 << 20;
const int maxPhotoInputPixels = 64 << 20;

/// Validates [bytes] against the ingestion caps and returns its
/// decoder — the one place every decode path enters.
Decoder _guardedDecoder(Uint8List bytes) {
  if (bytes.length > maxPhotoInputBytes) {
    throw ArgumentError('image too large: ${bytes.length} bytes');
  }
  final decoder = findDecoderForData(bytes);
  if (decoder == null) {
    throw ArgumentError('unsupported image format');
  }
  DecodeInfo? info;
  try {
    info = decoder.startDecode(bytes);
  } on Exception {
    // A signature match with a corrupt header — same contract as
    // an undecodable image, not a crash through the caller.
    throw ArgumentError('undecodable image');
  }
  if (info == null) {
    throw ArgumentError('undecodable image');
  }
  if (info.width * info.height > maxPhotoInputPixels) {
    throw ArgumentError('image too large: ${info.width}x${info.height}');
  }
  return decoder;
}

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
  final decoder = _guardedDecoder(bytes);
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
  final decoder = _guardedDecoder(bytes);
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
