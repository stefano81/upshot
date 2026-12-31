/// The flutter_litert adapter behind [ArrowNetInference] — task A
/// (docs/TRAINING.md, "Architecture decision"): the `taska-zoom-*`
/// artifacts run on-device through LiteRT.
///
/// The artifact contract (assets/models/taska-zoom-*.json — the
/// sidecar is authoritative): NHWC float32 `[1, S, S, 3]` in
/// (S = 1024 for full-size faces, 512 for 20 cm spots),
/// RGB bytes / 255 from row-major HWC bytes; heatmap
/// `[1, 1, S/2, S/2]` (sigmoid) and offset `[1, 2, S/2, S/2]` out,
/// both NCHW-flattened — the offset plane-major, the x plane
/// first. The adapter validates the compiled model's I/O byte
/// sizes against exactly that contract before every run: a layout
/// mismatch must fail here, with the contract named, not
/// downstream as an opaque "XNNPack delegate failed to reshape"
/// (the failure mode an NCHW input behind an NHWC feed produces).
///
/// Where the pieces run (the recognition pipeline's isolate
/// topology, `photo_scoring_view.dart`): every photo's detection
/// runs in a fresh background isolate. The adapter is sent to it
/// before any call — holding only bytes and a compiler, both
/// sendable — and compiles the model on the first inference, then
/// reuses it for the rest of the run (every rotation of a rotated
/// engine, every spot of a photo). The run releases it through
/// [LearnedInference.close] when it ends, on every path:
/// flutter_litert's `CompiledModel` carries no finalizer, so a
/// session left to the isolate's death would leak native memory, and
/// a compiled one could not cross the isolate port at all (FFI
/// pointers are unsendable).
///
/// The asset cannot be read from the recognition isolate
/// (`rootBundle` is a platform channel; background isolates have
/// no messenger), so [loadLearnedModelAsset] runs on the main
/// isolate and the loaded bytes travel with the engine across the
/// port. The compile itself is FFI and works in any isolate.
library;

import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_litert/flutter_litert.dart' as litert;

import 'learned_engine.dart';

/// The bundled full-size-face artifact: the real-photo, zoom-augmented
/// student (provenance and sha256 in assets/models/README.md), exported
/// for a [learnedModelInputSize]-px input. The 353 MB AnyUp teacher is
/// deliberately not bundled — only this 1.6 MB student runs on-device.
const String learnedModelAsset = 'assets/models/taska-zoom-1024.litert';

/// The input side of [learnedModelAsset].
const int learnedModelInputSize = 1024;

/// The same weights exported for 20 cm five-ring spots, whose holes are
/// already large at 512 px and lose accuracy when upscaled.
const String learnedSpotModelAsset = 'assets/models/taska-zoom-512.litert';

/// The input side of [learnedSpotModelAsset].
const int learnedSpotModelInputSize = 512;

/// Loads [learnedModelAsset] from the asset bundle — main isolate
/// only: recognition's background isolates cannot read assets, so
/// the bytes are loaded here and handed to [learnedInference]
/// before any recognition run crosses the isolate boundary.
Future<Uint8List> loadLearnedModelAsset() => _loadAsset(learnedModelAsset);

/// Loads [learnedSpotModelAsset]; main isolate only, like
/// [loadLearnedModelAsset].
Future<Uint8List> loadLearnedSpotModelAsset() =>
    _loadAsset(learnedSpotModelAsset);

Future<Uint8List> _loadAsset(String asset) async {
  final data = await rootBundle.load(asset);
  return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
}

/// The flutter_litert surface the adapter consumes: one compiled
/// model, its I/O byte sizes, one synchronous run, one release.
///
/// flutter_litert ships no test seam of its own, so the adapter
/// takes its [compiler] as a parameter and the unit tests fake
/// this interface instead — the seam composes (the fake sits under
/// [ArrowNetInference], under `LearnedArrowEngine`, whose decode
/// tests already run against fake tensors).
abstract interface class LiteRtSession {
  /// Byte size per input tensor, in input-index order.
  List<int> get inputByteSizes;

  /// Byte size per output tensor, in output-index order.
  List<int> get outputByteSizes;

  /// Runs the model: one [Float32List] per input tensor in, one
  /// per output tensor out (freshly read copies — safe to hold
  /// past [close]).
  List<Float32List> run(List<Float32List> inputs);

  /// Releases the model's native resources.
  void close();
}

/// Compiles model bytes into a runnable [LiteRtSession].
typedef LiteRtCompiler = LiteRtSession Function(Uint8List modelBytes);

/// The production compiler: `CompiledModel.fromBuffer` on CPU fp32
/// — the configuration the export validated its torch-vs-artifact
/// deviations under. GPU fp16 paths carry the pixel-precision loss
/// flutter_litert itself documents; the alpha stays on the
/// validated path.
LiteRtSession compileLiteRt(Uint8List modelBytes) =>
    _CompiledModelSession(litert.CompiledModel.fromBuffer(modelBytes));

