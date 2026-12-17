/// Workerd-side global setup: types the test env, applies D1
/// migrations.
///
/// Storage is isolated per test (pool default), and migrations run
/// in beforeEach — inside each test's isolated snapshot — so every
/// test starts from the full schema. Cheap: local SQLite, and
/// already-applied migrations are skipped within a snapshot.

import { beforeEach, inject } from 'vitest';
import { applyD1Migrations, env } from 'cloudflare:test';
import type { Env } from '../src/env';

declare module 'cloudflare:test' {
  // eslint-disable-next-line @typescript-eslint/no-empty-object-type
  interface ProvidedEnv extends Env {}
}

beforeEach(async () => {
  await applyD1Migrations(env.DB, inject('TEST_MIGRATIONS'));
});
