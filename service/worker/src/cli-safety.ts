/// Pure trust-boundary helpers for the operator CLI (#119
/// SEC-119-03/04/21/22). The CLI is a Node program, but the
/// validation rules are pure — they live here so the workerd suite
/// executes exactly the code the operator runs.

const DEVICE_ID = /^[0-9a-f]{32}$/;
const RUN_ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const ENROLLMENT_CODE = /^[0-9A-HJKMNP-TV-Z]{10}$/;

export function isDeviceId(value: unknown): value is string {
  return typeof value === 'string' && DEVICE_ID.test(value);
}

export function isRunId(value: unknown): value is string {
  return typeof value === 'string' && RUN_ID.test(value);
}

/** Crockford base32, the enrollment code's alphabet (no I/L/O/U). */
export function isEnrollmentCode(value: unknown): value is string {
  return typeof value === 'string' && ENROLLMENT_CODE.test(value);
}

export type EndpointCheck = { ok: true } | { ok: false; reason: string };

/** The operator credential must never ride cleartext to a
 *  non-loopback host. `loopbackHosts` is the caller's list (the
 *  worker's own hostnames); an unparseable or non-http(s) endpoint
 *  is refused too. */
export function checkEndpoint(endpoint: string, loopbackHosts: readonly string[]): EndpointCheck {
  let url: URL;
  try {
    url = new URL(endpoint);
  } catch {
    return { ok: false, reason: 'endpoint must be an absolute http(s) URL' };
  }
  if (url.protocol !== 'https:' && url.protocol !== 'http:') {
    return { ok: false, reason: 'endpoint must be an absolute http(s) URL' };
  }
  if (url.protocol === 'http:' && !loopbackHosts.includes(url.hostname)) {
    return {
      ok: false,
      reason:
        `refusing to send the operator credential over cleartext http to ${url.hostname}\n` +
        'use https, or a loopback endpoint for local dev',
    };
  }
  return { ok: true };
}

/** Strips C0/C1 control characters — ANSI/OSC escapes included —
 *  from untrusted text before it reaches the operator's terminal.
 *  Each run becomes one '?', so the tampering stays visible instead
 *  of silently joining the surrounding text. */
export function terminalSafe(value: string): string {
  // biome-ignore lint/suspicious/noControlCharactersInRegex: the
  // whole point is to name the control range.
  return value.replace(/[\u0000-\u001f\u007f-\u009f]+/g, '?');
}
