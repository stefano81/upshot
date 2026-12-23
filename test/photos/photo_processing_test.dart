import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart';

import 'package:upshot/photos/photo_processing.dart';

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

/// Patches a real JPEG's SOF dimensions — the honest bomb shape
/// (#71's tests): valid file structure, lying header. The probe
/// reads the SOF marker, never the pixels, so the rejection
/// happens before the full decode would allocate.
Uint8List _declaring(Uint8List jpeg, int width, int height) {
  final bytes = Uint8List.fromList(jpeg);
  var offset = 2; // past SOI
  while (offset + 4 <= bytes.length) {
    if (bytes[offset] != 0xFF) break;
    final marker = bytes[offset + 1];
    if (marker == 0xD9 ||
        marker == 0x01 ||
        (marker >= 0xD0 && marker <= 0xD7)) {
      break; // EOI / standalone markers carry no length.
    }
    final length = (bytes[offset + 2] << 8) | bytes[offset + 3];
    final isSof =
        marker >= 0xC0 &&
        marker <= 0xCF &&
        marker != 0xC4 &&
        marker != 0xC8 &&
        marker != 0xCC;
    if (isSof) {
      // precision(1) height(2) width(2) follow the segment length.
      bytes[offset + 5] = (height >> 8) & 0xFF;
      bytes[offset + 6] = height & 0xFF;
      bytes[offset + 7] = (width >> 8) & 0xFF;
      bytes[offset + 8] = width & 0xFF;
      return bytes;
    }
    offset += 2 + length;
  }
  throw StateError('no SOF found in the test JPEG');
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

  test('oversized bytes are rejected before any decode (#71)', () {
    expect(
      () => processPhoto(Uint8List(maxPhotoInputBytes + 1)),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('too large'),
        ),
      ),
    );
  });

  test('a bomb’s declared dimensions are rejected before the decode (#71)', () {
    // 50,000 × 50,000 declared in the header of a real tiny JPEG —
    // over the pixel cap while the file itself stays small.
    expect(
      () => processPhoto(_declaring(_jpegOf(64, 48), 50000, 50000)),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('too large'),
        ),
      ),
    );
  });

  test('the same patch with honest dimensions changes nothing (#71)', () {
    // The patcher is inert when it writes the truth: the control
    // proves the bomb case trips the dimension probe, not the
    // patching.
    final processed = processPhoto(_declaring(_jpegOf(64, 48), 64, 48));
    final decoded = decodeJpg(processed)!;
    expect(decoded.width, 64);
    expect(decoded.height, 48);
  });

  test('decodeStoredPhoto decodes what processPhoto stored', () {
    final stored = processPhoto(_jpegOf(3000, 2000));
    final decoded = decodeStoredPhoto(stored)!;
    expect(decoded.width, 1600);
    expect(decoded.height, 1067);
  });

  test('decodeStoredPhoto guards the ingestion caps (#71)', () {
    expect(
      () => decodeStoredPhoto(Uint8List.fromList(List.filled(32, 0x7F))),
      throwsArgumentError,
    );
    expect(
      () => decodeStoredPhoto(_declaring(_jpegOf(64, 48), 50000, 50000)),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'message',
          contains('too large'),
        ),
      ),
    );
  });

  test(
    'bakes EXIF orientation — stored bytes stand upright without the tag',
    () {
      // The in-app camera's shape (#117): a landscape photo tagged
      // orientation 6 (rotate 90° to display). Decoders here ignore
      // EXIF and the re-encode drops it, so the bake is what keeps the
      // stored photo upright — the platform picker bakes rotation into
      // its scaled output, the camera hands back the tag instead.
      final image = Image(width: 200, height: 100);
      image.exif.imageIfd.orientation = 6;
      final tagged = encodeJpg(image, quality: 90);

      final stored = processPhoto(tagged);
      final decoded = decodeJpg(stored)!;
      expect(decoded.width, 100);
      expect(decoded.height, 200);
    },
  );

  test('JPEG decoding keeps the pre-4.14 chroma upsampling', () {
    // image 4.14 flipped JpegDecoder to smooth (libjpeg-style)
    // chroma upsampling, which shifts the decoded pixels of every
    // stored photo. Recognition was tuned on the old blocky output,
    // so the app decoder must stay on it until re-baselined.
    final image = Image(width: 64, height: 64);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        image.setPixelRgb(
          x,
          y,
          (x ~/ 8).isEven ? 255 : 0,
          (y ~/ 8).isEven ? 255 : 0,
          ((x + y) ~/ 8).isEven ? 255 : 0,
        );
      }
    }
    final jpg = Uint8List.fromList(
      encodeJpg(image, quality: 90, chroma: JpegChroma.yuv420),
    );

    final pinned = decodePhotoBytes(jpg)!;
    final oldDecoder = JpegDecoder(fancyUpsampling: false).decode(jpg)!;
    final newDefault = JpegDecoder().decode(jpg)!;

    expect(pinned.getBytes(), oldDecoder.getBytes());
    // The test image must actually distinguish the two paths,
    // otherwise the pin proves nothing.
    expect(newDefault.getBytes(), isNot(equals(oldDecoder.getBytes())));
  });
}
