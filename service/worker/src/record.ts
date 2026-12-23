/// The run record — the data contract (docs/DATA_SERVICE.md,
/// "The run record"). This zod schema is canonical;
/// `npm run schema` emits ../../schema/run-record.v1.json, which the
/// Dart side (lib/photos/run_record.dart) and the M4 training
/// pipeline consume. Fixture round-trip tests on all three sides
/// keep them honest.
///
/// Notes, mirroring the Dart model exactly:
/// - `deviceId`/`appVersion` and the `photo.artifact*` fields are
///   optional: null in M0 local sidecars, filled by the M2 upload
///   path. A record lacking them is still valid — but a record
///   carrying a `deviceId` must agree with the authenticating one
///   (checked in runs.ts, not here).
/// - `consent` is REQUIRED on ingress (#44): the consent receipt —
///   the consent text's material version plus the timestamp of the
///   consent act — riding inside the signed body, so the stored
///   record itself is the controller's proof (GDPR art. 7(1),
///   "demonstrate consent"). The upload queue fills it from the
///   consent setting at upload time: the legally relevant moment
///   for the transfer is when it leaves the device.
/// - `pending` is an M0-local candidate outcome (run replaced or
///   view left before the end completed); the analysis side must
///   not read it as acceptance.
/// - `recordedAt` must be UTC (`Z`); Dart's
///   `DateTime.toIso8601String()` emits microseconds when UTC —
///   fractional seconds of any length are accepted.

import { z } from 'zod';

export const sha256Hex = z.string().regex(/^[0-9a-f]{64}$/, 'lowercase hex SHA-256 (64 chars)');
export const deviceIdSchema = z
  .string()
  .regex(/^[0-9a-f]{32}$/, 'device id: hex(sha256(pubkey))[0:32]');
export const runIdSchema = z
  .string()
  .regex(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/, 'UUID');
const isoUtc = z
  .string()
  .regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$/, 'ISO 8601 UTC (Z)');

/** Candidate outcomes — the label taxonomy (M0 adds `pending`). */
export const candidateOutcomeSchema = z.enum([
  'known',
  'promoted',
  'accepted',
  'untouched',
  'moved',
  'dismissed',
  'pending',
]);

/** Arrow sources — mirrors Dart's `ArrowSource`. */
export const arrowSourceSchema = z.enum(['manual', 'recognized', 'corrected']);

