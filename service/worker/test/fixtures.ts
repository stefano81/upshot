/// The contract fixture: docs/DATA_SERVICE.md's example record,
/// with real hashes (the doc shows placeholders) — the same object
/// Dart's run_record_test.dart round-trips. Keep the three in step.

export const contractRecord = {
  schemaVersion: 1,
  runId: '0f1e2d3c-4b5a-6978-8796-a5b4c3d2e1f0',
  recordedAt: '2026-12-16T18:03:11Z',
  deviceId: '9a8b7c6d5e4f3a2b1c0d9e9f7a6b5c4d',
  appVersion: '0.4.0+42',
  engine: { id: 'openCv', paramsVersion: 3 },
  photo: {
    contentHash: 'a3f5d1e0b2c445f6789a0123456789abcdef0123456789abcdef0123456789ab',
    width: 2048,
    height: 1536,
    artifactHash: 'b4e6f2c1a3d5560789ab0123456789abcdef0123456789abcdef0123456789bc',
    artifactWidth: 1024,
    artifactHeight: 768,
    artifactBytes: 283114,
  },
  calibration: {
    mode: 'automatic',
    taps: [],
    homography: [1.02, 0.01, -12.4, -0.02, 0.98, 8.1, 0.0, 0.0, 1.0],
    autoAttempted: true,
    autoFailed: false,
    failureReason: null,
    redone: false,
    estimator: 'rimContour',
    spotProvenance: ['seenRefined', 'seen', 'derived'],
  },
  selection: {
    candidates: [
      { x: 250.5, y: 329.25, radius: 163.4, source: 'rimContour', typeScore: 0 },
      { x: 924.0, y: 399.5, radius: 75.0, source: 'rimContour', typeScore: 1 },
    ],
    winner: 1,
    margin: 1,
    ambiguous: false,
    relaxed: false,
  },
  candidates: [
    { x: 0.12, y: -0.31, spot: 0, confidence: 0.91, outcome: 'known' },
    { x: 0.44, y: 0.02, spot: 0, confidence: 0.88, outcome: 'untouched' },
    { x: -0.22, y: 0.15, spot: 0, confidence: 0.74, outcome: 'moved', finalX: -0.24, finalY: 0.18 },
    { x: 0.83, y: -0.9, spot: 0, confidence: 0.31, outcome: 'dismissed' },
  ],
  arrows: [
    { x: 0.44, y: 0.02, spot: 0, value: 9, isX: false, source: 'recognized', candidateIndex: 1 },
    { x: -0.24, y: 0.18, spot: 0, value: 7, isX: false, source: 'corrected', candidateIndex: 2 },
    { x: 0.05, y: 0.51, spot: 0, value: 5, isX: false, source: 'corrected', candidateIndex: null },
  ],
  layoutChecks: [
    {
      spot: 0,
      verdict: 'pass',
      reason: 'all 4 boundaries within tolerance',
      unclassifiableShare: 0.02,
      measured: { R: 0.2, B: 0.4, K: 0.6, W: 0.8 },
    },
  ],
  context: {
    faceId: 'wa-40cm-10zone',
    discipline: 'indoor',
    distanceM: 18,
    arrowsPerEnd: 6,
    lineBreaker: true,
    sessionId: 'session-1',
    endId: 'end-1',
    isPractice: false,
    isNewFace: false,
    knownHoleCoverage: 0.33,
    degradedToManual: false,
  },
  consent: { version: 1, consentedAt: '2026-12-16T18:00:00Z' },
} as const;

/** Deep clone with overrides applied at any depth. */
export function recordWith(
  overrides: Record<string, unknown>,
  base: unknown = contractRecord,
): Record<string, any> {
  const clone = structuredClone(base) as Record<string, any>;
  for (const [key, value] of Object.entries(overrides)) {
    clone[key] = value;
  }
  return clone;
}
