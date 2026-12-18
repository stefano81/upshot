# Worker design — the collection service in detail

v0.2 (2026-12-17): **M1 built and deployed** (register, runs,
quotas, CI); **M2's worker side is built** (image PUT, hash
verification, budget fuse) — the app-side upload path is what
remains of M2. This is the technical spec behind
[DATA_SERVICE.md](DATA_SERVICE.md) milestones M1–M3; the run-record
schema below is also the contract M0 (corpus capture, app-side)
writes against, which is what lets the two tracks proceed in
parallel.

## What the Worker is (and is not)

- One Cloudflare Worker, TypeScript, deployed from this repo.
  Endpoints: register a device, accept run records + image
  artifacts, delete a device's data, stats. Nothing else — no
  model distribution (GitHub Releases), no sync, no inference.
- Stateless between requests; all state is D1 (registry, quotas)
  and R2 (objects). No KV, no queues, no cron.
- Native clients only → no CORS, no HTML, no cookies. JSON in,
  JSON out, raw bytes for images.

## Repo layout

```
service/
  worker/
    wrangler.toml            # bindings: DB (D1), BUCKET (R2)
    src/
      index.ts               # router
      auth.ts                # bearer + Ed25519 verification
      register.ts            # POST /v1/register
      runs.ts                # POST /v1/runs, PUT image
      delete.ts              # DELETE /v1/data
      quotas.ts              # D1 counters + budget fuse
      record.ts              # zod schema for the run record
    migrations/*.sql         # wrangler d1 migrations
    test/*.test.ts           # @cloudflare/vitest-pool-workers
  schema/
    run-record.v1.json       # generated from zod; the shared contract
  scripts/                   # dev seeds, later the M4 export
```

The run-record contract is single-sourced: the zod schema in
`record.ts` is canonical, `zod-to-json-schema` emits
`service/schema/run-record.v1.json`, and the Dart side (M0) plus
the training pipeline (M4) consume that JSON Schema — fixture
round-trip tests keep the three honest.

## Auth model (two layers)

1. **App bearer token** — `Authorization: Bearer`, value is the
   Worker secret `APP_TOKEN`, baked per release, rotatable
   (secret + app update). The coarse gate, as decided 2026-12-15.
2. **Device keypair** — Ed25519, generated on device at opt-in
   (stored in `flutter_secure_storage`). `deviceId` =
   `hex(sha256(publicKey))[0:32]`. Every `/v1/runs` and
   `/v1/data` request carries `X-Device-Id`, `X-Timestamp`
   (ISO 8601; reject skew > 5 min), and `X-Signature` =
   Ed25519 over `method + path + sha256(body) + timestamp`.
   The Worker looks the public key up in D1 and verifies.
   Asymmetric on purpose: a D1 leak exposes public keys only —
   devices cannot be impersonated. (Verify WebCrypto Ed25519 in
   workerd at M1; fallback is a per-device HMAC secret, weaker
   against D1 leaks but simpler. Dart side:
   `package:cryptography`, pure Dart is fine at this volume.)

Registration itself authenticates with the bearer token only —
anyone holding the app token can register a device, which is
acceptable because quotas bound what a device can do and the
revocation flag bounds how long.

**Superseded 2026-12-17** (pre-deployment security review): bearer-
only registration admits unlimited synthetic devices, each with its
own daily quota, so a token holder can trip the budget fuse — an
availability DoS of junk-within-caps. The design that replaced it
is the enrollment procedure below (decided 2026-12-18); no real
traffic until it lands.

## Enrollment procedure (decided 2026-12-18)

Principles: join permission (the enrollment credential) and data
identity (the Ed25519 keypair) are different credentials, and the
server — never the client — decides when an identity comes to
exist. Keys stay **client-minted** (the WebAuthn/TPM shape: the
private key never transits the network, not even once); the server
*authorizes* identity creation rather than performing it.

### Two doors, one table

| | Code path (synchronous) | Request path (asynchronous) |
|---|---|---|
| Initiator | Operator pre-generates a code, hands it over | Device submits its key, no code |
| Operator decides | At code issuance — the handoff is the approval | At approval time, from a pending list |
| Call | `POST /v1/register {enrollmentCode, publicKey, …}` | same endpoint, code absent |
| Effect | enrollment born `approved` → devices row upserted | enrollment born `pending` → operator flips it → same upsert |
| Device learns | The 204 is the receipt | Polls `GET /v1/enrollment/status` — signed with the pending key, the same Ed25519 path looked up against `enrollments` |

