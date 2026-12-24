# Learned-engine artifacts

`taska-distilled.litert` — task A's experimental developer-mode
impact-detection model (the short-named **AI** choice)
(`ArrowHeatmapNet`, width 1.0, 398,707 parameters), the LiteRT export
of the AnyUp-distilled student produced by
`training/experiments/task_a_distillation.py`. The app serves it
through the flutter_litert adapter
(`lib/recognition/learned_inference.dart`) as the default engine.

- Input: NHWC float32 `[1, 512, 512, 3]`, RGB bytes / 255.
- Outputs: heatmap `[1, 1, 256, 256]` (sigmoid) and offset
  `[1, 2, 256, 256]` (channel 0 = x, 1 = y), both NCHW-flattened.
- The authoritative contract (shapes, decode parameters,
  provenance, torch-vs-artifact deviations) is the sidecar
  `taska-distilled.json`.
- sha256:
  `4c7007bbd769d31f2610cffd22c38066a8923f6785ae1572dc9ff79940220fc2`

Training data is synthetic only: the scale-aware generator in
`training/data/synthetic.py`, with soft targets from the AnyUp
teacher. No consented or private photos are baked into these weights.
The app decodes at the sidecar's 0.20 threshold and short-circuits
uniform frames before inference. The full DINOv2-S + AnyUp teacher is
reproducible through `training/experiments/task_a_anyup_export.py`,
but deliberately not bundled: that graph exports to 353 MB /
~305 GFLOPs, while this student is 1.6 MB / ~2.4 GFLOPs.

Peak remains the default because AI is not a measured accuracy win:
on the first synthetic split at the shipped threshold it is
essentially tied with the GT-only student (0.445 vs 0.450 F1), and
on the real proxy-label split it trails the incumbent (0.043 vs
0.156 F1). AI stays a developer-mode option for gathering
corrections; every proposal remains confirm-before-score.

`taska2.litert` — the previous synthetic-only Task A artifact, kept
for provenance. It is no longer loaded by the app.

- sha256:
  `99e366de8f6b780cbcf32d18910c94546882d030856f21e3940a28a1b44ea07b`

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
