/// Emits the shared contract: ../../schema/run-record.v1.json.
/// Run via `npm run schema`. Checked in; a contract test fails when
/// it drifts from src/record.ts.

import { mkdirSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { z } from 'zod';
import { runRecordSchema } from '../src/record';

const here = dirname(fileURLToPath(import.meta.url));
const outPath = join(here, '..', '..', 'schema', 'run-record.v1.json');

const schema = z.toJSONSchema(runRecordSchema, { target: 'draft-2020-12' });
mkdirSync(dirname(outPath), { recursive: true });
writeFileSync(outPath, JSON.stringify(schema, null, 2) + '\n');
console.log(`wrote ${outPath}`);
