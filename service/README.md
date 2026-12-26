# Collection service

The opt-in recognition-data program's receiving end: a thin
Cloudflare Worker (D1 + R2) that collects consented run records
and their image artifacts, enforces per-device quotas and
revocation, and serves the enrollment and admin doors. It never
runs inference and never parses an image — hash, size, and JPEG
marker-segment sanitization only.

The full specification — topology, the run-record contract,
enrollment, quotas, milestones — lives in
[docs/DATA_SERVICE.md](../docs/DATA_SERVICE.md); the privacy side
in [docs/PRIVACY.md](../docs/PRIVACY.md). This file is the
orientation card.

## Layout

```
service/
  worker/   the Worker: src/, tests, migrations, operator scripts
  schema/   run-record.v1.json — generated from the zod schema
            (npm run schema), the contract Dart and training share
```

## Local development

No Cloudflare account needed — the tests run against local D1/R2:

```sh
cd service/worker
npm ci
npm test              # vitest, workers-pool (local D1/R2)
npm run check         # tsc --noEmit
npm run format:check  # biome
```

`npm run dev` (wrangler dev) serves a local instance reading
throwaway secrets from `.dev.vars` — `.dev.vars.example` shows the
shape. Local dev and tests never touch the deployed account.

## Operator scripts

All operator commands run from `service/worker` and authenticate
with the OPERATOR_TOKEN (environment, or the local `.dev.vars`).
The one entry point is `npm run admin -- <command>`; the standalone
npm aliases (`npm run pending`, `npm run export`, …) remain as
shortcuts to the same implementations.

```sh
# one-glance service state: pending, corpus, fuse, export cadence
npm run admin -- status
npm run admin -- status --out ~/corpus --by 30d

# enrollment: list, decide, promote, mint codes
npm run admin -- pending
npm run admin -- approve <deviceId-prefix>
npm run admin -- reject <deviceId-prefix>
npm run admin -- promote <deviceId>
npm run admin -- purge-enrollments
npm run admin -- recompute-fuse
npm run admin -- enroll-qr 5 --png ./qrs

# corpus: verified export, offline re-verify, image review
npm run admin -- export --out ~/corpus
npm run admin -- verify --out ~/corpus
npm run admin -- review list
npm run admin -- review approve --key <key>
npm run admin -- review history
```

`status` reads the same export index: it counts what a previous
export's manifest is missing and how many `corpus/` images expire
records-only if no export runs by a date (the 90-day lifecycle).
`recompute-fuse` rebases the lifetime accepted-bytes counter to
actual R2 occupancy after deletes/expiry; it is operator-only,
audited, and preserves concurrent upload increments.
`verify` re-checks a local corpus against its manifest with no
service and no credential. The export lists `runs/` and `corpus/`,
joins on (deviceId, runId), verifies every object against its
customMetadata hash, and writes records, images, quarantines, and a
manifest — the layout and its training-side meaning live in
[docs/TRAINING.md](../docs/TRAINING.md). The full command reference
is [docs/DATA_SERVICE.md](../docs/DATA_SERVICE.md).

## Deploying

Deploys are automatic: every merge to main touching `service/`
runs the suite and, green, deploys — D1 migrations first, then the
Worker, then the R2 lifecycle re-assert and a health check
([worker-ci.yml](../.github/workflows/worker-ci.yml)). The manual
equivalent, the one-time account setup, and the secret-rotation
procedure live in [docs/RELEASE.md](../docs/RELEASE.md), "The
collection Worker".
