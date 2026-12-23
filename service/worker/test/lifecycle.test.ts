/// The checked-in lifecycle desired state (#41, #122) — the file
/// nothing else validates. The unit footgun this pins: the R2 API's
/// Age condition is SECONDS, not days (wrangler's --expire-days flag
/// multiplies by 86400 for you; the raw JSON does not). A rule
/// written as 90 would expire images after ~90 seconds.

import { inject, expect, test } from 'vitest';

test('lifecycle.json expires quarantine, corpus, and legacy images in seconds', () => {
  const config = inject('LIFECYCLE_JSON') as {
    rules: {
      id: string;
      enabled: boolean;
      conditions: { prefix: string };
      deleteObjectsTransition: { condition: { maxAge: number; type: string } };
    }[];
  };

  expect(config.rules).toHaveLength(3);
  const byId = new Map(config.rules.map((rule) => [rule.id, rule]));

  const quarantine = byId.get('quarantine-30-days');
  expect(quarantine?.enabled).toBe(true);
  expect(quarantine?.conditions.prefix).toBe('quarantine/');
  expect(quarantine?.deleteObjectsTransition.condition.type).toBe('Age');
  expect(quarantine?.deleteObjectsTransition.condition.maxAge).toBe(30 * 24 * 3600);

  const corpus = byId.get('corpus-90-days');
  expect(corpus?.enabled).toBe(true);
  expect(corpus?.conditions.prefix).toBe('corpus/');
  expect(corpus?.deleteObjectsTransition.condition.maxAge).toBe(90 * 24 * 3600);

  // Legacy pre-quarantine objects keep their original expiry and are
  // never exported; the review surface can still promote them.
  const legacy = byId.get('legacy-imgs-90-days');
  expect(legacy?.enabled).toBe(true);
  expect(legacy?.conditions.prefix).toBe('imgs/');
  expect(legacy?.deleteObjectsTransition.condition.maxAge).toBe(90 * 24 * 3600);
});
