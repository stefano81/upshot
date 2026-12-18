import { defineWorkersConfig } from '@cloudflare/vitest-pool-workers/config';

export default defineWorkersConfig({
  test: {
    // global-setup (Node) reads the migration files and provides
    // them; setup.ts (workerd) applies them per test.
    globalSetup: ['./test/global-setup.ts'],
    setupFiles: ['./test/setup.ts'],
    poolOptions: {
      workers: {
        // One worker for the whole run. Storage is isolated per test
        // (the pool default), so tests are independent by
        // construction: each registers its own unique device.
        singleWorker: true,
        wrangler: { configPath: './wrangler.toml' },
        miniflare: {
          compatibilityDate: '2025-06-01',
          // Test secrets. Production values are wrangler secrets.
          bindings: {
            APP_TOKEN: 'test-app-token',
            // A rotation window is open in tests (#54): the previous
            // generation must still pass.
            APP_TOKEN_PREVIOUS: 'test-previous-app-token',
            OPERATOR_TOKEN: 'test-operator-token',
          },
        },
      },
    },
  },
});
