# Learned-engine artifacts

`taska2.litert` — task A's hole-detection model (`ArrowHeatmapNet`,
width 1.0, 398,707 parameters), the LiteRT export of
`debug_out/trained/taska2/best.pt` (epoch 12) produced by
`training/arrow_engine/export.py`. The app serves it through the
flutter_litert adapter (`lib/recognition/learned_inference.dart`)
behind the developer-mode engine selector entry.

- Input: NHWC float32 `[1, 512, 512, 3]`, RGB bytes / 255.
- Outputs: heatmap `[1, 1, 256, 256]` (sigmoid) and offset
  `[1, 2, 256, 256]` (channel 0 = x, 1 = y), both NCHW-flattened.
- The authoritative contract (shapes, decode parameters,
  provenance, torch-vs-artifact deviations) is the export sidecar
  `debug_out/trained/taska2.json`.
- sha256:
  `99e366de8f6b780cbcf32d18910c94546882d030856f21e3940a28a1b44ea07b`

Training data is synthetic only (the Dart `paintFace` fixture
promoted to a generator, `training/data/synthetic.py`): no
consented or private photos are baked into these weights. The
model is highly experimental — on real photos it recovers about
29% of the peak engine's candidates and over-fires
(docs/TRAINING.md, task A).

`taskb-regression.litert` — task B's single-face alignment model
(`RimRegressionNet`, 421,968 parameters), the LiteRT export of the
regression head from the #127 readout experiment. It is served
through `lib/recognition/learned_rim.dart` behind the developer-mode
Task-B pipeline selector; multi-spot faces stay on the sheet fit.

- Input: NHWC float32 `[1, 512, 512, 3]`, RGB bytes / 255,
  letterboxed with mid-gray padding.
- Output: one float32 `[1, 4, 2]` tensor — normalized (x, y)
  letterbox coordinates for the photo-frame rim extremes in
  top/right/bottom/left order.
- The authoritative contract (shapes, decode parameters, provenance,
  torch-vs-artifact deviation) is the export sidecar produced by
  `training/rim_estimator/export.py`.
- sha256:
  `80de656e2349cbdfdf1bff0b909f236480425cfcd23afa901aa830d2a8b45ed1`

Training data is public CC BY / MIT target-face pools; no private
photos are baked into these weights. The model is experimental: it
proposes a calibration, and the classical refinement and layout
verification remain the accept gate.
