/// Types vitest's provide/inject bridge between global-setup.ts
/// (Node) and setup.ts (workerd).

import type { D1Migration } from '@cloudflare/vitest-pool-workers/config';

declare module 'vitest' {
  export interface ProvidedContext {
    TEST_MIGRATIONS: D1Migration[];
  }
}
