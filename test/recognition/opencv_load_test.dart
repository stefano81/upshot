import 'package:flutter_test/flutter_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

/// Smoke test: proves the OpenCV native library (bundled by
/// opencv_dart's native-assets build) links and answers on the host.
///
/// If this fails on a machine, every `OpenCvEngine` test that needs
/// the library must be treated as skipped there, not broken — the
/// pure-Dart engine is the dependency-free fallback.
void main() {
  test('the OpenCV native library loads on the host', () {
    expect(cv.openCvVersion(), startsWith('4.'));
  });

  test('core and imgproc answer', () {
    final mat = cv.Mat.fromList(2, 2, cv.MatType.CV_8UC1, [10, 20, 30, 40]);
    expect(mat.rows, 2);
    final blurred = cv.gaussianBlur(mat, (3, 3), 0);
    expect(blurred.rows, 2);
    blurred.dispose();
    mat.dispose();
  });
}