/// Whether the LiteRT native library answers on this machine —
/// the availability probe for tests that want to run the real
/// interpreter (and skip with a reason where it cannot load).
bool get liteRtAvailable {
  try {
    return litert.version.isNotEmpty;
  } on Object {
    return false;
  }
}

final class _CompiledModelSession implements LiteRtSession {
  const _CompiledModelSession(this._model);

  final litert.CompiledModel _model;

  @override
  List<int> get inputByteSizes => _model.inputByteSizes;

  @override
  List<int> get outputByteSizes => _model.outputByteSizes;

  @override
  List<Float32List> run(List<Float32List> inputs) => _model.run(inputs);

  @override
  void close() => _model.close();
}

/// The [ArrowNetInference] over [modelBytes]: normalizes the RGB
/// bytes into the /255 float domain, compiles the artifact on first
/// use, validates it against the export contract, runs it, and hands
/// the decode the two flattened output planes (heatmap first,
/// offset second — the artifact's output order).
///
/// The compiled model is kept for later calls until [close] — which
/// the recognition work calls at the end of its isolate run, so the
/// four passes of a rotated engine and every spot of a photo share
/// one compile. A call that fails closes it, so the next call starts
/// clean.
///
/// Declines (throws [StateError]) with a user-readable reason when
/// the model cannot compile or does not match the contract — the
/// failure then surfaces per recognition run in the developer-mode
/// status chip, where every engine's failures report.
LearnedInference learnedInference(
  Uint8List modelBytes, {
  LiteRtCompiler compile = compileLiteRt,
}) => LearnedInference._(modelBytes, compile);

/// The adapter behind [learnedInference]. Hand `call` to the engine
/// as its inference and `close` as its `releaseInference` — passing
/// the object itself would turn it into a plain closure and lose
/// `close`.
///
/// Stateful only while a recognition run is in flight: it is sent to
/// the recognition isolate before any call (nothing compiled yet — an
/// FFI session cannot cross the port) and released there by [close].
final class LearnedInference {
  LearnedInference._(this._modelBytes, this._compile);

  final Uint8List _modelBytes;
  final LiteRtCompiler _compile;
  LiteRtSession? _session;

  Future<(Float32List, Float32List)> call(Uint8List rgb, int size) async {
    if (rgb.length != size * size * 3) {
      throw StateError(
        'the learned engine fed $size×$size pixels but '
        '${rgb.length} bytes arrived (expected ${size * size * 3})',
      );
    }
    // Row-major HWC bytes → the artifact's NHWC [1, size, size, 3]
    // float32 input, values / 255.
    final input = Float32List(size * size * 3);
    for (var i = 0; i < rgb.length; i++) {
      input[i] = rgb[i] / 255;
    }

    final LiteRtSession session;
    try {
      session = _session ??= _compile(_modelBytes);
    } on Object catch (error) {
      throw StateError(
        'the learned engine\'s LiteRT model could not start: $error',
      );
    }
    try {
      _validateContract(session, size: size);
      final outputs = session.run([input]);
      return (outputs[0], outputs[1]);
    } on Object {
      close();
      rethrow;
    }
  }

  /// Releases the compiled model, if any. Safe to call twice.
  void close() {
    _session?.close();
    _session = null;
  }
}

/// An [ArrowNetInference] that declines every call with [reason] —
/// what the app hands the engine while the model asset loads, and
/// when it cannot be loaded, so the failure surfaces per
/// recognition run instead of arrows silently scored by an engine
/// nobody chose.
ArrowNetInference decliningInference(String reason) =>
    (_, _) async => throw StateError('the learned engine declined: $reason');

/// Checks the compiled [session] against the export contract
/// (assets/models/taska-zoom-*.json): one float32 NHWC input of
/// `size`²·3, then two float32 outputs — the heatmap
/// (`(size / 2)²` floats, output 0) and the offset
/// (`2 · (size / 2)²` floats, output 1).
///
/// A model that disagrees — a different export, a swapped output
/// order, an NCHW input behind an NHWC feed — fails here with the
/// contract named, never as an opaque delegate error mid-run.
void _validateContract(LiteRtSession session, {required int size}) {
  const float32Bytes = 4;
  final grid = size ~/ 2;
  final cells = grid * grid;

  Never fail(String expected, List<int> actual) => throw StateError(
    'the learned engine\'s LiteRT model does not match the '
    'artifact contract ($expected; got $actual) — the bundled '
    'model and the adapter are out of sync',
  );

  if (session.inputByteSizes.length != 1 ||
      session.inputByteSizes[0] != size * size * 3 * float32Bytes) {
    fail('one float32 input of $size×$size×3', session.inputByteSizes);
  }
  if (session.outputByteSizes.length != 2 ||
      session.outputByteSizes[0] != cells * float32Bytes ||
      session.outputByteSizes[1] != 2 * cells * float32Bytes) {
    fail(
      'float32 outputs of $cells (heatmap) and ${2 * cells} (offset)',
      session.outputByteSizes,
    );
  }
}