export const runRecordSchema = z.object({
  schemaVersion: z.literal(1),
  runId: runIdSchema,
  recordedAt: isoUtc,
  deviceId: deviceIdSchema.optional(),
  appVersion: z.string().min(1).optional(),

  engine: z.object({
    id: z.string().min(1),
    paramsVersion: z.number().int().nonnegative(),
  }),

  photo: z.object({
    /** SHA-256 of the stored photo bytes (the sidecar's key). */
    contentHash: sha256Hex,
    width: z.number().int().positive(),
    height: z.number().int().positive(),
    /** The uploaded 1024-px artifact (M2) — optional until then. */
    artifactHash: sha256Hex.optional(),
    artifactWidth: z.number().int().positive().optional(),
    artifactHeight: z.number().int().positive().optional(),
    artifactBytes: z.number().int().nonnegative().optional(),
  }),

  calibration: z.object({
    mode: z.enum(['manual', 'automatic']),
    /** The four ring-extreme taps as (x, y) pairs, photo pixels. */
    taps: z.array(z.tuple([z.number(), z.number()])).max(4),
    /** Row-major 3×3, photo pixels → face space. */
    homography: z.array(z.number()).length(9),
    autoAttempted: z.boolean(),
    autoFailed: z.boolean(),
    failureReason: z.string().nullable().optional(),
    redone: z.boolean(),
    /** Which auto-calibration chain stage produced the transform
     * ('rimContour' | 'gradientVote' | 'zoneProfile' | 'sheetFit'
     * today) when automatic succeeded — a documented string, not an
     * enum, so a newer app version's new stage does not reject.
     * Absent for manual calibrations and pre-chain records. */
    estimator: z.string().min(1).optional(),
    /** Per spot (reading order) how the sheet fit obtained it:
     * 'seenRefined' | 'seen' | 'derived'. 'derived' is the
     * load-bearing value — the label gate rejects derived spots as
     * pseudo-labels. Absent on single-spot faces and pre-#24
     * records. */
    spotProvenance: z.array(z.enum(['seenRefined', 'seen', 'derived'])).optional(),
  }),

  candidates: z.array(
    z.object({
      x: z.number(),
      y: z.number(),
      spot: z.number().int().nonnegative(),
      /** Engine self-assessment, 0..1. */
      confidence: z.number().min(0).max(1),
      outcome: candidateOutcomeSchema,
      /** For `moved`: where the user placed the arrow instead. */
      finalX: z.number().optional(),
      finalY: z.number().optional(),
    }),
  ),

  arrows: z.array(
    z.object({
      x: z.number(),
      y: z.number(),
      spot: z.number().int().nonnegative(),
      /** The recorded score — line-breaker makes it session state. */
      value: z.number().int().min(0).max(10),
      isX: z.boolean(),
      source: arrowSourceSchema,
      /** Index into candidates; null/absent = the miss signal. */
      candidateIndex: z.number().int().nonnegative().nullable().optional(),
    }),
  ),

  /** #63's field telemetry (v2, additive within v1): the
   * post-rectification layout check's per-spot verdicts. `verdict`
   * is the check's three plus `skipped` (the check stepping aside
   * for non-metric color families); `unclassifiableShare` is the
   * field-dimness proxy; `measured` is the consensus reading's
   * boundary positions — zone color → face-radius position — the
   * quantitative payload the selection scorer and the perspective
   * refinement consume. Absent on records written before the field
   * and on runs that produced no checks. */
  layoutChecks: z
    .array(
      z.object({
        spot: z.number().int().nonnegative(),
        verdict: z.enum(['pass', 'mismatch', 'cantVerify', 'skipped']),
        reason: z.string(),
        unclassifiableShare: z.number().min(0).max(1),
        measured: z.record(z.string(), z.number()),
      }),
    )
    .optional(),

  /** #63's target selection, when it ran (single-spot faces,
   * automatic calibration): the scored candidate pool and the aim
   * it gave the calibration chain. The pool is capped at the
   * scored head (one candidate per target region); `winner`
   * indexes it, -1 when `relaxed` (no survivor — the chain ran
   * frame-wide, exactly as without the seam). `margin` is the
   * winner's typeScore minus the runner-up's — same-tier pairs
   * read 0, which is the ambiguity case; `userPick` is the user's
   * answer when the one-tap question fired. Absent on manual
   * calibrations, multi-spot faces, and records written before
   * the field. */
  selection: z
    .object({
      candidates: z.array(
        z.object({
          x: z.number(),
          y: z.number(),
          radius: z.number().positive(),
          source: z.string().min(1),
          /** 1.0 pass, 0.5 can't-verify, 0.0 mismatch. */
          typeScore: z.number().min(0).max(1),
        }),
      ),
      winner: z.number().int(),
      margin: z.number(),
      ambiguous: z.boolean(),
      relaxed: z.boolean(),
      userPick: z.number().int().nonnegative().optional(),
    })
    .optional(),

  context: z.object({
    faceId: z.string().min(1),
    discipline: z.string().min(1),
    distanceM: z.number().int().positive(),
    arrowsPerEnd: z.number().int().positive().nullable().optional(),
    lineBreaker: z.boolean(),
    sessionId: z.string().optional(),
    endId: z.string().optional(),
    isPractice: z.boolean().optional(),
    isNewFace: z.boolean().optional(),
    /** Fraction of candidates matching known holes, 0..1. */
    knownHoleCoverage: z.number().min(0).max(1),
    degradedToManual: z.boolean(),
  }),

  /** The consent receipt (#44, #43's decision): the consent text's
   * material version and the timestamp of the consent act — inside
   * the signed body, so the stored record demonstrates the terms
   * under which it was contributed. Required on ingress. */
  consent: z.object({
    version: z.number().int().positive(),
    consentedAt: isoUtc,
  }),
});

export type RunRecord = z.infer<typeof runRecordSchema>;
