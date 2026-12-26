/// Append-only admin/data-plane audit (#119 SEC-119-05).
///
/// Export reads, review reads, and operator purge leave a durable
/// actor-attributed trail: who pulled the corpus, which objects were
/// read, and what was erased. The table is distinct from
/// image_reviews — user erasure removes those rows, but the audit
/// trail (and the purge tombstone) survives it.

import type { Env } from './env';

export type AuditAction =
  | 'export.list'
  | 'export.head'
  | 'export.object'
  | 'review.list'
  | 'review.object'
  | 'review.history'
  | 'device.purge'
  | 'enrollments.purge'
  | 'fuse.recompute';

/** Appends one audit event. `target` is the key, store, source, or
 *  deviceId the action touched; `detail` is small JSON metadata
 *  (counts, phase) — never image-derived personal data. */
export async function recordAudit(
  env: Env,
  actor: string,
  action: AuditAction,
  target: string | null,
  detail: Record<string, unknown> | null = null,
  now: Date = new Date(),
): Promise<void> {
  await env.DB.prepare(
    `INSERT INTO admin_audit (actor, action, target, detail, created_at)
     VALUES (?, ?, ?, ?, ?)`,
  )
    .bind(
      actor,
      action,
      target,
      detail === null ? null : JSON.stringify(detail),
      Math.floor(now.getTime() / 1000),
    )
    .run();
}
