# Data service — the recognition data flywheel

Sub-roadmap for the service that collects recognition telemetry (the
app's agreement/disagreement with its own on-device proposals) and the
dev-time pipeline that periodically refines the models/techniques for
the two on-device tasks: **A** hole detection, **B** alignment.
Companion to [ROADMAP.md](ROADMAP.md) Phase 3 (app-side items) and
[DESIGN.md](DESIGN.md) "Decided" (2026-12-16 entry). Provider free
tiers verified 2026-12-16.

## Principles

- **Both tasks stay on-device.** Hole detection and alignment never
  run in the cloud; production inference is local (classical engines
  now, learned engines bundled as TFLite later). The service collects
  *labels*, not inference work.
- **The service is thin and event-driven.** A Cloudflare Worker
  (edge, ~ms per request) + R2 (objects) + D1 (registry/counters).
  No persistent compute, no queue. The periodic refinement is a
  dev-time batch pipeline (export → train → eval → release), not a
  live service — nothing runs between uploads.
- **Opt-in, off by default** (GDPR): participation is a setting with
  plain-language consent. No accounts — identity is a
  device-generated keypair.
- **Free-tier only, one operator — and training is local.** The
  collection side is sized so a club (~50 active archers) runs
  permanently inside Cloudflare/GitHub free tiers; refinement runs
  on the developer's laptop (YOLO11n at this corpus size is an
  hour-scale job, not an infrastructure problem). The honest
  overflow point (~150–200 archers at high correction rates) costs
  ~$5/month of R2 — an adoption-funded problem that shrinks as the
  model improves and correction uploads decay.
- **Open source end-to-end.** Worker and training code live in this
  repo. The official instance is the default endpoint; self-hosting
  the same code on another Cloudflare account is possible by
  construction (a configurable endpoint in the app is deliberately
  deferred — see Open decisions).

## What is collected: the run record

One record per recognition run (an engine executing on one photo),
written locally first (PhotoStore sidecar, JSON keyed by the photo's
content hash, appended when the same photo is re-run) and uploaded
only for opted-in devices:

- **Envelope**: device id (public-key fingerprint), app version,
  engine id + algorithm-params version, timestamp.
- **Calibration (task B)**: mode (manual taps / automatic), the four
  ring-extreme taps in photo-pixel space, the homography actually
  used, and failure signals — automatic estimation failed, user
  redid the calibration, user nudged points afterwards.
- **Proposals + outcomes (task A)**: every `ArrowCandidate`
  (position, spot, confidence) with its outcome:
  - *accepted* — confirmed as-is (agreement);
  - *moved* — confirmed after repositioning (stores the
    proposal→final delta);
  - *dismissed* — rejected by the user;
  - *missed* — user positioned an arrow the engine never proposed.
- **Context**: face definition, discipline, distance, arrows per
  end, photo content hash, known-hole coverage (below), and whether
  the flow degraded to plain tap-to-score.
- **Image artifact**: a 1024-px re-encode (~300 KB) of the photo —
  enough for both tasks. Rectified training crops are regenerated
  offline from the recorded homography with the same `rectifyToFace`
  math, keeping the artifact small and the pipeline reproducible.

**Known-hole coverage** — the fraction of candidates matching the
known-hole set that hole subtraction already computes. High coverage
→ clean training data (every visible hole is labeled from local
history). Low coverage → club-shared faces: other archers' holes are
visible but unlabeled, and *dismissed ≠ false positive* — a dismissed
candidate is usually a real hole that just isn't this archer's.
Detection ground truth and attribution are different labels;
low-coverage runs go to assisted labeling or eval-only, never raw
into training.

## Consent & privacy

- Opt-in setting, off by default; the consent text names training
  *and* the publication of de-identified crops (wording is an open
  decision — it gates M2).
- Photos already lose EXIF at capture; the telemetry artifact is a
  1024-px re-encode.
- The corpus is processed only by the operator — R2 plus the
  developer's machine. Training never sends user photos to a third
  party; this is why training is local, not on a hosted GPU service.
- Everything a device uploads lives under one R2 prefix
  (`runs/<deviceId>/…`): deletion is a signed request that wipes the
  prefix — no email, no account, GDPR-friendly by construction.
- Lifecycle rule expires raw image artifacts after 12–24 months;
  label JSON (KBs) is kept.
- Published datasets are built from rectified face crops only — the
  warp removes background and bystanders, so the data is
  de-identified by construction, not by policy alone.

## Identity, quotas, abuse

- Device keypair generated at opt-in; public key registered with the
  Worker (D1). Run uploads and the delete request carry a signature
  — the key *is* the account.
- Per-device quotas enforced in D1: ~100 runs/day, ~50 MB/day (an
  honest archer peaks at a few dozen ends on a competition day).
- The app-level bearer token (per release, revocable) stays as the
  coarse gate — blast-radius minimization as decided 2026-12-15; the
  device key adds per-device identity on top.
- The Worker validates the JSON schema and caps sizes (10 ms CPU is
  ample for a few KB); image bytes go straight to R2 via a
  presigned PUT scoped to the exact key. Revocation list + kill
  switch env var for the day the token leaks.

## API & storage

Detailed spec — endpoints, D1/R2 layout, auth, quotas, and the
run-record contract — drafted in [WORKER_DESIGN.md](WORKER_DESIGN.md);
the sketch:

- `POST /v1/register` — register the device public key.
- `POST /v1/runs` — run-record JSON (written via R2 binding); the
  image bytes follow via a hash-verified PUT.
