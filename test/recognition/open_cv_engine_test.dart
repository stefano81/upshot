import 'package:archery_scorer/recognition/open_cv_engine.dart';

import 'hole_detector_scenarios.dart';

void main() {
  // The scenarios skip (rather than fail) where the opencv_dart
  // native library cannot load — the pure-Dart engine is the
  // dependency-free fallback there.
  final unavailable = OpenCvEngine.isAvailable
      ? false
      : 'opencv_dart native library unavailable';

  runHoleDetectorScenarios(const OpenCvEngine(), skip: unavailable);
}
