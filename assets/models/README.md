# Learned-engine artifacts

`taska-zoom-1024.litert` and `taska-zoom-512.litert` — task A's
real-photo fine-tuned impact-detection model (the short-named **AI**
choice), one set of weights exported twice at fixed input sizes
(`ArrowHeatmapNet`, width 1.0, 398,707 parameters). They come from
`training/experiments/task_a_real_paste_finetune.py --arm zoom --seed 1`:
synthetic-pretrained weights, reviewed real-photo fine-tuning with
synthetic replay, and random zoom augmentation (70% of real samples
zoomed 1-2.5x around a label), exported with
`training/arrow_engine/export.py --size 1024` and `--size 512`.
The app serves them through the flutter_litert adapter
(`lib/recognition/learned_inference.dart`). Full-size faces run the
1024 artifact on the rectified face upscaled (cubic); 20 cm five-ring
spots run the 512 artifact. The default engine is the **hybrid**:
`PeakEngine` and this AI produce candidate lists that are merged with a
consensus boost, and single-engine candidates are kept for confirmation.
In the current single-isolate implementation Peak's synchronous pass runs
before the learned inference, so the two passes do not overlap in wall
time. AI remains selectable on its own for comparison.

- Input: NHWC float32 `[1, S, S, 3]`, RGB bytes / 255, S = 1024
  (`taska-zoom-1024`) or 512 (`taska-zoom-512`).
- Outputs: heatmap `[1, 1, S/2, S/2]` (sigmoid) and offset
  `[1, 2, S/2, S/2]` (channel 0 = x, 1 = y), both NCHW-flattened.
- The authoritative contract (shapes, decode parameters,
  provenance, torch-vs-artifact deviations) is the sidecars
  `taska-zoom-1024.json` and `taska-zoom-512.json`.
- sha256 (1024):
  `e44bc79b5b06da703f307a368033bbfb27b0bae44f88b03616a9612512b66a91`
- sha256 (512):
  `73a5acb4b0cc34cb437fc6867110601d00e9e9e6abd4164ada2599cdbf516293`

Training combines the synthetic scale-aware generator in
`training/data/synthetic.py` with reviewed real-photo fine-tuning;
the source photographs are not embedded in the artifact. The app
uses the sidecar's operating point: 0.25 for full-size faces
and for 20 cm five-ring spots, with a flat-frame
short-circuit before inference. The full DINOv2-S + AnyUp teacher is
reproducible through `training/experiments/task_a_anyup_export.py`,
but deliberately not bundled: that graph exports to 353 MB /
~305 GFLOPs, while this student is 1.6 MB / ~2.4 GFLOPs at 512 (about
four times that at 1024).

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

`taska-zoom-*.litert` is different: its real-photo fine-tune uses
reviewed photographs from the maintainer's local calibration runs
(kept out of the repository). Seed 1 of the recipe is bundled; it was
trained on the reviewed bases only. The historical 33-face `eval-a4`
pack is not photo-disjoint: 15 faces were rectified from a photograph
that also appears in the bases pack, 4 of those from one whose bases
were reviewed and trained on (`training/tools/photo_disjoint.py`
lists them). On those 33 faces (1,287 holes, 2026-12-31) it reaches
F1 0.496 at 0.25 with the 1024 input, against 0.38 for the previous
512-input model; four training seeds give 0.492 to 0.509. Without the
4 trained-photo faces (29 faces) it scores 0.502.

The default eval pack is now `eval-a4-photo-disjoint`, built by
`training/tools/photo_disjoint.py`: 19 faces from 14 original photos.
The 18 complete faces (1,082 holes, 13 photos) score **F1 0.486**
(95% photo-group bootstrap CI 0.328–0.553) at 0.25. The earlier
0.498 "18-face" figure came from a 20-face pack that still contained
two crops from a bases photo; the stricter subset is the honest
comparison. Normal single-end faces score about as before (0.47
against 0.49); most of the gain comes from two heavily used faces
with 4-6 px holes.
The 15-spot external pack scores F1 0.82 at 0.35 and 0.84 at 0.25.
20 spots (408 holes) from the user's own Pixel photos, labelled for
this purpose, score 0.72 at 0.35 (precision 0.98, recall 0.57) and
0.78 at 0.25 (0.91, 0.69), so spots now use 0.25. Fresh
photos that share nothing with the training photographs remain the
acceptance gate.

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