- `DELETE /v1/data` — device-signed; wipes both R2 prefixes.
- Model distribution bypasses the Worker entirely: weights attach
  to GitHub Releases (free CDN) — bundled in the APK at first,
  fetched as an update later if it ever matters.
- R2 layout: `runs/<deviceId>/<runId>.json` and
  `imgs/<deviceId>/<runId>.jpg` — two prefixes so the lifecycle
  rule expires only images; per-device keying trades cross-device
  dedup for a trivially correct deletion story.

## Upload policy & volume

- Interesting runs (any moved/dismissed/missed outcome, or a
  calibration failure/re-do): always uploaded.
- Clean runs (pure agreement): ~10% subsample — true negatives,
  regression guard.
- Artifact: 1024-px JPEG ≈ 300 KB.
- 50 active archers × ~450 ends/yr × ~55% uploaded early (decaying
  as the model improves) ≈ **3–4 GB/year** vs R2's 10 GB free tier.
- Worker + D1 load: ~60 requests/day against 100k/day.
- Overflow (~150–200 archers at high correction rates): ~$5/month
  of R2 storage.

## Providers (free tiers, verified 2026-12-16)

| Function | Provider | Free tier | Fit |
|---|---|---|---|
| Edge + auth + validation | Cloudflare Workers | 100k req/day, 10 ms CPU | ample |
| Object storage | Cloudflare R2 | 10 GB-month, 1M writes/mo, egress free | ≈3–4 GB/yr at club scale |
| Registry + counters | Cloudflare D1 | 5 GB, 100k writes/day | thousands of devices |
| Training compute | the developer's laptop | — | YOLO11n on a 1–5k-image corpus ≈ an hour or less on Apple Silicon |
| Assisted labeling (club faces only) | CVAT or Label Studio, self-hosted | open source, local Docker | pre-annotations from the app's own engines |
| Model + dataset hosting | GitHub Releases / HF Hub | Releases 2 GB/file; HF public repos free | MBs of TFLite; GBs of crops |
| Pipeline automation | GitHub Actions | free on public repos | dataset build, TFLite export, eval smoke |

Escape hatch, not in the default path: Kaggle's free GPU (~30
GPU-h/week, T4×2/P100) if the model or input resolution scales past
laptop territory (RF-DETR-class models, imgsz 1280+ for small holes)
or a contributor without a capable machine wants to reproduce
training. Roboflow is dropped entirely — further superseding the
2026-12-15 decision — which also removes its verified caveats (new
projects default public; private projects carry data licensing on by
default) and one more third party from the data path. The Worker+R2
topology is unchanged.

## Periodic refinement (dev-time, human-in-the-loop)

Trigger: the corpus grows by a few hundred interesting runs, or the
in-the-wild correction rate (per-engine accuracy stats, ROADMAP
Phase 2) drifts up, or a quarter passes — whichever comes first.

1. `tool/` export: R2 → local dataset (YOLO format); regenerate
   rectified crops via the recorded homographies.
2. Train locally: YOLO11n for task A (native TFLite export) on the
   dev laptop — pinned environment (`uv` lock or Dockerfile) in the
   repo so any contributor can reproduce it; Kaggle only via the
   escape hatch above.
3. Eval: held-out corrections for A; the accumulated calibration
   taps are the eval set for B — and for any classical calibration
   change, since task B prefers the second-ring homography first
   (ROADMAP Phase 2 open item); a learned keypoint detector is the
   fallback if contour extraction keeps failing on glare/blur.
4. Gate: a model ships only if it beats the incumbent on the
   held-out set. No auto-deploy — weights attach to a GitHub
   Release and reach devices with an app update.

## Milestones

Re-prioritized 2026-12-17 (ROADMAP Track C): M1 begins as soon as
M0's contract exists, rather than after it is exercised — adoption
is live, and remote usage only becomes corpus through the upload
path.

- [x] **M0 — capture (no service), 2026-12-17.** PhotoStore sidecars with the
      run-record schema; the outcome taxonomy distinguishes
      moved/dismissed/missed; coverage flag; share-sheet export.
      Pure-local; can land before any cloud exists. (ROADMAP
      Phase 3(a).)
- [x] **M1 — Worker skeleton**, 2026-12-17. `POST /v1/register` +
      `POST /v1/runs` JSON-only; D1 registry + quotas; bearer auth.
      No images yet.
- [ ] **M2 — consented upload.** Worker side landed 2026-12-17:
      `PUT /v1/runs/{runId}/image`, hash-verified against the
      record's `photo.artifactHash`, streamed through the R2
      binding (the 2026-12-15 presigned-URL decision refined in
      WORKER_DESIGN.md — same security posture, no SigV4, size and
      hash enforced before storage). Remaining: the opt-in setting
      and consent text in the app.
- [ ] **M3 — data rights.** Signed `DELETE /v1/data`; R2 lifecycle
      rules; revocation list.
- [ ] **M4 — first refinement.** Export → local train → eval
      report against held-out corrections + taps. Even a small
      corpus exercises the loop end-to-end.
- [ ] **M5 — publication.** HF dataset (rectified crops, CC BY 4.0
      leaning), weights on Releases, training script + pinned
      environment in-repo.

The learned engines themselves are ROADMAP Phase 3(d) — app-side
work, not service work.

## Open decisions

- Consent wording (gates M2) — must name training and publication.
- Dataset license — leaning CC BY 4.0.
- Configurable endpoint / club self-hosting — deliberately
  deferred; the Worker being in-repo keeps it possible later.
- Assisted labeling for low-coverage club faces: CVAT/Label Studio
  with engine pre-annotations now vs a future in-app "label all
  holes" review mode.
- Retention period for raw image artifacts (12 vs 24 months).
