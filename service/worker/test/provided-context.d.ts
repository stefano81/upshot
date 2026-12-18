/// Types vitest's provide/inject bridge between global-setup.ts
/// (Node) and setup.ts (workerd).

import type { D1Migration } from '@cloudflare/vitest-pool-workers/config';

declare module 'vitest' {
  export interface ProvidedContext {
    TEST_MIGRATIONS: D1Migration[];
    /** The checked-in contract, parsed — tests cannot read files. */
    CHECKED_IN_SCHEMA: unknown;
    LIFECYCLE_JSON: unknown;
  }
}
