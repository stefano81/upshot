# Learned-engine artifacts

`taska-distilled.litert` — task A's real-photo fine-tuned
impact-detection model (the short-named **AI** choice)
(`ArrowHeatmapNet`, width 1.0, 398,707 parameters), produced by
`training/experiments/task_a_final_fit.py` from synthetic-pretrained
weights with reviewed real-photo fine-tuning and synthetic replay.
The app serves it through the flutter_litert adapter
(`lib/recognition/learned_inference.dart`). The default engine is the
**hybrid**: `PeakEngine` and this AI run concurrently, their
candidate lists are merged with a consensus boost, and single-engine
candidates are kept for confirmation. AI remains selectable on its
own for comparison.

- Input: NHWC float32 `[1, 512, 512, 3]`, RGB bytes / 255.
- Outputs: heatmap `[1, 1, 256, 256]` (sigmoid) and offset
  `[1, 2, 256, 256]` (channel 0 = x, 1 = y), both NCHW-flattened.
- The authoritative contract (shapes, decode parameters,
  provenance, torch-vs-artifact deviations) is the sidecar
  `taska-distilled.json`.
- sha256:
  `76397a66462aa7f765fa513ac8fb6e436dd0242777c768a97a6b5e5066110ca7`

Training combines the synthetic scale-aware generator in
`training/data/synthetic.py` with reviewed real-photo fine-tuning;
the source photographs are not embedded in the artifact. The app
uses the sidecar's face-dependent operating point: 0.25 for
full-size faces and 0.35 for 20 cm five-ring spots, with a flat-frame
short-circuit before inference. The full DINOv2-S + AnyUp teacher is
reproducible through `training/experiments/task_a_anyup_export.py`,
but deliberately not bundled: that graph exports to 353 MB /
~305 GFLOPs, while this student is 1.6 MB / ~2.4 GFLOPs.

The hybrid remains coverage-oriented — union keeps single-engine
candidates, consensus raises confidence — and every proposal remains
confirm-before-score.

`taska2.litert` — the previous synthetic-only Task A artifact, kept
for provenance. It is no longer loaded by the app.

- sha256:
  `99e366de8f6b780cbcf32d18910c94546882d030856f21e3940a28a1b44ea07b`

`taskb-regression.litert` — task B's single-face alignment model
(`RimRegressionNet`, 421,968 parameters), the LiteRT export of the
regression head from the #127 readout experiment. It is served
through `lib/recognition/learned_rim.dart` as the learned proposer of
automatic calibration (the developer-mode pipeline selector retired
2026-12-29); multi-spot faces stay on the sheet fit.

- Input: NHWC float32 `[1, 512, 512, 3]`, RGB bytes / 255,
  letterboxed with mid-gray padding.
- Output: one float32 `[1, 4, 2]` tensor — normalized (x, y)
  letterbox coordinates for the photo-frame rim extremes in
  top/right/bottom/left order.
- The contract (shapes, decode parameters, provenance,
  torch-vs-artifact deviation) is the sidecar that
  `training/rim_estimator/export.py` writes next to the artifact; it is
  not committed for this model, so re-export to regenerate it.
- sha256:
  `80de656e2349cbdfdf1bff0b909f236480425cfcd23afa901aa830d2a8b45ed1`

`taskb-regression.litert` trains on public CC BY / MIT target-face
pools; no private photos are baked into its weights. The model is
experimental: it proposes a calibration, and the classical refinement
and layout verification remain the accept gate.

`taska-distilled.litert` is different: its real-photo fine-tune uses
reviewed photographs from the maintainer's local calibration runs
(kept out of the repository). It comes from
`training/experiments/task_a_final_fit.py`, which fits every reviewed
photo and has no held-out real split, so its sidecar carries no
validation loss. Treat it as a release candidate. Source-grouped 5-fold
cross-validation of the same recipe on the reviewed bases
(`training/experiments/task_a_cv.py`, 2026-12-30) measured micro F1 0.46
against 0.28 for the starting checkpoint (difference 0.18, 95% interval
0.12 to 0.22, 27 images from 20 source groups); fresh source-disjoint
photos remain the acceptance gate.

`ring_edge_640.litert` and `ring_edge_384.litert` — task B's learned
ring-edge net (596,000-parameter `RingEdgeNet`, five soft edge maps for
the printed rings at 0.2, 0.4, 0.6, 0.8 and 1.0 of the face radius),
exported twice at fixed input sizes by
`training/experiments/task_b_ring_edge_export.py` (the same weights;
LiteRT shapes are static). They feed the two-conic bootstrap behind the
`LEARNED_CONIC` build flag, on by default
(`lib/recognition/ring_edge_evidence.dart`,
`lib/recognition/conic_bootstrap.dart`); built with
`--dart-define=LEARNED_CONIC=false` the app does not load them.

- Input: NHWC float32 `[1, S, S, 3]`, RGB / 255, the photo letterboxed
  to the top-left of an S×S canvas with the last column and row
  replicated into the padding; S = 640 for photos, 384 for rectified
  faces.
- Output: NHWC float32 `[1, S/2, S/2, 5]`, sigmoid applied.
- Parity against the PyTorch module on real photos: max abs deviation
  4.6e-6 (640) and 3.5e-6 (384).
- sha256: `674a976bf27165750645126d90bc08ee0c689c51af0a2b068c0fe0a3c7646da5`
  (640), `d8fa56e99fbda51a75a9b7cdae0f27ddeb449084e2a86cd68328b5afad93db28`
  (384).
- Trained on the generated `experiment-real-512` rectified faces,
  re-rendered into photos through known homographies over procedural
  backgrounds (`training/experiments/task_b_ring_edge_head.py`), so the
  edge targets are exact; no manual or pseudo labels, and none of the
  FITA collection. The bootstrap's gates, not the net, decide
  acceptance.
