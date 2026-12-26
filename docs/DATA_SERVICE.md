# Data service — the recognition data flywheel

The service that collects recognition telemetry (the app's
agreement/disagreement with its own on-device proposals) and the
dev-time pipeline that periodically refines the models/techniques
for the two on-device tasks: **A** hole detection, **B** alignment.
This is both the service design (principles, contract, Worker
spec) and its milestone list — milestone status flips here and
nowhere else. Companion to [ROADMAP.md](ROADMAP.md) (Track C) and
[DESIGN.md](DESIGN.md) "Decided"; the training contingency is
[TRAINING.md](TRAINING.md), whose "The pipeline the tasks live in"
section describes the end-to-end flow — app stages through corpus
to the returned engine. Provider free tiers verified
2026-12-16.

## Principles

- **Both tasks stay on-device.** Hole detection and alignment never
  run in the cloud; production inference is local (classical engines
  now, learned engines bundled as TFLite later). The service collects
  *labels*, not inference work.
- **The service is thin and event-driven.** A Cloudflare Worker
  (edge, ~ms per request) + R2 (objects) + D1 (registry/counters).
  No persistent compute, no queue. The periodic refinement is a
  dev-time batch pipeline (export → train → eval → release), not a
  live service — nothing runs between uploads. The Worker is
  stateless between requests: endpoints register a device, accept
  run records + image artifacts, delete a device's data, serve
  stats. Nothing else — no model distribution (GitHub Releases),
  no sync, no inference. Native clients only → no CORS, no HTML,
  no cookies. JSON in, JSON out, raw bytes for images.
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

