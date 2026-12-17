/// WORKER_DESIGN's open question #1, closed: does workerd's WebCrypto
/// do Ed25519? This canary is the M1 gate — if it ever fails, the
/// HMAC fallback (doc) becomes the plan and the D1 schema changes.

import { expect, test } from 'vitest';

test('workerd WebCrypto supports Ed25519 sign/verify (incl. SPKI round trip)', async () => {
  const pair = (await crypto.subtle.generateKey({ name: 'Ed25519' }, false, [
    'sign',
    'verify',
  ])) as CryptoKeyPair;
  const message = new TextEncoder().encode('method\n/v1/runs\nabc\ntimestamp');

  const signature = await crypto.subtle.sign('Ed25519', pair.privateKey, message);
  expect(signature.byteLength).toBe(64);
  expect(await crypto.subtle.verify('Ed25519', pair.publicKey, signature, message)).toBe(true);

  // Import path the Worker uses (registered SPKI):
  const spki = (await crypto.subtle.exportKey('spki', pair.publicKey)) as ArrayBuffer;
  expect(spki.byteLength).toBe(44);
  const imported = await crypto.subtle.importKey('spki', spki, { name: 'Ed25519' }, false, [
    'verify',
  ]);
  expect(await crypto.subtle.verify('Ed25519', imported, signature, message)).toBe(true);

  // And rejects tampering:
  const tampered = new TextEncoder().encode('method\n/v1/runs\nabd\ntimestamp');
  expect(await crypto.subtle.verify('Ed25519', imported, signature, tampered)).toBe(false);
});
