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

## Deploying

Deploys are automatic: every merge to main touching `service/`
runs the suite and, green, deploys — D1 migrations first, then the
Worker, then the R2 lifecycle re-assert and a health check
([worker-ci.yml](../.github/workflows/worker-ci.yml)). The manual
equivalent, the one-time account setup, and the secret-rotation
procedure live in [docs/RELEASE.md](../docs/RELEASE.md), "The
collection Worker".
