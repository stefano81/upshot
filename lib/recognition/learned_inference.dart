/// The flutter_litert adapter behind [ArrowNetInference] — task A
/// (docs/TRAINING.md, "Architecture decision"): the distilled
/// `taska-distilled.litert` artifact run on-device through LiteRT.
///
/// The artifact contract (assets/models/taska-distilled.json — the
/// sidecar is authoritative): NHWC float32 `[1, 512, 512, 3]` in,
/// RGB bytes / 255 from row-major HWC bytes; heatmap
/// `[1, 1, 256, 256]` (sigmoid) and offset `[1, 2, 256, 256]` out,
/// both NCHW-flattened — the offset plane-major, the x plane
/// first. The adapter validates the compiled model's I/O byte
/// sizes against exactly that contract before every run: a layout
/// mismatch must fail here, with the contract named, not
/// downstream as an opaque "XNNPack delegate failed to reshape"
/// (the failure mode an NCHW input behind an NHWC feed produces).
///
/// Where the pieces run (the recognition pipeline's isolate
/// topology, `photo_scoring_view.dart`): every photo's detection
/// runs in a fresh background isolate, so the adapter is stateless
/// — it holds only bytes and a compiler, both sendable — and
/// compiles the model per inference call, releasing it in a
/// `finally`. flutter_litert's `CompiledModel` carries no
/// finalizer: a session cached past its isolate's death would leak
/// native memory, and one cached on the engine could not cross
/// the isolate port at all (FFI pointers are unsendable). The
/// per-spot compile cost is the honest price of that, measured
/// small against the inference itself.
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

/// The bundled artifact: the real-photo fine-tuned student exported by
/// `training/experiments/task_a_final_fit.py` (provenance and sha256
/// in assets/models/README.md). The 353 MB AnyUp teacher is
/// deliberately not bundled — only this 1.6 MB student runs on-device.
const String learnedModelAsset = 'assets/models/taska-distilled.litert';

/// Loads [learnedModelAsset] from the asset bundle — main isolate
/// only: recognition's background isolates cannot read assets, so
/// the bytes are loaded here and handed to [learnedInference]
/// before any recognition run crosses the isolate boundary.
Future<Uint8List> loadLearnedModelAsset() async {
  final data = await rootBundle.load(learnedModelAsset);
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
/// bytes into the /255 float domain, compiles the artifact,
/// validates it against the export contract, runs it, and hands
/// the decode the two flattened output planes (heatmap first,
/// offset second — the artifact's output order).
///
/// Declines (throws [StateError]) with a user-readable reason when
/// the model cannot compile or does not match the contract — the
/// failure then surfaces per recognition run in the developer-mode
/// status chip, where every engine's failures report.
ArrowNetInference learnedInference(
  Uint8List modelBytes, {
  LiteRtCompiler compile = compileLiteRt,
}) {
  return (rgb, size) async {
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
      session = compile(modelBytes);
    } on Object catch (error) {
      throw StateError(
        'the learned engine\'s LiteRT model could not start: $error',
      );
    }
    try {
      _validateContract(session, size: size);
      final outputs = session.run([input]);
      return (outputs[0], outputs[1]);
    } finally {
      session.close();
    }
  };
}

/// An [ArrowNetInference] that declines every call with [reason] —
/// what the app hands the engine while the model asset loads, and
/// when it cannot be loaded, so the failure surfaces per
/// recognition run instead of arrows silently scored by an engine
/// nobody chose.
ArrowNetInference decliningInference(String reason) =>
    (_, _) async => throw StateError('the learned engine declined: $reason');

/// Checks the compiled [session] against the export contract
/// (assets/models/taska-distilled.json): one float32 NHWC input of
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
