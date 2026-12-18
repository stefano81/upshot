/// Two auth layers (docs/DATA_SERVICE.md, "Auth model"):
///
/// 1. App bearer token — the coarse gate.
/// 2. Device keypair — Ed25519 over a byte-exact payload, below.
///
/// ## The signed payload (the contract M2's Dart upload code signs)
///
/// The signature input is the UTF-8 encoding of exactly:
///
///     <METHOD>\n<path>\n<body-sha256-hex>\n<timestamp>
///
/// - `METHOD` — the uppercase HTTP method (`POST`, …).
/// - `path` — the URL pathname only, no query string (`/v1/runs`).
/// - `body-sha256-hex` — lowercase hex SHA-256 of the raw request
///   body bytes; an empty body hashes the empty byte sequence.
/// - `timestamp` — the `X-Timestamp` header value, verbatim.
///
/// Headers: `X-Device-Id` (32 hex chars), `X-Timestamp` (ISO 8601,
/// UTC, rejected when more than 5 minutes from now), `X-Signature`
/// (standard base64 of the 64-byte Ed25519 signature).
///
/// `deviceId` is `hex(sha256(SPKI bytes))[0:32]` — derived from the
/// registered public key, never trusted from the client alone.

export const TEXT = new TextEncoder();
const MAX_SKEW_MS = 5 * 60 * 1000;

/** Bearer check; constant-time on each token value. */
export async function requireBearer(
  request: Request,
  token: string,
  previousToken?: string,
): Promise<boolean> {
  const header = request.headers.get('authorization');
  if (header === null || !header.startsWith('Bearer ')) return false;
  const value = header.slice('Bearer '.length);
  if (await timingSafeEqualString(value, token)) return true;
  // The rotation window (#54): app versions baked with the
  // previous generation keep passing until the fleet updates. The
  // set is bounded at two by procedure — the next rotation's
  // PREVIOUS replaces this one, so generations fall out, versions
  // don't accumulate.
  if (previousToken !== undefined && previousToken !== '') {
    return timingSafeEqualString(value, previousToken);
  }
  return false;
}

/** The router's app-bearer gate (#54): the current `APP_TOKEN`
 * plus `APP_TOKEN_PREVIOUS` while a rotation window is open.
 * Every bearer-authed route goes through here, so the window is
 * one policy, not five copies. */
export function requireAppBearer(
  request: Request,
  env: { APP_TOKEN: string; APP_TOKEN_PREVIOUS?: string },
): Promise<boolean> {
  return requireBearer(request, env.APP_TOKEN, env.APP_TOKEN_PREVIOUS);
}

function timingSafeEqualString(a: string, b: string): boolean {
  const ab = TEXT.encode(a);
  const bb = TEXT.encode(b);
  if (ab.byteLength !== bb.byteLength) return false;
  return crypto.subtle.timingSafeEqual(ab, bb);
}

export interface DeviceAuthHeaders {
  deviceId: string;
  timestamp: string;
  signature: string;
}

export function parseDeviceAuthHeaders(request: Request): DeviceAuthHeaders | null {
  const deviceId = request.headers.get('x-device-id') ?? '';
  const timestamp = request.headers.get('x-timestamp') ?? '';
  const signature = request.headers.get('x-signature') ?? '';
  if (!/^[0-9a-f]{32}$/.test(deviceId)) return null;
  if (timestamp === '' || signature === '') return null;
  return { deviceId, timestamp, signature };
}

/** ±5 minutes of wall-clock skew; also the replay window. */
export function timestampWithinSkew(timestamp: string, now = Date.now()): boolean {
  const t = Date.parse(timestamp);
  if (Number.isNaN(t)) return false;
  const delta = Math.abs(t - now);
  return delta <= MAX_SKEW_MS;
}

/** The signing payload, per the contract above. */
export async function signingPayload(
  method: string,
  path: string,
  body: Uint8Array,
  timestamp: string,
): Promise<Uint8Array> {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', body));
  return TEXT.encode(`${method.toUpperCase()}\n${path}\n${toHex(digest)}\n${timestamp}`);
}

/** Ed25519 verification against a registered base64-SPKI public key. */
export async function verifyDeviceSignature(params: {
  method: string;
  path: string;
  body: Uint8Array;
  timestamp: string;
  signatureBase64: string;
  publicKeySpkiBase64: string;
}): Promise<boolean> {
  let key: CryptoKey;
  let signature: Uint8Array;
  let payload: Uint8Array;
  try {
    key = await crypto.subtle.importKey(
      'spki',
      base64Decode(params.publicKeySpkiBase64),
      { name: 'Ed25519' },
      false,
      ['verify'],
    );
    signature = base64Decode(params.signatureBase64);
    payload = await signingPayload(params.method, params.path, params.body, params.timestamp);
  } catch {
    return false;
  }
  if (signature.byteLength !== 64) return false;
  return crypto.subtle.verify('Ed25519', key, signature, payload);
}

/** `hex(sha256(SPKI))[0:32]` — the device id derived from its key. */
export async function deviceIdFromSpki(spki: Uint8Array): Promise<string> {
  const digest = new Uint8Array(await crypto.subtle.digest('SHA-256', spki));
  return toHex(digest).slice(0, 32);
}

/// ---- byte helpers ----

export function base64Decode(s: string): Uint8Array {
  const bin = atob(s);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

export function base64Encode(bytes: Uint8Array): string {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin);
}

export function toHex(bytes: Uint8Array): string {
  let out = '';
  for (const b of bytes) out += b.toString(16).padStart(2, '0');
  return out;
}

export async function sha256Hex(body: Uint8Array): Promise<string> {
  return toHex(new Uint8Array(await crypto.subtle.digest('SHA-256', body)));
}
