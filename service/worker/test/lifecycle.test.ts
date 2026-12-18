/// The checked-in lifecycle desired state (#41) — the file nothing
/// else validates. The unit footgun this pins: the R2 API's Age
/// condition is SECONDS, not days (wrangler's --expire-days flag
/// multiplies by 86400 for you; the raw JSON does not). A rule
/// written as 90 would expire images after ~90 seconds.

import { inject, expect, test } from 'vitest';

test('lifecycle.json encodes the 90-day imgs/ expiry in seconds', () => {
  const config = inject('LIFECYCLE_JSON') as {
    rules: {
      id: string;
      enabled: boolean;
      conditions: { prefix: string };
      deleteObjectsTransition: { condition: { maxAge: number; type: string } };
    }[];
  };

  expect(config.rules).toHaveLength(1);
  const rule = config.rules[0];
  expect(rule.id).toBe('imgs-90-days');
  expect(rule.enabled).toBe(true);
  expect(rule.conditions.prefix).toBe('imgs/');
  expect(rule.deleteObjectsTransition.condition.type).toBe('Age');
  // 90 days, in the seconds the API speaks — not 90 seconds.
  expect(rule.deleteObjectsTransition.condition.maxAge).toBe(90 * 24 * 3600);
});
