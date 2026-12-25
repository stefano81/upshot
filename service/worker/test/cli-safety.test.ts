/// The operator CLI's trust boundary (#119): endpoint transport,
/// server-supplied identifiers before they reach local paths or
/// request paths, and terminal output. Pure rules, executed by
/// workerd exactly as the Node CLI runs them.

import { expect, test } from 'vitest';
import {
  checkEndpoint,
  isDeviceId,
  isEnrollmentCode,
  isRunId,
  terminalSafe,
} from '../src/cli-safety';

const LOOPBACK = ['localhost', '127.0.0.1', '[::1]'];

test('checkEndpoint: https anywhere, http only on loopback', () => {
  expect(checkEndpoint('https://archery-scorer-collect.stefanob.workers.dev', LOOPBACK)).toEqual({
    ok: true,
  });
  expect(checkEndpoint('https://self-hosted.example.com', LOOPBACK)).toEqual({ ok: true });
  expect(checkEndpoint('http://localhost:8787', LOOPBACK)).toEqual({ ok: true });
  expect(checkEndpoint('http://127.0.0.1:8787', LOOPBACK)).toEqual({ ok: true });
  expect(checkEndpoint('http://[::1]:8787', LOOPBACK)).toEqual({ ok: true });

  const cleartext = checkEndpoint('http://evil.example.com', LOOPBACK);
  expect(cleartext.ok).toBe(false);
  if (!cleartext.ok) expect(cleartext.reason).toContain('cleartext');

  for (const bad of ['not a url', 'ftp://example.com', '/relative', '']) {
    expect(checkEndpoint(bad, LOOPBACK).ok, bad).toBe(false);
  }
});

test('isDeviceId / isRunId: strict shapes, traversal refused', () => {
  expect(isDeviceId('0123456789abcdef0123456789abcdef')).toBe(true);
  expect(isRunId('0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0')).toBe(true);

  // SEC-119-04's traversal fixture: these reached join() and URL
  // paths before the validation.
  for (const bad of [
    '../../../../.vscode',
    '0123456789abcdef0123456789abcde', // 31
    '0123456789abcdef0123456789abcdef0', // 33
    '0123456789ABCDEF0123456789abcdef', // uppercase
    '0123456789abcdef0123456789abcde/', // trailing slash
    '',
    null,
    42,
  ]) {
    expect(isDeviceId(bad), String(bad)).toBe(false);
  }
  for (const bad of [
    'tasks',
    '../0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
    '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0/../x',
    '0F1E2D3C-4B5A-6978-8796-A5B4C3D2E1F0',
    '',
    null,
  ]) {
    expect(isRunId(bad), String(bad)).toBe(false);
  }
});

test('isEnrollmentCode: the 10-char Crockford shape only', () => {
  expect(isEnrollmentCode('AB12CD34EF')).toBe(true);
  for (const bad of [
    '../evil',
    'AB12CD34E', // 9
    'AB12CD34EFG', // 11
    'AB12CD34EU', // U is excluded from Crockford
    'ab12cd34ef', // lowercase
    '',
    null,
  ]) {
    expect(isEnrollmentCode(bad), String(bad)).toBe(false);
  }
});

test('terminalSafe: control characters and ANSI escapes become visible', () => {
  expect(terminalSafe('plain text')).toBe('plain text');
  expect(terminalSafe('android 0.4.0')).toBe('android 0.4.0');
  // ESC [ 31 m — the SGR introducer is a C0 control.
  expect(terminalSafe('\u001b[31mred\u001b[0m')).toBe('?[31mred?[0m');
  // Newline/CR spoofing a second output line.
  expect(terminalSafe('android\nfake line')).toBe('android?fake line');
  // Runs collapse to one marker.
  expect(terminalSafe('a\u0000\u0001\u0002b')).toBe('a?b');
  // C1 range.
  expect(terminalSafe('a\u0085b')).toBe('a?b');
});
