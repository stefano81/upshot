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

/// The decoder every app decode path uses.
///
/// image 4.14 turned on smooth (libjpeg-style) chroma upsampling
/// for JPEGs by default, which changes the decoded pixels of every
/// stored photo. Recognition and calibration were tuned against
/// the previous blocky upsampling, so the old behavior is pinned
/// here until the pipeline is re-baselined deliberately; every
/// other format keeps the package default.
Decoder? appDecoderFor(Uint8List bytes) {
  final jpeg = JpegDecoder(fancyUpsampling: false);
  if (jpeg.isValidFile(bytes)) return jpeg;
  return findDecoderForData(bytes);
}

/// Decodes [bytes] with [appDecoderFor] — for the recognition
/// paths that do not pass through the ingestion caps.
Image? decodePhotoBytes(Uint8List bytes) => appDecoderFor(bytes)?.decode(bytes);

/// Validates [bytes] against the ingestion caps and returns its
/// decoder — the one place every decode path enters.
Decoder _guardedDecoder(Uint8List bytes) {
  if (bytes.length > maxPhotoInputBytes) {
    throw ArgumentError('image too large: ${bytes.length} bytes');
  }
  final decoder = appDecoderFor(bytes);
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
/// Orientation is baked here: the decoders ignore EXIF, and the
/// stored bytes must be upright without the tag — the platform
/// picker bakes rotation into its scaled output, but the in-app
/// camera (#117) hands back orientation-tagged JPEGs, and the
/// re-encode below drops the tag either way.
///
/// Throws [ArgumentError] for bytes that are not a decodable image —
/// capture time is the moment to fail loudly.
Uint8List processPhoto(Uint8List bytes, {int maxDimension = 1600}) {
  final decoder = _guardedDecoder(bytes);
  final decoded = decoder.decode(bytes);
  if (decoded == null) {
    throw ArgumentError('undecodable image');
  }
  final oriented = bakeOrientation(decoded);

  var result = oriented;
  final longestSide = oriented.width > oriented.height
      ? oriented.width
      : oriented.height;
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

/// Decodes already-stored photo bytes under the same ingestion
/// caps as [processPhoto].
///
/// #71's rule is that every decode path enters the guard: stored
/// bytes reach decodes outside capture too (the label gate
/// re-decoding an exported photo), and a crafted export is exactly
/// the hand-placed-file case. Throws [ArgumentError] for bytes the
/// caps or format check reject; returns null only for a
/// signature-matching but corrupt payload — the same contract as
/// [processPhoto]'s decode step.
Image? decodeStoredPhoto(Uint8List bytes) {
  final decoder = _guardedDecoder(bytes);
  return decoder.decode(bytes);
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
