/// The bearer gate's two-generation policy (#54), directly: the
/// current APP_TOKEN always passes, APP_TOKEN_PREVIOUS passes while
/// a rotation window is open, everything else fails — and with no
/// previous set, only the current generation passes (the plain
/// pre-#54 behavior).

import { expect, test } from 'vitest';
import { requireAppBearer } from '../src/auth';

const url = 'https://example.com/v1/runs';
const withBearer = (token: string) =>
  new Request(url, { headers: { authorization: `Bearer ${token}` } });

test('both generations pass while a rotation window is open', async () => {
  const env = { APP_TOKEN: 'current', APP_TOKEN_PREVIOUS: 'previous' };
  expect(await requireAppBearer(withBearer('current'), env)).toBe(true);
  expect(await requireAppBearer(withBearer('previous'), env)).toBe(true);
  expect(await requireAppBearer(withBearer('anything-else'), env)).toBe(false);
  expect(await requireAppBearer(new Request(url), env)).toBe(false);
  expect(
    await requireAppBearer(new Request(url, { headers: { authorization: 'Basic current' } }), env),
  ).toBe(false);
});

test('without a previous token, only the current generation passes', async () => {
  const env = { APP_TOKEN: 'current' };
  expect(await requireAppBearer(withBearer('current'), env)).toBe(true);
  expect(await requireAppBearer(withBearer('previous'), env)).toBe(false);
});

test('an empty previous token closes the window', async () => {
  const env = { APP_TOKEN: 'current', APP_TOKEN_PREVIOUS: '' };
  expect(await requireAppBearer(withBearer('current'), env)).toBe(true);
  expect(await requireAppBearer(withBearer('previous'), env)).toBe(false);
});
