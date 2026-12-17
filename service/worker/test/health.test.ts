/// GET /v1/health — unauthenticated version readout.

import { SELF } from 'cloudflare:test';
import { expect, test } from 'vitest';

test('health responds unauthenticated with the service version', async () => {
  const response = await SELF.fetch('https://example.com/v1/health');
  expect(response.status).toBe(200);
  const body = (await response.json()) as { version: string };
  expect(typeof body.version).toBe('string');
});
