import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

import 'package:archery_scorer/photos/photo_processing.dart';

Uint8List _jpegOf(int width, int height) {
  // Content is irrelevant to these tests; a default-filled image
  // encodes fine.
  final image = Image(width: width, height: height);
  return encodeJpg(image, quality: 90);
}

/// Injects a fake APP1 Exif segment right after the JPEG SOI marker,
/// mimicking a camera photo carrying metadata.
Uint8List _withExifSegment(Uint8List jpeg) {
  const payload = [
    0x45,
    0x78,
    0x69,
    0x66,
    0x00,
    0x00,
    0xFF,
    0x00,
  ]; // 'Exif\0\0' + fill
  final segmentLength = payload.length + 2;
  final segment = <int>[
    0xFF,
    0xE1,
    (segmentLength >> 8) & 0xFF,
    segmentLength & 0xFF,
    ...payload,
  ];
  return Uint8List.fromList([
    ...jpeg.sublist(0, 2),
    ...segment,
    ...jpeg.sublist(2),
  ]);
}

bool _containsExifMarker(Uint8List bytes) {
  final pattern = 'Exif'.codeUnits;
  outer:
  for (var i = 0; i + pattern.length <= bytes.length; i++) {
    for (var j = 0; j < pattern.length; j++) {
      if (bytes[i + j] != pattern[j]) continue outer;
    }
    return true;
  }
  return false;
}

void main() {
  test('downscales so the longest side fits the cap', () {
    final processed = processPhoto(_jpegOf(3000, 2000));
    final decoded = decodeJpg(processed)!;
    expect(decoded.width, 1600);
    // 2000 × 1600 / 3000, rounded.
    expect(decoded.height, 1067);
  });

  test('images within the cap keep their dimensions', () {
    final processed = processPhoto(_jpegOf(800, 600));
    final decoded = decodeJpg(processed)!;
    expect(decoded.width, 800);
    expect(decoded.height, 600);
  });

  test('re-encoding strips the Exif segment', () {
    final withExif = _withExifSegment(_jpegOf(640, 480));
    expect(_containsExifMarker(withExif), isTrue);

    final processed = processPhoto(withExif);
    expect(_containsExifMarker(processed), isFalse);
    // Still a valid, correctly sized image.
    final decoded = decodeJpg(processed)!;
    expect(decoded.width, 640);
    expect(decoded.height, 480);
  });

  test('undecodable bytes fail loudly at processing time', () {
    expect(
      () => processPhoto(Uint8List.fromList(List.filled(32, 0x7F))),
      throwsArgumentError,
    );
  });
}
