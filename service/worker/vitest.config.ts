import { cloudflareTest } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    // global-setup (Node) reads the migration files and provides
    // them; setup.ts (workerd) applies them per test.
    globalSetup: ['./test/global-setup.ts'],
    setupFiles: ['./test/setup.ts'],
  },
  plugins: [
    cloudflareTest({
      // Storage isolation is per FILE here (the old pool's per-test
      // `isolatedStorage` rollback is gone) — setup.ts restores
      // per-test freshness with reset() + migrations instead. The
      // old `singleWorker: true` (one workerd for the whole run)
      // also has no equivalent: the plugin boots one workerd per
      // test file.
      wrangler: { configPath: './wrangler.toml' },
      miniflare: {
        compatibilityDate: '2025-06-01',
        // Test secrets. Production values are wrangler secrets.
        bindings: {
          APP_TOKEN: 'test-app-token',
          // A rotation window is open in tests (#54): the previous
          // generation must still pass.
          APP_TOKEN_PREVIOUS: 'test-previous-app-token',
          OPERATOR_TOKEN: 'test-operator-token-0123456789abcdef0123456789abcdef',
        },
      },
    }),
  ],
});