`enrollments (public_key, device_id derived, status ∈ pending |
approved | rejected | expired, created_at, expires_at ~14 days,
code_hash nullable)`. Only `approved` creates a devices row;
pending junk never touches the registry, quotas, or stats.
Approval of a dead identity (revoked or deleted deviceId) is
refused in both paths — sticky deletion; a fresh keypair is the
only way back in. Considered and dropped: approval minting a relay
code for the async path — the sync path with extra steps, since
polling already solves notification.

### Enrollment codes

~10 chars Crockford base32 (≈50 bits) from
`crypto.getRandomValues`; stored as `hex(sha256(code))` — hashed
at rest, so a D1 leak reveals no live codes. Single-use, expiring
(default ~14 days, operator chooses TTL), revocable while unused;
`used_by` records the deviceId for audit. Codes are pure
transport: the app reads them from a QR (#35) or types them; the
QR payload is the code string only — no URL, nothing about the
endpoint.

### Caps

- Per-IP daily attempts (~20), keyed on a salted hash of
  `CF-Connecting-IP` — no raw IPs stored. Bounds code brute-force
  and codeless pending-request flooding alike.
- Global 100 successful enrollments (approvals) per day, a
  guarded meta counter — the fuse pattern.
- Pending rows expire and are lazily purged; failed attempts
  write nothing.

### Admins (the operator surface)

`admins` holds two principal kinds, both revocable, both bounded
to codes and pending enrollments — no user-data read, no deletion:

- **Token admins** — a per-admin token, issued once, hashed at
  rest. Distribution is personal (email, WhatsApp, in person);
  the channel is treated as hostile-but-acceptable because the
  token is revocable and low-blast-radius.
- **Promoted devices** — an existing admin promotes a registered
  device by deviceId; the device's own Ed25519 signature then
  authorizes admin calls. No secret ever transits any channel —
  the stronger path — and revoking the device kills its admin
  rights through the one existing mechanism.

Admin endpoints accept either credential. The `OPERATOR_TOKEN`
secret bootstraps the first admin and stays the stats credential.
App side: an admin section for code generation + QR display
(`qr_flutter`, the render side of #35's scan) and the
pending-approval list.

**Deferred with trigger** (2026-12-18): passkeys and club-level
permissions — revisit at genuine multi-admin scale. Passkeys
force RP-ID domain binding (which breaks on any platform move —
the exit-optionality priority) and still need a token bootstrap;
the token + promotion model upgrade-paths to them with no
throwaway work.

## Endpoints

- `POST /v1/register` — bearer auth. Body:
  `{deviceId, publicKey (base64 SPKI), platform, appVersion}`.
  Upserts into `devices`. Idempotent. 204.
- `POST /v1/runs` — bearer + device signature. Body: the run
  record (below), ≤ 64 KB. Worker: validate against the zod
  schema (~sub-ms), check revoked flag, check+increment quotas,
  write the record to R2, return `201 {runId}`. Retries with the
  same `runId` overwrite the same key — idempotent by construction.
- `PUT /v1/runs/{runId}/image` — bearer + device signature, raw
  body. Worker: enforce ≤ 512 KB, buffer (trivial at this size),
  verify `sha256(body)` equals the record's `photo.artifactHash`
  (reject otherwise — end-to-end integrity), store via the R2
  binding. 201. Then sanitize (2026-12-18): a byte-level marker
  walk drops APP1 (EXIF/XMP — the GPS carriers) and COM, keeps
  APP0/APP2 and all structure verbatim; unparseable bytes are
  422 — out of contract, and a loud canary if the app's encoder
  ever regresses. The artifactHash binds the *received* bytes, and
  the strip is a no-op for app-re-encoded artifacts, so stored ===
  artifactHash for every legit client. Quota and the fuse count
  the sanitized length; customMetadata keeps the received-bytes
  hash plus `stripped: 'true'` when bytes changed. M4's export
  verifies objects against the customMetadata hash and must
  expect stored ≠ artifactHash only for stripped objects.
- `DELETE /v1/data` — bearer + device signature (the strong
  proof-of-key request; this is the GDPR right). Wipes
  `runs/<deviceId>/` and `imgs/<deviceId>/`, stamps
  `devices.deleted_at`. 200 `{objectsDeleted}`.
- `GET /v1/stats` — `OPERATOR_TOKEN` bearer. Device count,
  runs/day, total bytes — the budget-fuse readout. D1 reads only.
- `GET /v1/health` — unauthenticated `{version}`.

**Design deviation (adopted 2026-12-17)**: the 2026-12-15
decision said "presigned R2 URLs"; this design instead streams
images through the Worker via the R2 binding. Same security
posture — the Worker computes the key, the client cannot choose
it, no listing — but no SigV4 crypto in JS, direct size
enforcement, and hash verification before storage. Presigned PUTs
remain the fallback if request volume ever makes pass-through
uncomfortable (it won't at club scale: ~60 requests/day).

## D1 schema

```sql
CREATE TABLE devices (
  device_id   TEXT PRIMARY KEY,   -- hex(sha256(pubkey))[0:32]
  public_key  TEXT NOT NULL,      -- base64 SPKI
  platform    TEXT,
  app_version TEXT,
  first_seen  INTEGER NOT NULL,   -- unix seconds
  last_seen   INTEGER NOT NULL,
  revoked     INTEGER NOT NULL DEFAULT 0,
  deleted_at  INTEGER
);
CREATE TABLE quota_counters (
  device_id TEXT NOT NULL,
  day       TEXT NOT NULL,        -- 'YYYY-MM-DD' UTC
  runs      INTEGER NOT NULL DEFAULT 0,
  bytes     INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (device_id, day)
);
CREATE TABLE meta (               -- single-row budget fuse state
  key   TEXT PRIMARY KEY,
  value INTEGER NOT NULL
);
```

Two writes per run upload (device counter + cumulative bytes) —
~130/day at 50 archers, against 100k/day free.

## R2 layout & lifecycle

```
runs/<deviceId>/<runId>.json     -- label record
imgs/<deviceId>/<runId>.jpg      -- image artifact
```

Two top-level prefixes for one reason: R2 lifecycle rules are
prefix-scoped, and only `imgs/` should expire (12–24 months, open
decision) while `runs/` (KBs of labels) is kept. Deletion wipes
both prefixes for the device; export lists `runs/` and joins
`imgs/` on `(deviceId, runId)`.

Pairing record and image under one `runId` (rather than
content-addressing images by hash) trades cross-run dedup —
already traded away for per-device deletion — for trivially
paired listings. Orphaned records without images (app killed
between the two calls) are still statistically useful; orphaned
images cannot exist (the record is written first).

## The run record (the data contract)

One JSON object per recognition run. **The M0 sidecar is this
exact object** — written locally at end confirmation, uploaded
verbatim later; there is no separate upload format.

Two coordinate frames, both explicit:
- **face-normalized** (`x, y` ∈ face-radius units, spot-local,
  y down — same as the domain model) for candidates and arrows;
- **artifact pixels** for calibration taps and the homography.

All pixel coordinates refer to the uploaded 1024-px artifact, not
the stored photo — the pipeline never sees the original, so the
record must be self-consistent with what it can regenerate. The
homography (artifact px → face) is what lets the training pipeline
re-rectify into the exact `RecognitionImage` frame.

```json
{
  "schemaVersion": 1,
  "runId": "0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0",
  "recordedAt": "2026-12-16T18:03:11Z",
  "deviceId": "9a8b7c6d5e4f3a2b1c0d9e8f7a6b5c4d",
  "appVersion": "0.4.0+42",

  "engine": { "id": "openCv", "paramsVersion": 3 },

  "photo": {
    "contentHash": "sha256 of the stored photo (sidecar key)",
    "width": 2048, "height": 1536,
    "artifactHash": "sha256 of the uploaded jpg",
    "artifactWidth": 1024, "artifactHeight": 768,
    "artifactBytes": 283114
  },

  "calibration": {
    "mode": "automatic",
    "taps": [],
    "homography": [1.02, 0.01, -12.4, -0.02, 0.98, 8.1, 0.0, 0.0, 1.0],
    "autoAttempted": true, "autoFailed": false,
    "failureReason": null, "redone": false
  },

  "candidates": [
    { "x": 0.12, "y": -0.31, "spot": 0, "confidence": 0.91,
      "outcome": "known" },
    { "x": 0.44, "y": 0.02, "spot": 0, "confidence": 0.88,
      "outcome": "untouched" },
    { "x": -0.22, "y": 0.15, "spot": 0, "confidence": 0.74,
      "outcome": "moved", "finalX": -0.24, "finalY": 0.18 },
    { "x": 0.83, "y": -0.9, "spot": 0, "confidence": 0.31,
      "outcome": "dismissed" }
  ],

  "arrows": [
    { "x": 0.44, "y": 0.02, "spot": 0, "value": 9, "isX": false,
      "source": "recognized", "candidateIndex": 1 },
    { "x": -0.24, "y": 0.18, "spot": 0, "value": 7, "isX": false,
      "source": "corrected", "candidateIndex": 2 },
    { "x": 0.05, "y": 0.51, "spot": 0, "value": 5, "isX": false,
      "source": "corrected", "candidateIndex": null }
  ],

  "context": {
    "faceId": "wa-40cm-10zone", "discipline": "indoor",
    "distanceM": 18, "arrowsPerEnd": 6, "lineBreaker": true,
    "sessionId": "…", "endId": "…", "isPractice": false,
    "isNewFace": false, "knownHoleCoverage": 0.33,
    "degradedToManual": false
  }
}
```

**Candidate outcome semantics** (the label taxonomy — this table
is the point of the whole corpus):

| Outcome | Meaning | Training use |
|---|---|---|
| `known` | matched an already-counted hole, left dimmed | true positive (detection) |
| `promoted` | known-hole match promoted to a new arrow | true positive; attribution correction |
| `accepted` | explicitly confirmed as-is | agreement; true positive |
| `untouched` | implicitly accepted at end completion | agreement, weaker signal than `accepted` |
| `moved` | confirmed after repositioning (`finalX/Y` = the correction) | true positive at the final position; the delta is the error signal |
| `missed` | — (not a candidate outcome) | arrows with `candidateIndex: null` |

`dismissed` is ambiguous by design and must be read together with
`knownHoleCoverage`: on a solo face it is a false positive; on a
club-shared face (low coverage) it is usually a real hole that
belongs to someone else — detection ground truth and attribution
are different labels (DATA_SERVICE.md).

Arrows carry `value`/`isX` even though the domain can derive them
because the line-breaker rule makes value session state, not a
pure function of position.

**Versioning**: `schemaVersion` gates the contract; the Worker
accepts the versions it knows and 422s the rest. Additive changes
bump within v1; breaking changes get v2 and a parallel acceptance
window.

## Quotas & the budget fuse

- Per device: 100 runs/day, 50 MB/day (UTC days, matching
  Workers' own reset). Enforced in the same D1 transaction that
  counts the upload. 429 + `Retry-After` to next UTC midnight.
- **Budget fuse**: cumulative stored bytes tracked in `meta`; if
  it exceeds `MAX_TOTAL_BYTES` (default 8 GB — headroom under the
  10 GB free tier), image PUTs return 503 until the operator
  intervenes. This is the "free tier stays free" guarantee: no
  path exists for a leaked token or a rogue client to run up a
  storage bill, because R2 activation requires billing details
  even though club-scale usage bills $0.
- Revocation: `devices.revoked = 1` (kills a device key) and the
  `DISABLED` env kill switch (kills everything).

## Threat model (short form)

- Extractable app token → bounded by device quotas, revocation,
  kill switch, and the fuse; worst case is a full R2 bucket of
  junk within caps, not a bill.
- No image parsing on the Worker — hash, size, and (decided
  2026-12-17) JPEG marker-segment sanitization only, never a
  decode. Artifacts are untrusted data; the M4 export and
  training scripts must treat them as such (parse in sandboxes,
  never execute).
- D1 leak → public keys and counters; no content, no PII.
- Replay → 5-minute timestamp window + idempotent keys.
- R2 listing/arbitrary keys → impossible via the Worker; keys are
  server-derived.

## Testing, CI, deployment

- `@cloudflare/vitest-pool-workers` (workerd + local D1/R2) —
  unit tests per endpoint, plus contract fixtures: sample records
  validated against both the zod schema and the generated JSON
  Schema, including the example above.
- GitHub Actions (free on public repos): run the worker test
  suite on PRs touching `service/`; deploy via `wrangler-action`
  on version tags. Secrets: `APP_TOKEN`, `OPERATOR_TOKEN`.
  Bindings: `DB` (D1), `BUCKET` (R2).
- Local dev: `wrangler dev` against local D1/R2, seeded from
  `debug_photos/` fixtures.

## Build order

- **M1** — skeleton: register + runs (JSON only) + D1 migrations
  + bearer auth + quota counters + tests + CI job.
- **M2** — image PUT with hash verification; app-side consent
  setting and the upload queue (sidecars are the queue).
- **M3** — delete-my-data, R2 lifecycle rules, revocation list,
  budget fuse, `/v1/stats`.

## Open questions

- Ed25519 availability in workerd WebCrypto (verify at M1;
  HMAC fallback specified above).
- Consent wording — gates M2 (already open in DATA_SERVICE.md).
- Retention: 12 vs 24 months for `imgs/`.
- Dart-side schema handling: hand-written classes + fixture
  round-trip tests against `run-record.v1.json` (probably), vs
  codegen from JSON Schema.
- Recording the presigned-URL → binding-stream refinement in
  DESIGN.md "Decided" once M2 proves it.
