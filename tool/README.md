# Recognition debugging tools — a personal cheat sheet

How to run the photo-recognition tools on real photos, without
Claude in the loop. Everything runs from the repo root.

## The one rule that trips you up first

The tools run as tests, not scripts:

```
flutter test tool/recognition_debug_test.dart --dart-define=PHOTO=debug_photos/foo.jpg
```

`dart run tool/…` does **not** work — the opencv_dart native library
only builds under `flutter test`. (If a fresh checkout can't build it
at all on macOS: `tool/bootstrap_opencv_native.sh` — the CLT-only
SDK-lookup bug is fixed upstream in
[native_toolchain_cmake#53](https://github.com/rainyl/native_toolchain_cmake/pull/53),
so the workaround retires once a released opencv_dart carries it.)

Prints appear at the **end** of the run — `flutter test` buffers
them. The run takes ~30–60 s.

## Where things go

- `debug_photos/` — drop photos here. Gitignored: they never enter
  the repo.
- `debug_out/<photo basename>/` — generated artifacts. Also
  gitignored.
- HEIC photos do not decode (the pure-Dart `image` package can't);
  convert first: `sips -s format jpeg photo.heic --out photo.jpg`.

## Tool 1: what is in this photo — `tool/photo_stats_test.dart`

No calibration needed, no face size needed. Prints WA zone-color
pixel shares, per-color bounding boxes and an ASCII map of the photo
(G gold, R red, B blue, K black, W white, `.` other) — this is how
you "see" the structure without opening an image viewer.

```
flutter test tool/photo_stats_test.dart \
  --dart-define=PHOTO=debug_photos/target.webp
```

With `CENTER=cx,cy` (a rough guess at the face center, from the
ASCII map) it also prints a **radial color profile**: per radius,
the zone-color shares of that ring. On multi-spot sheets pass one
center per spot, `;`-separated (`CENTER=cx,cy;cx,cy;cx,cy`). Zone transitions read straight
off it — gold till r≈44, red till ~100, solid blue 112–152 — and for
a 10-zone face the blue band is 0.4–0.6 of the face radius, so
`face radius ≈ blue-band-center / 0.5`. That is how the WebP photo
got its `rim:433,501,258` calibration. `GRID=48` changes the map
resolution.

## Tool 2: the full pipeline — `tool/recognition_debug_test.dart`

Runs exactly what the app runs — `processPhoto` → calibration →
`rectifyToFace` → the engines — with numbers in the console and
annotated images in `debug_out/`.

```
flutter test tool/recognition_debug_test.dart \
  --dart-define=PHOTO=debug_photos/target.webp \
  --dart-define=FACE=40 \
  --dart-define=CALIB=rim:433,501,268
```

### Defines

| Define | Values | Notes |
|---|---|---|
| `PHOTO` | path | required |
| `FACE` | 40 / 60 / 80 / 122 / 3spot / 3spot-tri | default 40; `3spot` = vertical layout, `3spot-tri` = triangular — the sheet fit matches the printed layout, so the arrangement must match the photo; CALIB=rim works the same under either |
| `CALIB` | `auto` (default) / `none` / `rim:cx,cy,r` / `manual:px,py;px,py;px,py;px,py` | rim/manual coordinates are in the *processed* photo's pixels; manual order is top, right, bottom, left of the outer ring |
| `ENGINE` | `both` (default) / `dart` / `opencv` / `peak` / `all` | which real engines run |
| `THRESH` | number | contrast threshold override (default 24; same knob as the app's developer-mode slider) |
| `SCORE` | 0–1 | peak-engine shape-score override (default 0.45; same knob as the app) |
| `RES` | number | rectification resolution override |
| `RAW` | 1 | skip `processPhoto`, analyze the file as-is |
| `CANNY` | `lo,hi` | Canny thresholds for the calibration replay (default 80,160) |
| `OUT` | dir | output directory (default `debug_out/<basename>`) |
| `PEAKS` | 0/1 | instrumented PeakEngine pass, default on |

### A normal session

1. **Stats first**: run `photo_stats_test` on the new photo, read
   the ASCII map. Dark background around the face → auto-calibration
   will probably fail; note the face center, run again with
   `CENTER=…` and read the radius off the radial profile.
2. **Harness with `CALIB=auto`**: if it fails (it prints why — the
   replay section shows what the ring estimator rejected), rerun
   with `CALIB=rim:…` from step 1.
3. **Check the artifacts** in `debug_out/<photo>/`:

   | File | Shows |
   |---|---|
   | `02_rectified.png` | the face as the engine sees it — is the calibration right? |
   | `11_calib.png` | the warped zone rings over the photo (green = rim) |
   | `14_candidates_peaks.png` | the peak engine's picks (green circles) |
   | `15_candidates_peak.png` | same, from the real engine |
   | `09` / `10` | the Dart / OpenCV blob engines' picks |
   | `07` / `08` | blob verdicts, dark / light sign (green = kept, red = rejected) |
   | `03`–`06` | response heatmaps and threshold masks |

4. **Read the console**: the PeakEngine stage funnel (how many
   pixels died at score / radius / contrast / surround / NMS), the
   per-candidate table (confidence, shape, contrast, ring%), and the
   engine outputs.

### The lines that must say OK

Every instrumented pass ends with a cross-check, e.g.
`PeakEngine cross-check: instrumented == engine (19 candidates)`.
A `CROSS-CHECK MISMATCH` means the harness's verbatim copy of an
engine has drifted from `lib/recognition/…` — fix the copy before
trusting any of the tables. (Same for the Dart line after section 5.)

## Tuning

- Quick experiments: rerun with different `THRESH` / `SCORE` —
  these are the same two knobs the app exposes under
  Settings → Developer mode.
- Changing the algorithm itself: edit `lib/recognition/peak_engine.dart`,
  then keep the harness copy in `tool/recognition_debug_test.dart`
  in sync (`_instrumentedPeakPass` and friends — the cross-check
  will tell you if you forgot), and run the synthetic scenarios:
  ```
  flutter test test/recognition/peak_engine_test.dart
  ```
- Photos that produced interesting failures are worth keeping in
  `debug_photos/` — they are the regression set for the next engine
  (and eventually the training set, see `docs/DATA_SERVICE.md`).

## Tool 3: the label gate — `tool/label_ingest_test.dart`

Runs app-exported calibration run records through the ingestion
gate (the trust boundary between the app's share output and the
training pool): mode must be manual, the photo must hash to the
record's `contentHash` (stored exports or picker-passed originals
— camera-roll copies of photos the picker downscaled will not),
the taps must rebuild the calibration exactly, no derived spots,
and every spot's rectified face must survive the layout check
(mismatch rejects, can't-verify proceeds).

```
flutter test tool/label_ingest_test.dart \
  --dart-define=RECORDS=debug_out/batch/records.json \
  --dart-define=PHOTOS=debug_out/batch/photos
```

`RECORDS` takes one record's JSON or the array the photo viewer's
share produces (merge multiple shares into one array file). The
output ends with the batch summary and the photos that matched no
record — the negatives candidates.

## Tool 4: COCO pool relabel — `tool/pool_relabel_test.dart`

Classical relabel of an external COCO pool for task B: the lean
single-face pipeline (processPhoto → AutoCalibration → rectify →
layout check) over every photo, emitting verdict-gated rim-keypoint
labels — the four ring extremes in processed-photo pixels. Photos
whose target is not a 10-zone single face fail the check and drop
(that is the intended filter); the bbox-derived circle pseudo-labels
it replaces taught nothing.

## Tool 5: the layout profile — `tool/rectified_profile_test.dart`

The layout check on a rectified photo: per-spot boundary readings,
with `LAYOUT=spot` for the 5-zone spot table. The check's own
numbers, straight — the same measurement the gate and the selection
scorer consume.

## Why the tools exist (one paragraph)

The tools grew out of a debugging session in which the blob engines
passed every synthetic test and failed every real photo — clustered
holes merged into blobs the area filter rejected, creases fired the
light sign, and the rim-seeking auto-calibration found nothing on dim
indoor shots. None
of that was visible without per-stage numbers (console) and annotated
overlays (eyeballs). The tools are the permanent version of that
debugging setup: numbers for whoever reads logs, pictures for whoever
has eyes.
