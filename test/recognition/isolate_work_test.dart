import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/photos/homography.dart';
import 'package:upshot/recognition/auto_calibration.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/isolate_work.dart';
import 'package:upshot/recognition/layout_check.dart';
import 'package:upshot/recognition/sheet_calibration.dart';

/// An engine that finds nothing, successfully — plain data, so the
/// isolate send accepts it the way the real engines (const configs)
/// are accepted.
class _NoopEngine implements ArrowRecognitionEngine {
  const _NoopEngine();

  @override
  RecognitionEngineId get id => RecognitionEngineId.dartCv;

  @override
  Future<List<ArrowCandidate>> detectArrows(RecognitionImage image) async =>
      const [];
}

/// A calibration mapping the photo square onto itself.
Homography _identityHomography() => Homography.fromPointPairs([
  for (final (x, y) in [(0.0, 0.0), (100.0, 0.0), (100.0, 100.0), (0.0, 100.0)])
    HomographyPointPair(photoX: x, photoY: y, faceX: x, faceY: y),
]);

void main() {
  // The send is the test. The app's default runner pushes these
  // closures through Isolate.run; a closure built in a scope whose
  // sibling closures capture `this` (any State method with a
  // setState callback) makes that send throw "object is
  // unsendable" before a line of work runs. Plain test()s, not
  // testWidgets, because fake-async cannot host real isolates.
  final bytes = Uint8List.fromList(
    img.encodeJpg(img.Image(width: 40, height: 40)),
  );

  test('calibration work survives the isolate send', () async {
    final sheet = await Isolate.run(sheetCalibrationWork(bytes, face40Triple));
    final spot = await Isolate.run(faceCalibrationWork(bytes, metricFace122));
    // However a blank photo is judged — rejected, most likely — the
    // closures must come back with a verdict, not die at the send.
    expect(sheet, isA<SheetEstimateResult>());
    expect(spot, isA<AutoCalibrationResult>());
  });

  test('recognition work survives the isolate send', () async {
    // A field-style face (6 zones, maxValue 6) sits outside the
    // metric color family the #62 layout check verifies, so the
    // check steps aside (cantVerify — proceed by design) whatever
    // the pixels: this test is about the send, and must not lean on
    // the check's tuning.
    final found = await Isolate.run(
      recognitionWork(
        bytes: bytes,
        face: metricFace60.copyWith(maxValue: 6, zoneCount: 6),
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
      ),
    );
    expect(found, isEmpty);
  });

  group('the derived-spot gate (#62)', () {
    // A featureless mid-gray photo rectifies to nothing
    // classifiable: the check's can't-verify case.
    final grayBytes = () {
      final photo = img.Image(width: 400, height: 400, numChannels: 3);
      img.fillRect(
        photo,
        x1: 0,
        y1: 0,
        x2: 399,
        y2: 399,
        color: img.ColorRgb8(128, 128, 128),
      );
      return Uint8List.fromList(img.encodeJpg(photo));
    }();

    test(
      'an unconfirmed spot must earn a pass; can\'t-verify fails it',
      () async {
        await expectLater(
          recognitionWork(
            bytes: grayBytes,
            face: metricFace122,
            engine: const _NoopEngine(),
            spotHomographies: [_identityHomography()],
            requireLayoutPass: [true],
          )(),
          throwsA(
            isA<LayoutMismatchException>().having(
              (e) => e.toString(),
              'toString',
              contains('derived calibration unverifiable'),
            ),
          ),
        );
      },
    );

    test('a measured spot tolerates can\'t-verify, as before', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
        requireLayoutPass: [false],
      )();
      expect(found, isEmpty);
    });

    test('the default flags no spot — existing callers unchanged', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
      )();
      expect(found, isEmpty);
    });

    test('a flag past the list\'s end reads as false', () async {
      final found = await recognitionWork(
        bytes: grayBytes,
        face: metricFace122,
        engine: const _NoopEngine(),
        spotHomographies: [_identityHomography()],
        requireLayoutPass: [],
      )();
      expect(found, isEmpty);
    });
  });
}
