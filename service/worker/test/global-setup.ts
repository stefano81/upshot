/// Node-side global setup: reads the wrangler migration files and
/// hands them to the workerd-side tests via vitest's provide/inject.

import path from 'node:path';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import type { GlobalSetupContext } from 'vitest/node';
import { readD1Migrations } from '@cloudflare/vitest-pool-workers/config';

const here = path.dirname(fileURLToPath(import.meta.url));

export default async function globalSetup({ provide }: GlobalSetupContext): Promise<void> {
  provide('TEST_MIGRATIONS', await readD1Migrations(path.join(here, '..', 'migrations')));
  provide(
    'CHECKED_IN_SCHEMA',
    JSON.parse(readFileSync(path.join(here, '..', '..', 'schema', 'run-record.v1.json'), 'utf8')),
  );
  provide(
    'LIFECYCLE_JSON',
    JSON.parse(readFileSync(path.join(here, '..', 'lifecycle.json'), 'utf8')),
  );
}
