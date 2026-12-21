/// Node-side global setup: reads the wrangler migration files and
/// hands them to the workerd-side tests via vitest's provide/inject.

import path from 'node:path';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import type { TestProject } from 'vitest/node';
import { readD1Migrations } from '@cloudflare/vitest-plugin';

const here = path.dirname(fileURLToPath(import.meta.url));

// Vitest 5 passes the TestProject (the old GlobalSetupContext type
// is gone); `provide` here feeds inject() on the workerd side.
export default async function globalSetup(project: TestProject): Promise<void> {
  project.provide('TEST_MIGRATIONS', await readD1Migrations(path.join(here, '..', 'migrations')));
  project.provide(
    'CHECKED_IN_SCHEMA',
    JSON.parse(readFileSync(path.join(here, '..', '..', 'schema', 'run-record.v1.json'), 'utf8')),
  );
  project.provide(
    'LIFECYCLE_JSON',
    JSON.parse(readFileSync(path.join(here, '..', 'lifecycle.json'), 'utf8')),
  );
}