The official instance (**#53, decided 2026-12-18**):
`https://archery-scorer-collect.stefanob.workers.dev` — the
workers.dev subdomain, not a custom domain. Free, zero extra
moving parts (routing default-on, TLS automatic), rename-stable
while script and account subdomain stay put; the custom domain's
exit optionality was weighed and deferred, not rejected — a domain
can layer on later while the workers.dev route keeps answering,
so outstanding QRs never strand. ~~The URL is the app's built-in
default~~ (**fell 2026-12-21**: the app carries no built-in
endpoint — the QR delivers the URL, making the handoff the
invitation; the operator's scripts still default to this
instance). `GET /v1/health`
answered 200 at it on 2026-12-18.

## What is collected: the run record

One JSON object per recognition run (an engine executing on one
photo). **The M0 sidecar is this exact object** — written locally
at end confirmation (PhotoStore sidecar, JSON keyed by the photo's
content hash, appended when the same photo is re-run), uploaded
verbatim later for opted-in devices; there is no separate upload
format.

The **consent receipt** (`consent: {version, consentedAt}`) is
required on ingress (#44, #43's decision): the consent text's
material version and the timestamp of the consent act, filled by
the upload queue at upload time — the legally relevant moment for
the transfer — riding inside the signed body, so the stored record
itself is the controller's proof (GDPR art. 7(1)). The queue-local
markers (uploaded-at, attempts, backoff-not-before) never leave
the device: the queue builds the upload copy without them so
retries are byte-identical and idempotency holds.

Two coordinate frames, both explicit:
- **face-normalized** (`x, y` ∈ face-radius units, spot-local,
  y down — same as the domain model) for candidates and arrows;
- **artifact pixels** for calibration taps and the homography.

All pixel coordinates refer to the uploaded 1024-px artifact, not
the stored photo — the pipeline never sees the original, so the
record must be self-consistent with what it can regenerate. The
homography (artifact px → face) is what lets the training pipeline
re-rectify into the exact `RecognitionImage` frame.

The calibration block carries two optional provenance fields:
`estimator` names which auto-calibration chain stage produced the
transform (the field stats that decide the chain order — a
documented open set, so a newer stage never rejects), and
`spotProvenance` marks per spot how a sheet fit obtained it —
`'derived'` being the load-bearing value: derived placements are
geometry-extrapolated, never seen, so the label gate rejects them
as pseudo-labels.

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
    "failureReason": null, "redone": false,
    "estimator": "rimContour",
    "spotProvenance": ["seenRefined", "seen", "derived"]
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

  "layoutChecks": [
    { "spot": 0, "verdict": "pass",
      "reason": "all 4 boundaries within tolerance",
      "unclassifiableShare": 0.02,
      "measured": { "R": 0.2, "B": 0.4, "K": 0.6, "W": 0.8 } }
  ],

  "selection": {
    "candidates": [
      { "x": 250.5, "y": 329.25, "radius": 163.4,
        "source": "rimContour", "typeScore": 0.0 },
      { "x": 924.0, "y": 399.5, "radius": 75.0,
        "source": "rimContour", "typeScore": 1.0 }
    ],
    "winner": 1, "margin": 1.0,
    "ambiguous": false, "relaxed": false
  },

  "context": {
    "faceId": "wa-40cm-10zone", "discipline": "indoor",
    "distanceM": 18, "arrowsPerEnd": 6, "lineBreaker": true,
    "sessionId": "…", "endId": "…", "isPractice": false,
    "isNewFace": false, "knownHoleCoverage": 0.33,
    "degradedToManual": false
  },

  "consent": { "version": 1, "consentedAt": "2026-12-16T18:00:00Z" }
}
```

`context.arrowsPerEnd` is the session's configured end size;
free-practice sessions in the unlimited setting (#106 — ends
declared by press, not count) record `null` there, a chosen
count records the count. Pre-#106 records always carry a number.
The Worker schema accepts null or absent (#119), and the Dart
upload copy omits the key when null, so free-practice records are
valid wire records rather than 422s.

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
`knownHoleCoverage` (below): on a solo face it is a false positive;
on a club-shared face (low coverage) it is usually a real hole that
belongs to someone else — detection ground truth and attribution
are different labels.

Arrows carry `value`/`isX` even though the domain can derive them
because the line-breaker rule makes value session state, not a
pure function of position.

**Layout-check telemetry** (#63, additive within v1):
`layoutChecks` carries the post-rectification layout check's
per-spot verdicts — `pass` / `mismatch` / `cantVerify` / `skipped`
(`skipped` = the check stepping aside for non-metric color
families), the reason, the unclassifiable share (the
field-dimness proxy), and `measured`: the zone colors' boundary
positions in face radii, the quantitative payload the selection
scorer and the perspective refinement consume
(docs/TRAINING.md, "The measurement layer"). Absent on records
written before the field and on runs that produced no checks.

**Target-selection telemetry** (#63, additive within v1):
`selection` carries the crowded-photo selection — the scored
candidate pool (`x`, `y`, `radius`, `source`, `typeScore` per
candidate; one candidate per target region, capped at the scored
head), the `winner` (-1 when `relaxed`: no survivor, the chain ran
frame-wide exactly as without the seam), the `margin` to the
runner-up (same-tier pairs read 0 — that is the `ambiguous` case,
the one-tap question's trigger), the user's `userPick` when the
question fired and was answered, and whether the seam relaxed.
Two strategic uses: the relax rate paces the formal restructuring
(the chain's stages consuming the selection as region-refiners),
and the pool is the interface task B's learned detector drops
into later. Absent on manual calibrations, multi-spot faces, and
records written before the field.

**Versioning**: `schemaVersion` gates the contract; the Worker
accepts the versions it knows and 422s the rest. Additive changes
bump within v1; breaking changes get v2 and a parallel acceptance
window. The contract is single-sourced: the zod schema in
`service/worker/src/record.ts` is canonical,
`zod-to-json-schema` emits `service/schema/run-record.v1.json`, and
the Dart side (M0) plus the training pipeline (M4) consume that
JSON Schema — fixture round-trip tests keep the three honest.

**Known-hole coverage** — the fraction of candidates matching the
known-hole set that hole subtraction already computes. High
coverage → clean training data (every visible hole is labeled from
local history). Low coverage → club-shared faces: other archers'
holes are visible but unlabeled. Detection ground truth and
attribution are different labels; low-coverage runs go to assisted
labeling or eval-only, never raw into training.

## Consent & privacy

- Opt-in setting, off by default; the consent text names private
  training and evaluation only — no public dataset publication.
  The v3 wording (2026-12-25, #142) supersedes the operator's
  2026-12-18 text (#43). All non-English locales fall back to the
  English consent until a native review lands; an unreviewed
  translation of a binding consent statement is a compliance risk,
  not a convenience (#51/#58). Material changes bump
  `AppSettings.consentTextVersion` and re-prompt.
- Photos already lose EXIF at capture; the telemetry artifact is a
  1024-px re-encode, and the server strips EXIF/XMP markers again
  before storage (see Endpoints).
- The corpus is processed only by the operator — R2 plus the
  developer's machine. Training never sends user photos to a third
  party; this is why training is local, not on a hosted GPU service.
- Consent is tracked by receipt, not by a third party: the app
  records the text version and timestamp at agree-time, and signed
  uploads carry them — the D1 row / run-record envelope is the
  controller's proof (DESIGN.md "Decided", 2026-12-18).
- Everything a device uploads lives under server-derived prefixes
  (`runs/<deviceId>/…`, `quarantine/<deviceId>/…`,
  `corpus/<deviceId>/…`, and legacy `imgs/<deviceId>/…`): deletion
  is a signed request that wipes every one of them plus the review
  audit — no email, no account, GDPR-friendly by construction.
- Lifecycle rules expire unreviewed quarantine artifacts after
  30 days and approved corpus artifacts after 90 days (the
  original 2026-12-18 rule, now on `corpus/`); label JSON (KBs) is
  kept.
- No public dataset: contributed images and records stay in the
  operator-controlled private corpus for training and evaluation;
  local export is a training operation, not a publication pipeline.
- No raw IP addresses are stored; the service keeps only day-scoped
  HMAC pseudonyms keyed by the operator secret for abuse limiting.
  A D1-only reader cannot enumerate the IPv4 space without that key.
- **Self-hosters are their own controller.** The Worker being
  in-repo is what makes a club-hosted collection service possible
  — and whoever runs one becomes the data controller for
  everything landing on it, with their own obligations. The
  machinery is all in the box: the per-endpoint contact URL
  (`GET /v1/operator`), their own enrollment codes and approvals
  (the admin surface), and the signed delete requests that arrive
  at their endpoint and must be honored. Operating it is the
  self-hoster's responsibility; the official operator's coverage
  ends at the official instance.

## Auth model (two layers)

1. **App bearer token** — `Authorization: Bearer`, value is the
   Worker secret `APP_TOKEN`, baked per release, rotatable
   (secret + app update). The coarse gate, as decided 2026-12-15.

   **Rotation (#54, 2026-12-18).** Release builds carry the token
   via `--dart-define=UPSHOT_APP_TOKEN` from the release
   workflow's secret; dev builds keep the manual field; a missing
   secret fails the release workflow loudly, never ships a
   silent 401-everywhere build. The Worker accepts
   `APP_TOKEN_PREVIOUS` alongside `APP_TOKEN` — the rotation
   window: app versions baked with the previous generation keep
   passing until the fleet updates. The set is bounded at two by
   procedure (the next rotation's PREVIOUS replaces this one), so
   generations fall out; versions don't accumulate. The rotation
   procedure: set `APP_TOKEN_PREVIOUS` = the old value, set
   `APP_TOKEN` = the new, deploy, tag the release carrying it.
   An urgent leak rotation may skip the window (don't set
   PREVIOUS) — the quota fuses bound the damage of a leaked token
   in the meantime. The app surfaces a dead generation as "this
   app version is too old — update it", not a generic failure.

   **Secret distinctness and entropy (#119).** `OPERATOR_TOKEN`
   must be at least 32 characters and must not equal `APP_TOKEN`
   or `APP_TOKEN_PREVIOUS`; the Worker answers
   `503 secrets_misconfigured` otherwise. The app token is
   extractable, so reusing it as the operator token would hand
   every app user the operator role. Generate independent values
   (`openssl rand -base64 32` produces 44 characters) and keep
   them in the operator's password manager.

   **Designed, trigger-gated (not built):** a signature-
   authenticated token refresh — an endpoint exempt from the
   bearer gate that hands the current token to any valid enrolled
   device signature, making rotations invisible to enrolled
   devices (they keep their delete-my-data path too). Sound — the
   keypair is a strictly stronger credential than the bearer it
   would replace — but new protocol surface; build on the trigger:
   the first rotation that actually strands enrolled devices.
   **Rejected:** forced updates — a remote minimum-version check
   has the same retroactivity problem as any remote mechanism
   (shipped builds without it don't check), and the release
   channel's update path plus the explicit 401 message covers the
   practical need at club scale; the Worker's `DISABLED` fuse remains the
   force-everything-off lever.
2. **Device keypair** — Ed25519, generated on device at opt-in
   (stored in `flutter_secure_storage`). `deviceId` =
   `hex(sha256(publicKey))[0:32]`. Every `/v1/runs` and `/v1/data`
   request carries `X-Device-Id`, `X-Timestamp`
   (ISO 8601; reject skew > 5 min), and `X-Signature` =
   Ed25519 over `method + path + sha256(body) + timestamp`.
   The Worker looks the public key up in D1 and verifies.
   Asymmetric on purpose: a D1 leak exposes public keys only —
   devices cannot be impersonated. (WebCrypto Ed25519 in workerd
   verified working; Dart side: `package:cryptography`, pure Dart
   is fine at this volume.)

Bearer-only registration was **superseded 2026-12-17**
(pre-deployment security review): it admits unlimited synthetic
devices, each with its own daily quota, so a token holder can trip
the budget fuse — an availability DoS of junk-within-caps. The
design that replaced it is the enrollment procedure below — its
worker half landed 2026-12-18 (two-door register, status polling,
admin surface); the app-side enrollment UX is what still gates
real traffic.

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
transport: the app reads them from a QR (#35) or types them.

**QR payload** (2026-12-18, #52 — supersedes the no-URL decision
above and #35's "code string only"): the QR carries a versioned
JSON envelope `{"v":1,"code":"…","url":"https://…"}` — the scan is
the full bootstrap, endpoint + code, nothing typed. Bare codes
and typed codes remain accepted. The endpoint is public
information; the APP_TOKEN never rides a QR (release-baked or
dev-pasted — a long-lived token in a distributable QR is a leak by
construction; a codec test pins its absence). Trust: the target
domain is shown at enrollment and any non-official domain is
confirmed once before anything is consumed — a swapped QR would
otherwise point the device's contributions at an attacker's
endpoint, and the APP_TOKEN does not defend (the fake endpoint
simply receives). In-person handoff at club scale is the same
hostile-but-acceptable channel call as admin-token distribution.
**Every** QR endpoint is confirmed once (2026-12-21, the #53
default's fall): with no blessed domain there is no domain that
skips the dialog. Endpoint resolution: the QR's endpoint, else
the stored manual/dev override (the admin screen's field) —
**no built-in default** (2026-12-21, superseding #53's): the URL
reaches a device through the QR — the QR is the invitation — and
a device that received neither has nowhere to send and sends
nothing (the upload pass is a no-op, the doors explain). The
official instance's URL still exists and still names itself in
operator-minted QRs; what fell is only its bake into the app.
Minting composes the envelope at mint time from
{code, the endpoint the mint ran against} — a code minted on
service A does not exist on service B, so the QR must keep naming
A. The self-hosting UX this enables (a club's QR pointing at
their worker) stays noted under "Open decisions".

### Caps

- Per-IP daily attempts (~50 since 2026-12-19, was ~20), keyed on
  `HMAC-SHA256(OPERATOR_TOKEN, '<UTC day>:<CF-Connecting-IP>')` — no
  raw IPs stored, no cross-day linkability, and a D1-only reader
  cannot enumerate the IPv4 space without the operator secret. The
  app token must not key this because it is extractable. Rotating
  the operator token re-keys the buckets and effectively resets the
  day's counters, which is acceptable for a rate limit. Bounds code
  brute-force and codeless pending-request flooding alike; a redeemed
  enrollment code refunds its attempt (2026-12-19 review, W2: an
  authorization is not a flood — a shared-IP club enrollment evening
  must not lock out at the cap).
- Global 100 successful enrollments (approvals) per day, a
  guarded meta counter — the fuse pattern.
- Pending rows expire and are lazily purged; failed attempts
  write nothing.

### The pending request's contact path (2026-12-20; official
### channel dropped 2026-12-21)

The request door's missing half: someone who randomly installs
the app, opts in, and submits keylessly has no way to know a
human must notice. `GET /v1/operator` serves an optional,
operator-chosen contact URL (`OPERATOR_CONTACT_URL` var), and
the app's pending state shows a contact button only when one is
configured — fetched against the endpoint the request went to,
only after the request exists; the launcher takes http(s) only.

**The official instance serves none** (2026-12-21): every
candidate channel loses to the consent text — "no account, email
address or name … nothing else leaves your phone". Public
issues publish a GitHub-identity ↔ participation link; email
publishes the operator's address and the contributor's to the
operator; a "tell us who you are" note rides the signed request
as identity data the consent says is never collected. The
approval decision never needed identity anyway: the enrollment
gate bounds sybil-flooding (the caps), not persons, and the
pending row's platform/appVersion/date is the whole context the
judgment uses. So the pending state sets an expectation instead
— reviewed by hand, nothing personal collected or needed, the
device ID the only thing the operator sees — and the in-person
club channel remains the design's blessed path. Self-hosters who
want a channel may set the var; the mechanism stays. Considered
and dropped: the service notifying the operator (webhook/email)
— infrastructure and a PII surface the club scale does not need;
the operator-side answer is discovery (the admin list, with a
pending-count readout on the admin surface), not a contributor
channel.

### Admins (the operator surface)

`admins` holds two principal kinds, both revocable, both bounded
to codes and pending enrollments — no user-data read, no deletion:

- **Token admins** — a per-admin token, issued once, hashed at
  rest. Distribution is personal (email, WhatsApp, in person);
  the channel is treated as hostile-but-acceptable because the
  token is revocable and low-blast-radius.
- **Promoted devices** — an existing admin promotes a registered
  device by deviceId; the device's own Ed25519 signature plus a
  promotion secret minted at promotion then authorize admin calls.
  Two factors since 2026-12-21 (a report that evening: the
  promoted phone showed the admin tile but could act only with a
  pasted operator token — the app never wired the signature door):
  the keypair proves the device, the secret the operator's grant.
  A misdirected promotion row is inert until the handoff
  completes, and the enrollment keypair — which also signs run
  uploads — alone is no longer an admin credential. This
  consciously amended the earlier "no secret ever transits any
  channel" posture: the secret transits once, typed into the
  admin screen's field (never a QR, for the same reason the
  APP_TOKEN never rides one). The signature is verified before
  the secret compare, so the second factor adds no brute-force
  oracle. Rows promoted before the column carry a NULL hash and
  stay signature-only until the operator re-promotes; revoking
  the device kills its admin rights through the one existing
  mechanism, and rotating a secret is revoke-admin + re-promote.

Admin endpoints accept either credential. The `OPERATOR_TOKEN`
secret bootstraps the first admin and stays the stats credential.
**Admin credential management is operator-only** (#119):
`POST`/`GET /v1/admin/admins` and
`DELETE /v1/admin/admins/{adminId}` require the operator token;
token admins and promoted devices get 403. A token/promoted admin
must not be able to mint a bearer that outlives its own revocation
or bypasses the promotion second factor. `admins.created_by` and
`revoked_by` attribute each credential (`operator` or
`admin:<id>`); rows predating the columns stay NULL rather than
being attributed to the wrong actor.
App side: the admin section (code generation + QR display,
pending approvals, promotion) landed 2026-12-18. Its settings
entry shows only on devices the service itself verifies as
admins (#49): `GET /v1/admin/me` against the stored token or the
device's signature plus stored promotion secret — no credentials
means no entry and no request, last-known state persists across
an offline cold start, and a 401 re-hides. The screen's actions
speak both doors (2026-12-21): the typed token when present (the
gate's precedence), else the signature plus the secret. Reach-
ability, not a boundary: the Worker's own auth was always the
gate; this replaces #46's developer-mode placement for the
entry, and #50 then took the consent half first-class —
dissolving that section — until 2026-12-20 re-gated the
consent/enrollment section behind developer mode (placement
only, both directions; stored consent untouched).

Operator utilities (2026-12-20): `service/worker`'s
`npm run promote -- <deviceId> [--endpoint <url>]` wraps the
bootstrap promote — the OPERATOR_TOKEN from the environment (the
production secret) or the local `.dev.vars` (warned when aimed at
a non-local endpoint). The single POST is promote-and-mint
(2026-12-21): 201 promotes, 200 upgrades a secretless legacy row
in place, and 409 reports a device that already holds a secret —
one row per device by construction, rotation stays revoke-admin +
re-promote, and the minted secret prints exactly once for the
typed handoff. `npm run enroll-qr -- [count] [--endpoint <url>]
[--ttl <s>] [--png <dir>]` mints codes and renders their QRs —
the same mint + v1-envelope composition the app's admin screen
performs, runnable from a laptop (terminal render, plus
printable PNGs with `--png`); the shared script plumbing lives in
`scripts/shared.ts`. The approval workflow (2026-12-21):
`npm run pending` lists the codeless door's queue (id prefix,
platform, app version, age, expiry), and `npm run approve|reject
-- <deviceId or unique prefix>` decides — the prefix resolves
against the pending list, so 8 chars suffice and an ambiguous
prefix refuses with its candidates. The app stays thin by
decision: `/v1/admin/me` carries `pendingEnrollments`, the
settings admin tile shows the number, the list and the decision
live here.

The one-command surface (#120, 2026-12-25): `npm run admin --
<command>` dispatches every operator command — `pending`,
`approve`, `reject`, `promote`, `purge-enrollments`, `enroll-qr`,
`review`, `export`, `recompute-fuse` — plus `status` and `verify`; the standalone
npm aliases remain as
shortcuts to the same implementations. `status` is the one-glance
view: pending enrollments, the exportable corpus, what a previous
export's manifest is missing (`--out <dir>`), the budget fuse, and
the export cadence — how many `corpus/` images expire records-only
if no export runs by a date (`--by YYYY-MM-DD`, or `Nd`).
`verify --out <dir>` re-checks a local corpus against its manifest with no
service and no credential: it re-hashes every record and image,
re-runs the join, and recomputes each run's status from
`src/export-verify.ts`, the same module the worker suite executes.
The CLI is a trust boundary (#119): `shared.ts` refuses cleartext
http to any non-loopback endpoint before reading the credential;
server-supplied deviceIds, runIds, and enrollment codes are
shape-validated before they reach local paths or request paths;
output trees are created 0700/0600 with symlink components refused
below the output root; and untrusted fields are stripped of control
characters before terminal output.

**Deferred with trigger** (2026-12-18): passkeys and club-level
permissions — revisit at genuine multi-admin scale. Passkeys
force RP-ID domain binding (which breaks on any platform move —
the exit-optionality priority) and still need a token bootstrap;
the token + promotion model upgrade-paths to them with no
throwaway work.

## Endpoints

- `POST /v1/register` — bearer auth. Body:
  `{deviceId, publicKey (base64 SPKI), platform, appVersion,
  enrollmentCode?}`. Two doors: with a valid single-use code the
  enrollment is born approved and the devices row is upserted
  (204, the receipt); without a code the enrollment is born
  pending (202 `{status:'pending'}`). A live device re-registers
  idempotently without a code (identity is the keypair); a dead
  identity (revoked/deleted) is refused in every path — sticky
  deletion. Typed codes normalize (case, Crockford illegible
  letters, separators); every attempt counts against the per-IP
  daily cap — except a redeemed code, which refunds its attempt.
  The request door also has a global ceiling: past 500 pending
  rows it answers 429 until the operator decides or runs
  `purge-enrollments`. Malformed base64 `publicKey` is a 422, not
  an unhandled 500 (#119).
- `GET /v1/enrollment/status` — bearer auth + the pending key's
  Ed25519 signature (the same header scheme as `/v1/runs`, verified
  against `enrollments`): the request door's polling endpoint. The
  reported status is the effective device state: `revoked` or
  `deleted` when the devices row says so, even though the
  enrollment row stays `approved` (#119).
- `POST /v1/runs` — bearer + device signature. Body: the run
  record (above), ≤ 64 KB. Worker: validate against the zod
  schema (~sub-ms), check revoked flag, check+increment quotas,
  write the record to R2, return `201 {runId}`. Retries with the
  same `runId` overwrite the same key — idempotent by construction.
- `PUT /v1/runs/{runId}/image` — bearer + device signature, raw
  body. Worker: enforce ≤ 512 KB, buffer (trivial at this size),
  verify `sha256(body)` equals the record's `photo.artifactHash`
  (reject otherwise — end-to-end integrity), sanitize, and store
  into `quarantine/` via the R2 binding. 201. The artifact is not
  corpus: only the operator review path can promote it into
  `corpus/`, and export reads only that prefix (#122). When
  `IMAGE_UPLOADS_DISABLED` is `true`/`1`, this endpoint answers
  `503 image_uploads_disabled` before reading the body; records,
  review, export, deletion, and health stay available (#123).
  Sanitization
  (2026-12-18) is a byte-level marker walk dropping APP1
  (EXIF/XMP — the GPS carriers) and COM, keeping APP0/APP2 and all
  structure verbatim; unparseable bytes are 422 — out of contract,
  and a loud canary if the app's encoder ever regresses. The
  artifactHash binds the *received* bytes, and the strip is a no-op
  for app-re-encoded artifacts, so stored === artifactHash for
  every legit client. Quota and the fuse count the sanitized
  length; customMetadata keeps the received-bytes hash plus
  `stripped: 'true'` when bytes changed. M4's export verifies
  approved objects against the customMetadata hash and must expect
  stored ≠ artifactHash only for stripped objects.
- `DELETE /v1/data` — bearer + device signature (the strong
  proof-of-key request; this is the GDPR right). Wipes
  `runs/<deviceId>/`, `quarantine/<deviceId>/`,
  `corpus/<deviceId>/`, and legacy `imgs/<deviceId>/`, deletes the
  device's `image_reviews` audit rows, and stamps
  `devices.deleted_at`. 200 `{objectsDeleted}`.
- `GET /v1/stats` — `OPERATOR_TOKEN` bearer (operator-only; token
  admins and promoted devices get 403). Device count, today's
  runs/bytes, and the budget-fuse readout — `chargedBytes` (the
  lifetime-style counter, not live bucket occupancy), `maxBytes`,
  `remainingBytes` — plus the kill-switch states. D1 reads only.
  Implemented for #120's `status` command; the route was documented
  before it existed (#119 SEC-119-27).
- `POST /v1/admin/fuse/recompute` — `OPERATOR_TOKEN` bearer
  (operator-only; token admins and promoted devices get 403).
  Rebases the lifetime counter to actual R2 occupancy after
  deletes/expiry and returns `{previousChargedBytes, occupancyBytes,
  chargedBytes}`. The update is an atomic delta, so upload
  increments that land during the bucket listing are preserved; a
  short-lived D1 lock serializes recomputes. Audited as
  `fuse.recompute`; a concurrent recompute gets 409.
- `GET /v1/health` — unauthenticated `{version}`.
- `GET /v1/operator` — unauthenticated `{contactUrl}` (the
  `OPERATOR_CONTACT_URL` var, null when unset): where a waiting
  contributor reaches this instance's operator — the pending
  request's contact path. Static public config, so it rides
  before the kill switch and the secrets check like health does:
  no secret, no PII, and it is exactly the "how do I reach a
  human" escape hatch when the rest is unreachable. The app
  fetches it only once a request sits pending; a self-hoster
  points it at their own channel.
- The admin surface (`/v1/admin/*`; worker half landed 2026-12-18),
  authed by `OPERATOR_TOKEN`, a token admin, or a promoted device's
  Ed25519 signature plus its promotion secret (the `X-Admin-Secret`
  header, checked only after the signature verifies — rows with a
  NULL secret hash, promoted before 2026-12-21, stay
  signature-only): `POST /v1/admin/codes` (count + TTL → the
  codes, visible exactly once), `GET /v1/admin/codes` (hashes and
  status, never the codes), `DELETE /v1/admin/codes/{codeHash}`
  (unused codes only); `GET /v1/admin/enrollments?status=…` and
  `POST /v1/admin/enrollments/{deviceId}/approve|reject`
  (rejecting an approved/expired row returns 409 `already_decided`;
  re-rejecting a rejected row stays idempotent, #119);
  `POST /v1/admin/enrollments/purge` (operator-only: deletes
  expired pending rows, decided rows past 30 days, and rate
  counters past 7 days; audited);
  `POST /v1/admin/admins` (token, or promote-and-mint for a
  device: 201 `{adminId, secret}` fresh, 200 upgrading a secretless
  legacy row, 409 when a secret already holds; **operator-only**,
  #119), `GET /v1/admin/admins` and
  `DELETE /v1/admin/admins/{adminId}` (also **operator-only**);
  `GET /v1/admin/me` (#49 — the actor echo
  `{kind:'operator'|'admin', adminId?, deviceId?,
  pendingEnrollments}`: which credential opened the door, plus the
  pending-request count the thin app shows on its settings tile
  (2026-12-21, mirroring the pending list's filter); the app's
  verified-admin gate polls it, a 401 is the hidden answer);
  `POST /v1/admin/devices/{deviceId}/revoke` (#41 — the one device
  mutation, the kill switch, with an audit trail: revoked_at +
  revoked_by); the export triple (#108, 2026-12-23, read-only,
  **operator-only** — the corpus is every device's photos and
  records, a broader read than the enrollment-bounded admin remit,
  so token admins and promoted devices get 403):
  `GET /v1/admin/export/list?store=runs|corpus` (the paginated
  index — R2's listing carries no customMetadata; `imgs` remains a
  compatibility alias for `corpus`), `GET
  /v1/admin/export/head?key=…` (per-object metadata: the sha256 and
  the stripped flag), `GET /v1/admin/export/object?key=…` (the
  bytes, metadata as headers). Keys are shape-validated against
  `runs/` records and `corpus/` images — quarantine and legacy
  `imgs/` objects are unreachable through export, and the client
  cannot name an arbitrary bucket key. The operator CLI consumes
  the triple: `npm run export -- --out <dir>` builds the verified
  local corpus (TRAINING.md "Data" documents the layout). `npm run
  admin -- status` reads the same index for the export-cadence
  view, and `npm run admin -- verify --out <dir>` re-checks the
  local corpus against its manifest offline. Every list/head/object
  read appends to `admin_audit` (actor, action, key, timestamp), so
  a corpus pull is reconstructable after the fact (#119). Plane
  note: bulk egress through the Worker is the M4 shape — one
  credential, the tested contract; storage-direct export (R2's S3
  API, a dashboard-minted read-scoped key) is the documented
  escalation when the corpus outgrows it — the verification core
  is transport-agnostic by design.
- The image-review surface (#122, **operator-only**, like export):
  `GET /v1/admin/review/list?source=quarantine|legacy` (the pending
  queue; `legacy` exposes pre-quarantine `imgs/` objects for
  review), `GET /v1/admin/review/object?key=…` (the bytes to
  inspect), `POST /v1/admin/review/approve` and
  `POST /v1/admin/review/reject` (`{key, reason?}`), and
  `GET /v1/admin/review/history?deviceId=&runId=` (the decision
  audit). Approval re-verifies the artifact hash against the run
  record, copies the exact bytes into `corpus/`, and deletes the
  source; rejection deletes the source; rejecting a `corpus/` key
  is the takedown path. Decisions append to `image_reviews` with
  actor, timestamp, source, and optional reason — no image-derived
  personal data. Reads (list/object/history) also append to
  `admin_audit` (#119). Legacy approval sanitizes JPEG metadata
  before the bytes become corpus, and a rejection whose source
  metadata hash disagrees with the record returns 409 and leaves
  the artifact in place (#119). The operator CLI is
  `npm run review -- list`,
  `pull --out <dir>`, `approve --key …`, `reject --key …`, and
  `history`.
- `DELETE /v1/admin/devices/{deviceId}/data` (#123,
  **operator-only**): the incident purge. The same complete wipe as
  the device-signed `DELETE /v1/data` — every R2 prefix plus the
  `image_reviews` rows — without the device signature, for abuse
  response. Revocation is a separate explicit step; purge does not
  stamp `deleted_at`. The CLI is `npm run review -- purge --device
  <id> --yes` (`--yes` is required). A `device.purge` tombstone is
  written to `admin_audit` before the wipe and a completion row
  after; both survive the purge and later user erasure, unlike
  `image_reviews` (#119).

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
CREATE TABLE image_reviews (      -- operator corpus-admission audit (#122)
  id              INTEGER PRIMARY KEY AUTOINCREMENT,
  device_id       TEXT NOT NULL,
  run_id          TEXT NOT NULL,
  artifact_sha256 TEXT NOT NULL,
  source          TEXT NOT NULL,  -- quarantine | legacy | corpus
  decision        TEXT NOT NULL,  -- approved | rejected
  decided_at      INTEGER NOT NULL,
  decided_by      TEXT NOT NULL,  -- operator
  reason          TEXT
);
CREATE TABLE admin_audit (        -- admin/data-plane trail (#119)
  id         INTEGER PRIMARY KEY AUTOINCREMENT,
  actor      TEXT NOT NULL,       -- operator | admin:<id>
  action     TEXT NOT NULL,       -- export.list/head/object,
                                  -- review.list/object/history,
                                  -- device.purge
  target     TEXT,                -- key, store, source, or deviceId
  detail     TEXT,                -- JSON metadata, no image data
  created_at INTEGER NOT NULL     -- unix seconds
);
```

Two writes per run upload (device counter + cumulative bytes) —
~130/day at 50 archers, against 100k/day free.

## R2 layout & lifecycle

```
runs/<deviceId>/<runId>.json       -- label record
quarantine/<deviceId>/<runId>.jpg  -- uploaded, awaiting operator review
corpus/<deviceId>/<runId>.jpg      -- approved private-training input
imgs/<deviceId>/<runId>.jpg        -- legacy pre-quarantine objects
```

Four prefixes, each with a distinct trust meaning. New uploads
land in `quarantine/`; only the operator review path writes
`corpus/`; export lists `runs/` and joins `corpus/` on
`(deviceId, runId)`, so unreviewed and rejected artifacts cannot
reach training. Legacy `imgs/` objects predate the
quarantine: they are not exported, and the review surface lists
them as `source=legacy` so the existing corpus can be approved
(promoted into `corpus/`) or rejected rather than silently
trusted.

R2 lifecycle rules are prefix-scoped. `quarantine/` expires after
30 days (unreviewed bytes should not linger), `corpus/` after 90
days, and legacy `imgs/` keeps its original 90-day rule; `runs/`
(KBs of labels) is kept. The desired state is checked in as
`service/worker/lifecycle.json` (assert it with `wrangler r2 bucket
lifecycle set … --file lifecycle.json --force` — deploy does not
apply lifecycle rules); note `maxAge` is SECONDS in the raw API —
contract tests pin the durations. Deletion wipes every prefix for
the device plus its `image_reviews` rows. `npm run admin -- status`
turns the `corpus/` upload timestamps into the cadence decision:
it counts the images that expire records-only if no export runs by
a given date (`--by`), and the `--out <dir>` diff counts only what
the local export is missing.

Pairing record and image under one `runId` (rather than
content-addressing images by hash) trades cross-run dedup —
already traded away for per-device deletion — for trivially
paired listings. Orphaned records without images (app killed
between the two calls) are still statistically useful; orphaned
images cannot exist (the record is written first).

## Quotas & the budget fuse

- Per device: 100 runs/day, 50 MB/day (UTC days, matching
  Workers' own reset). Enforced in the same D1 transaction that
  counts the upload. 429 + `Retry-After` to next UTC midnight.
- **Budget fuse**: a lifetime-style accepted-bytes counter tracked
  in `meta`; if
  it exceeds `MAX_TOTAL_BYTES` (default 8 GB — headroom under the
  10 GB free tier), image PUTs return 503 until the operator
  intervenes. This is the "free tier stays free" guarantee: no
  path exists for a leaked token or a rogue client to run up a
  storage bill, because R2 activation requires billing details
  even though club-scale usage bills $0. The counter is not live
  occupancy: deletes and lifecycle expiry do not decrement it.
  `npm run admin -- recompute-fuse` (operator-only, audited) rebases
  it to the bucket's actual bytes when the two drift apart; it
  remains a lifetime-style counter afterwards, so repeat the
  recovery as needed.
- Revocation: `devices.revoked = 1` (kills a device key) and the
  `DISABLED` env kill switch (kills everything).

## Threat model (short form)

- Extractable app token → bounded by device quotas, revocation,
  kill switch, and the fuse; worst case is a full R2 bucket of
  junk within caps, not a bill.
- A malicious or compromised enrolled client can bypass the app
  and submit arbitrary valid JPEGs directly. Client-side screening
  is an accident filter, never a security boundary, and a
  client-asserted "screened" field would be attacker-controlled.
  The corpus boundary is server-side: uploads land in
  `quarantine/`, export reads only `corpus/`, and only an operator
  can promote an artifact after review (#122). Quotas bound volume
  but do not judge content and do not stop the first malicious
  upload.
- No image parsing on the Worker — hash, size, and JPEG
  marker-segment sanitization only, never a decode. Artifacts are
  untrusted data; the review surface, M4 export, and training
  scripts must treat them as such (parse in sandboxes, never
  execute).
- D1 leak → public keys and counters; no content, no raw IP. The
  per-IP rate-limit pseudonyms are HMACs under the operator secret,
  so a D1-only reader cannot enumerate the IPv4 space.
- Replay → device signatures bind method, path, body hash, and a
  ±5-minute timestamp; app-side writes are idempotent (run/image
  keys, delete, single-use codes). **Admin replay is an accepted
  residual**: a captured admin request can be replayed inside that
  window, but TLS is required, the window is short, and admin
  mutations are idempotent or audited. A nonce/replay cache would
  add a D1 write to every admin request for little gain at this
  scale; revisit if admin actions become non-idempotent or
  high-value. Bearer-token admin replay is bounded by token
  secrecy/rotation, not by the signature window.
- Cleartext channel → plain http refused client-side beyond
  loopback hosts (#57); the official endpoint is TLS-by-default
  `workers.dev` anyway, and signatures protect integrity, not
  confidentiality. The operator CLI applies the same rule (#119):
  a non-loopback http endpoint is refused before the credential is
  read.
- R2 listing/arbitrary keys → impossible via the Worker; keys are
  server-derived.
- Body buffering → a Content-Length over the route cap is rejected
  before reading. Chunked or unknown-length bodies are streamed and
  cancelled as soon as they exceed the cap, so the Worker never
  buffers the whole oversized body (#119 residual).
- Incident response (#123): the image-only `IMAGE_UPLOADS_DISABLED`
  switch stops new image bytes without taking down records,
  review, export, or deletion; revocation blocks a device's future
  writes; the operator purge removes its existing bytes and audit
  rows. Revocation alone does not delete data, and purge alone does
  not block re-upload — the runbook does both.
- Audit visibility (#119): export reads, review reads, and operator
  purge append to `admin_audit` (actor, action, target, timestamp).
  The purge tombstone is written before the wipe and survives user
  erasure, unlike `image_reviews`, so a purge is never
  indistinguishable from a device-initiated erasure after the fact.

## On-device upload screening (#121)

The queue screens the exact 1024-px artifact before either the run
record or image upload. The check combines the run's calibration and
layout evidence with an on-device EfficientDet-Lite0 `person`
detector. It is deliberately fail-closed: missing/stale assessments,
detector errors, and ambiguous person scores never upload. The
verdict lives only in the photo's queue-local sidecar
(`RunUploadScreen`); it is not a field in the uploaded record, so a
modified client cannot turn it into an admission credential.

Screening is batched per queue pass: eligible records are assessed
first, verdicts are checkpointed, the model is released, and only
then do passing records upload. The 13.8 MB float32 model is bundled
and loads lazily in a background isolate; inference and image bytes
never leave the device for analysis. Each artifact is assessed once
per screener version, not once per retry.

**Fixture measurement (2026-12-26).** The checked-in integration
fixtures are synthetic target art plus public-domain images; no
private debug photo is used. This is a gate-behavior smoke set, not a
statistical false-accept/reject estimate:

| Fixture | Verdict | Person score |
| --- | --- | --- |
| Synthetic target only | pass | 0.0053 |
| Public-domain portrait | block | 0.9589 |
| Synthetic target + portrait in one image | block | 0.9011 |
| NASA unrelated image, no target evidence | uncertain | 0.0152 |

The person thresholds are **block ≥ 0.50**, **uncertain ≥ 0.05**,
and pass only below 0.05 with valid target evidence. The small set
was chosen to exercise the decision branches; it cannot establish
field rates.

**Blind spots.** EfficientDet's `person` class is a full-person
detector, not a body-part or face detector: a hand/arm at the frame
edge, a heavily occluded bystander, or a very small person may score
below the uncertain floor. A user can also calibrate on a non-target.
The screen is therefore an accident filter only; quarantine and
operator review remain the corpus boundary (#122).

**Non-pass is silent.** A blocked or uncertain photo is not uploaded
and no notice or retake prompt is shown: contributors are doing the
project a favour, and false positives must not create friction. The
photo remains usable for local scoring; the normal share-backlog
cleanup discards its bytes once no live end references it (unless
the developer keep-photos switch is on). #125's recovery UI is
therefore not planned.

## Corpus admission & incident response (#123)

**Admission policy.** The hard requirement is preventing non-target
images from reaching private training or evaluation, not preventing
receipt into quarantine. Every direct upload is untrusted and
lands in `quarantine/`; no unreviewed artifact may enter export or
training. Only an operator promotes an artifact
into `corpus/`, and export reads only that prefix. A client-side
screening verdict is an accident filter, never an admission
credential.

**Image-only brake.** `IMAGE_UPLOADS_DISABLED=true` (or `1`) makes
`PUT /v1/runs/{runId}/image` answer `503 image_uploads_disabled`
while records, review, export, deletion, and health stay available.
It is independent of the whole-service `DISABLED` switch. Set it
without a redeploy:

```
npx wrangler secret put IMAGE_UPLOADS_DISABLED   # value: true
npx wrangler secret delete IMAGE_UPLOADS_DISABLED  # resume
```

**Incident runbook.**

1. **Pause image writes.** Set `IMAGE_UPLOADS_DISABLED`; verify
   `/v1/health` is 200 and an image PUT is 503. Use `DISABLED` as
   well only if the whole service must stop.
2. **Revoke the device.** `POST /v1/admin/devices/{deviceId}/revoke`
   (or the admin surface). This blocks future record and image
   writes; it does not delete existing bytes.
3. **Preserve evidence if needed.** `npm run review -- pull --out
   <dir>` for pending artifacts and `npm run export -- --out <dir>`
   for the approved corpus. Purge is irreversible.
4. **Purge the device's data.** `npm run review -- purge --device
   <id> --yes`, or `DELETE /v1/admin/devices/{deviceId}/data` with
   the operator credential. This wipes `runs/`, `quarantine/`,
   `corpus/`, legacy `imgs/`, and the `image_reviews` rows.
5. **Verify.** All four R2 prefixes list empty for the device,
   `review/history?deviceId=…` is empty, and export contains no
   object for it.
6. **Resume image uploads.** Delete `IMAGE_UPLOADS_DISABLED`.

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
| Model hosting | GitHub Releases | 2 GB/file | MBs of TFLite |
| Pipeline automation | GitHub Actions | free on public repos | training export, TFLite export, eval smoke |

Escape hatch, not in the default path: Kaggle's free GPU (~30
GPU-h/week, T4×2/P100) if the model or input resolution scales past
laptop territory (RF-DETR-class models, imgsz 1280+ for small holes)
or a contributor without a capable machine wants to reproduce
training.

## Periodic refinement (dev-time, human-in-the-loop)

Trigger: the corpus grows by a few hundred interesting runs, or the
in-the-wild correction rate (per-engine accuracy stats) drifts up,
or a quarter passes — whichever comes first.

1. `tool/` export: R2 → local dataset (YOLO format); regenerate
   rectified crops via the recorded homographies.
2. Train locally: YOLO11n for task A (native TFLite export) on
   the dev laptop — pinned environment (`uv` lock or Dockerfile) in
   the repo so any contributor can reproduce it; Kaggle only via
   the escape hatch above.
3. Eval: held-out corrections for A; the accumulated calibration
   taps are the eval set for B — and for any classical calibration
   change, since task B prefers the second-ring homography first;
   a learned keypoint detector is the fallback if contour
   extraction keeps failing on glare/blur.
4. Gate: a model ships only if it beats the incumbent on the
   held-out set. No auto-deploy — weights attach to a GitHub
   Release and reach devices with an app update.

The learned engines themselves are app-side work (ROADMAP Track C,
trigger-gated; TRAINING.md), not service work.

## Repo layout, testing, CI, deployment

```
service/
  worker/
    wrangler.toml            # bindings: DB (D1), BUCKET (R2)
    src/
      index.ts               # router
      auth.ts                # bearer + Ed25519 verification
      register.ts            # POST /v1/register
      runs.ts                # POST /v1/runs, PUT image (quarantine)
      review.ts              # operator review: quarantine -> corpus
      export.ts              # operator-only corpus export endpoints
      delete.ts              # DELETE /v1/data + operator incident purge
      quotas.ts              # D1 counters + budget fuse
      record.ts              # zod schema for the run record
    migrations/*.sql         # wrangler d1 migrations
    test/*.test.ts           # @cloudflare/vitest-pool-workers
    scripts/                 # operator utilities: admin.ts (the
                             # one-command dispatcher) + shared.ts
                             # and the per-command implementations
                             # (pending/decide/promote/enroll-qr/
                             # export/review/status/verify/
                             # recompute-fuse)
  schema/
    run-record.v1.json       # generated from zod; the shared contract
  scripts/                   # dev seeds, later the M4 export
```

- `@cloudflare/vitest-pool-workers` (workerd + local D1/R2) —
  unit tests per endpoint, plus contract fixtures: sample records
  validated against both the zod schema and the generated JSON
  Schema, including the example above.
- GitHub Actions (free on public repos): the worker suite runs
  on PRs touching `service/`; on main, a green run then deploys —
  D1 migrations, `wrangler deploy`, the R2 lifecycle re-assert,
  and a health check, queued one-at-a-time via the repo's pinned
  wrangler (`worker-ci.yml`, since 2026-12-21 — replacing the
  old deploy-on-version-tags plan; the manual equivalent is the
  checklist in wrangler.toml). CI secret:
  `CLOUDFLARE_API_TOKEN`, stored on the `CloudFlare` GitHub
  environment (account-scoped for Workers/D1/R2 — distinct from
  the Worker's own runtime secrets, which deploy never touches).
  Workflows set `permissions: contents: read` where possible and
  `persist-credentials: false` on checkout; the release workflow
  keeps `contents: write` for the GitHub release but scopes the
  signing/app secrets to the build steps that need them (#119).
  Enable required reviewers and main-only deployments on the
  `CloudFlare` environment, and scope its API token to the
  specific Worker, D1 database, and bucket.
  Bindings: `DB` (D1), `BUCKET` (R2).
- No test depends on the official instance's availability: the
  app suite is fake-backed end to end (no built-in endpoint since
  the #53 default fell — nothing to dial), and the worker suite
  runs on local workerd. Any future live smoke test against the
  official endpoint must be opt-in (env-gated), never a CI
  dependency — the instance is dev infrastructure until the
  first tagged service release (#38).
- Local dev: `wrangler dev` against local D1/R2, seeded from
  `debug_photos/` fixtures.

## Milestones

The single place service milestone status flips. Re-prioritized
2026-12-17 (the flywheel track, `track/flywheel`): M1 began as
soon as M0's contract existed, rather than after it was exercised
— adoption is live, and remote usage only becomes corpus through
the upload path. The service is deployed and auto-deploying since
2026-12-21 (worker-ci: tests → migrations → deploy → lifecycle →
health on every merge touching `service/`).

- [x] **M0 — capture (no service), 2026-12-17.** PhotoStore sidecars with the
      run-record schema; the outcome taxonomy distinguishes
      moved/dismissed/missed; coverage flag; share-sheet export.
      Pure-local; landed before any cloud existed. Recording was
      opt-in (developer mode + a record switch, default off) until
      #44 retired the switch — recording follows consent alone.
- [x] **M1 — Worker skeleton**, 2026-12-17. `POST /v1/register` +
      `POST /v1/runs` JSON-only; D1 registry + quotas; bearer auth.
      No images yet.
- [x] **M2 — consented upload**, 2026-12-19 (#44). Worker side
      landed 2026-12-17:
      `PUT /v1/runs/{runId}/image`, hash-verified against the
      record's `photo.artifactHash`, streamed through the R2
      binding, behind the budget fuse; server-side EXIF strip
      landed 2026-12-18; the enrollment procedure's worker half —
      two-door register, status polling, admin surface — landed
      2026-12-18 (#36), and the app-side admin section the same
      day, compile-gated out of release builds until the consent
      flow exists. The consent setting + screen
      landed 2026-12-18 (#43 — the operator's wording, versioned;
      release builds gained the INTERNET permission, online by
      consent only). Placement: #46's developer-mode section is
      dissolved — the admin entry went to service-verified gating
      2026-12-18 (#49 — `me` against stored credentials, no call
      without them) and the consent/enrollment section went
      first-class the same day (#50, placement only — a regular
      archer can opt in without developer mode) and back behind
      the developer-mode gate on 2026-12-20 (placement only,
      both ways). The upload queue
      landed 2026-12-19 (#44): the M0 record switch retired —
      recording follows consent alone, so consented devices
      produce sidecars; the queue enumerates them, applies the
      upload policy (interesting runs always, clean runs a
      deterministic ~10% subsample), fills deviceId/appVersion/
      the consent receipt and the 1024-px artifact, and sends the
      signed record + hash-verified image — checkpointed per
      record on the sidecar (kill-and-resume without duplicates,
      idempotency making even un-checkpointed retries free),
      429s rescheduled to UTC midnight, revocation dropping
      pending entries. The in-app delete-my-data button rides
      #41's endpoint. Since 2026-12-26 (#121), the queue also
      screens each exact 1024-px artifact on-device before either
      upload call, persists the queue-local verdict in the sidecar,
      and fails closed on block, uncertainty, or screener error.
- [x] **M3 — data rights**, 2026-12-18 (#41). Signed
      `DELETE /v1/data` (every prefix wiped with a stamp-first,
      converging sweep; upload handlers re-read the device after
      their R2 put and remove an in-flight write that raced the
      stamp, so a 200 means gone; dead identities may still delete,
      the right outlives revocation); the
      device-revocation admin endpoint with its audit trail
      (revoked_at/revoked_by); the `imgs/` lifecycle as
      checked-in desired state (12 months at landing, cut to
      90 days the same day).
- [ ] **M4 — first refinement.** Export → local train → eval
      report against held-out corrections + taps. Even a small
      corpus exercises the loop end-to-end. The export half landed
      2026-12-23 (#108): the admin surface's read-only export
      endpoints plus the operator CLI (`npm run export`) produce a
      hash-verified local corpus whose manifest says complete,
      records-only (image past the 90-day lifecycle, still awaiting
      review, or never uploaded), or quarantined per run. The
      corpus boundary landed 2026-12-23 (#122): uploads go to
      `quarantine/`, export reads only `corpus/`, and the
      operator-only review surface (`npm run review`) promotes,
      rejects, and audits decisions; legacy `imgs/` objects are
      reviewable but never exported directly. Incident controls landed
      2026-12-23 (#123): the image-only kill switch, the
      operator-only device purge, and the admission/runbook policy.
      The operator CLI consolidated 2026-12-25 (#120): `npm run
      admin -- <command>` dispatches every operator command,
      `status` adds the one-glance view (pending, corpus, fuse,
      export cadence), and `verify` re-checks a local corpus
      offline; the standalone npm aliases remain. The train → eval
      half stays trigger-gated, paced by what the corpus actually
      holds.

## Open decisions

- Configurable endpoint / club self-hosting — deliberately
  deferred; the Worker being in-repo keeps it possible later.
- Assisted labeling for low-coverage club faces: CVAT/Label Studio
  with engine pre-annotations now vs a future in-app "label all
  holes" review mode.
