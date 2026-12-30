/// The upload queue (#44): what turns consented devices into
/// corpus. One pass enumerates the PhotoStore sidecars, picks the
/// records the upload policy wants, fills each with the upload
/// fields (deviceId, appVersion, the consent receipt, the 1024-px
/// artifact), and sends the signed run record followed by the
/// hash-verified image PUT.
///
/// Resumable by checkpoint: every outcome persists back to the
/// sidecar (uploaded-at, attempts, backoff-not-before), so a kill
/// mid-queue resumes without duplicates on the next pass — and
/// idempotency makes even an un-checkpointed retry free (same
/// runId, same bytes → the same R2 key, quota untouched).
///
/// Nothing moves without consent (read at pass start and again
/// immediately before every upload — a revocation mid-pass stops
/// the very next record, #68) and enrollment (a signed status
/// poll gates the pass — the queue never hammers an endpoint that
/// would 401 every call). Revocation drops pending entries:
/// records collected under a revoked consent never ride a later
/// consent act — the sweep is serialized with passes, so a pass's
/// checkpoint can never resurrect what the sweep just dropped.
///
/// Consumption (2026-12-19 privacy decision — photos exist on
/// device only to share or to debug): a fully-resolved entry (its
/// sidecar's every record uploaded, or policy-excluded — the ~90%
/// of clean runs the subsample never shares) is deleted, rows
/// before files. The queue's store is the durable backlog; the
/// developer keep-photos switch holds every entry (keeping debug
/// raw material is that switch's whole point).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;

import '../photos/photo_processing.dart';
import '../photos/photo_store.dart';
import '../photos/run_record.dart';
import 'admin_credentials.dart';
import 'collection_client.dart';
import 'device_identity.dart';
import 'transport.dart';
import 'upload_screener.dart';

/// The queue's clock — injectable so tests schedule deterministically.
DateTime Function() queueClock = DateTime.now;

typedef _Artifact = ({Uint8List bytes, String hash, int width, int height});

/// One pass of the queue. Constructed through [uploadQueueProvider]
/// (ui/session_controller.dart) over the app's real seams; plain
/// tests inject fakes for every dependency.
class UploadQueue {
  UploadQueue({
    required this.photos,
    required this.client,
    required this.identities,
    required this.credentials,
    required this.consent,
    required this.appVersion,
    required this.screener,
    this.maxArtifactDimension = 1024,
    this.consumeResolved = _noConsumption,
    this.onConsumed = _unconditionalConsumed,
    this.verboseLogging = _silentLogging,
  });

  final PhotoStore photos;
  final CollectionClient client;
  final DeviceIdentityService identities;
  final AdminCredentialStore credentials;

  /// The fail-closed gate every selected record passes before either
  /// upload call (#121). Old or unassessed records are screened, and
  /// a non-pass result never reaches the network.
  final UploadScreener screener;

  /// The consent receipt, or null while consent is off — the whole
  /// pass is a no-op then. Read at pass start and again
  /// immediately before every upload (#68), so a revocation stops
  /// the queue at the very next record — and the receipt riding
  /// each record is the consent current when it leaves the device.
  final Future<RunConsentReceipt?> Function() consent;

  /// The build string the About section shows — a tester's report
  /// and an uploaded record name the same build.
  final Future<String?> Function() appVersion;

  /// Whether fully-resolved entries are deleted once their last
  /// record settles — the share-backlog retention. False while the
  /// developer keep-photos switch holds the raw material. Read
  /// fresh per pass and per cleanup, like [consent]. Defaults off:
  /// consumption is opt-in wiring.
  final Future<bool> Function() consumeResolved;

  /// The consumption hook: removes the entry's non-store
  /// references — the DB photo rows, rows before files (the
  /// deleteSession invariant) — and answers whether the store's
  /// files may go too. Returning false holds the entry: the wiring
  /// refuses while the hash is still referenced by the live
  /// session's current end (the same gallery photo re-picked is
  /// one content-addressed entry).
  final Future<bool> Function(String contentHash) onConsumed;

  /// Whether the queue's console diagnostics are on — the app
  /// wiring passes the developer-mode toggle. The queue is silent
  /// by design, and `debugPrint` is not stripped from release
  /// builds (#72), so its plumbing logs ride the same opt-in gate
  /// as every other technical diagnostic — default off.
  final bool Function() verboseLogging;

  static bool _silentLogging() => false;

  /// The queue's only voice, through the gate above.
  void _log(String message) {
    if (verboseLogging()) debugPrint(message);
  }

  static Future<bool> _noConsumption() async => false;
  static Future<bool> _unconditionalConsumed(String contentHash) async => true;

  /// The artifact's longest side (the record's `photo.artifact*`
  /// fields describe exactly these bytes).
  final int maxArtifactDimension;

  bool _running = false;
  bool _rerun = false;

  /// Set by a revocation sweep that found an entry held by the live
  /// end. Cleared when the backlog drains, or when the keep-photos
  /// switch takes over retention.
  bool _revocationSweepPending = false;

  /// Serializes passes and revocation's sweep (#68): the sweep must
  /// never interleave with a running pass — the pass checkpoints
  /// its in-memory record list per entry, and a sweep rewritten in
  /// between would be resurrected by that checkpoint, letting
  /// records collected under the revoked consent ride a later one.
  /// The gate itself never errors — each caller gets its own future
  /// with the real outcome.
  Future<void> _gate = Future<void>.value();

  Future<T> _serialize<T>(Future<T> Function() action) {
    final run = _gate.then((_) => action());
    _gate = run.then((_) {}, onError: (_) {});
    return run;
  }

  /// One pass, awaitable — the tests' unit of work, and the kick's
  /// inner loop. Serialized with [dropPending] through the gate
  /// above.
  Future<void> process() => _serialize(_process);

  /// Kicks a pass if none is running; a kick during a pass schedules
  /// one more (the burst of appends per end collapses into it).
  void kick() {
    if (_running) {
      _rerun = true;
      return;
    }
    unawaited(_runToQuiescence());
  }

  Future<void> _runToQuiescence() async {
    _running = true;
    try {
      do {
        _rerun = false;
        await process();
      } while (_rerun);
    } finally {
      _running = false;
    }
  }

  /// The pass. Silent by design — it is background plumbing; the
  /// gated developer-mode console ([_log]) is its only voice.
  Future<void> _process() async {
    // Consent off: nothing uploads — and no enrollment poll either.
    if (await consent() == null) return;

    final hashes = await photos.photoHashesWithRunRecords();
    if (hashes.isEmpty) {
      _revocationSweepPending = false;
      return;
    }

    // No identity → never enrolled → nothing to sign with.
    final identity = await identities.load();
    if (identity == null) return;

    final appToken = await credentials.readAppToken();
    if (appToken == null) return;
    // No endpoint → nothing to send to. The URL arrives by QR (or
    // a stored override); a device that received neither has no
    // service to talk to — the pass is a no-op, not an error.
    final stored = await credentials.readEndpoint();
    if (stored == null || stored.isEmpty) return;
    final base = Uri.parse(stored);

    // The enrollment gate: a signed status poll. Unenrolled or
    // revoked devices learn it here, once, instead of per-record
    // 401/403s.
    try {
      final status = await client.enrollmentStatus(
        base: base,
        identity: identity,
        appToken: appToken,
      );
      if (status != EnrollmentStatus.approved) return;
    } on ApiException catch (error) {
      _log('upload queue: enrollment check failed: $error');
      return;
    }

    final version = await appVersion();

    // #121: screen the whole eligible backlog before any upload.
    // The model loads once for the batch and is released before the
    // network phase; the upload loop below re-checks the persisted
    // verdicts rather than running inference again.
    if (await _screenBacklog(hashes)) {
      await screener.release();
    }

    for (final hash in hashes) {
      final List<RunRecord> records;
      try {
        records = await photos.runRecords(hash);
      } on FormatException catch (error) {
        // A corrupt sidecar is loud in the console but must not
        // stall the rest of the queue.
        _log('upload queue: skipping corrupt sidecar $hash: $error');
        continue;
      }
      var dirty = false;
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        if (!_policySelects(record)) continue;
        if (record.uploadNotBefore != null &&
            record.uploadNotBefore!.isAfter(queueClock())) {
          continue;
        }

        final _Artifact? artifact;
        try {
          artifact = await _prepareArtifact(hash);
        } on Object catch (error, stack) {
          // The old _uploadOne catch: a poison artifact may be
          // transient, so back off and keep the pass moving.
          _log(
            'upload queue: artifact failed for ${record.runId}: $error\n$stack',
          );
          records[i] = record.markUploadBackoff(
            _backoff(queueClock(), record.uploadAttempts),
          );
          dirty = true;
          continue;
        }
        if (artifact == null) {
          // The sidecar outlived its photo: nothing to screen/upload.
          records[i] = record.markUploadFailed(queueClock());
          dirty = true;
          continue;
        }

        final screened = await _screenRecord(record, artifact);
        if (!identical(screened, record)) {
          records[i] = screened;
          dirty = true;
          // The verdict is durable before any upload call.
          await _checkpoint(hash, records);
        }
        if (screened.uploadScreen?.isPass != true) {
          // block, uncertain, or an invalid screener result: never
          // upload. The record is now settled for this artifact.
          continue;
        }

        // #68: consent is re-read immediately before every upload —
        // after screening too, since inference is not instantaneous.
        // A revocation mid-pass stops the very next record, and the
        // receipt riding the record is the consent current when it
        // leaves the device.
        final receipt = await consent();
        if (receipt == null) {
          // Checkpoint what already left — the sweep that follows
          // keeps uploaded markers — then stop; dropPending,
          // serialized behind this pass, owns everything that
          // remains.
          await _checkpoint(hash, records);
          await _maybeConsume(hash, records);
          return;
        }
        final outcome = await _uploadOne(
          base,
          appToken,
          identity,
          receipt,
          version,
          screened,
          artifact,
        );
        records[i] = outcome.record;
        dirty = true;
        if (!outcome.continuePass) {
          // Quota gone for the day, or the device lost its standing:
          // every further record would fail the same way.
          await _checkpoint(hash, records);
          await _maybeConsume(hash, records);
          return;
        }
      }
      if (dirty) await _checkpoint(hash, records);
      await _maybeConsume(hash, records);
    }
    if (_revocationSweepPending &&
        (await photos.photoHashesWithRunRecords()).isEmpty) {
      _revocationSweepPending = false;
    }
  }

  /// Screens every eligible record that lacks a current verdict,
  /// before the upload loop sends anything. Returns whether any
  /// inference ran, so the caller can release the model before the
  /// network phase. Artifacts are re-derived (never retained) to
  /// keep memory bounded on a large backlog.
  Future<bool> _screenBacklog(List<String> hashes) async {
    var screenedAny = false;
    for (final hash in hashes) {
      final List<RunRecord> records;
      try {
        records = await photos.runRecords(hash);
      } on FormatException {
        continue; // the upload loop logs the corrupt sidecar.
      }
      var dirty = false;
      for (var i = 0; i < records.length; i++) {
        final record = records[i];
        if (!_policySelects(record)) continue;
        if (record.uploadNotBefore != null &&
            record.uploadNotBefore!.isAfter(queueClock())) {
          continue;
        }
        final existing = record.uploadScreen;
        if (existing != null &&
            existing.isPass &&
            screener.covers(existing, artifactHash: existing.artifactHash)) {
          continue;
        }
        final _Artifact? artifact;
        try {
          artifact = await _prepareArtifact(hash);
        } on Object {
          continue; // the upload loop owns backoff for bad bytes.
        }
        if (artifact == null) continue;
        final screened = await _screenRecord(record, artifact);
        if (identical(screened, record)) continue;
        records[i] = screened;
        dirty = true;
        screenedAny = true;
      }
      if (dirty) {
        await _checkpoint(hash, records);
      }
    }
    return screenedAny;
  }

  /// Re-encodes the exact artifact the screener and upload share.
  /// Null means the sidecar outlived its photo; a decode failure
  /// throws and is handled as a transient backoff by the caller.
  Future<_Artifact?> _prepareArtifact(String contentHash) async {
    final photoBytes = await photos.get(contentHash);
    if (photoBytes == null) return null;
    final artifact = _reencodeArtifact(photoBytes, maxArtifactDimension);
    return (
      bytes: artifact.bytes,
      hash: sha256.convert(artifact.bytes).toString(),
      width: artifact.width,
      height: artifact.height,
    );
  }

  /// Returns [record] unchanged when its persisted verdict covers
  /// this exact artifact and screener version; otherwise screens and
  /// returns a copy with the new queue-local verdict. A screener
  /// that throws or returns an inconsistent result becomes
  /// `uncertain`, never an upload.
  Future<RunRecord> _screenRecord(RunRecord record, _Artifact artifact) async {
    if (screener.covers(record.uploadScreen, artifactHash: artifact.hash)) {
      return record;
    }
    final request = UploadScreenRequest(
      artifactBytes: artifact.bytes,
      artifactHash: artifact.hash,
      record: record,
      screenedAt: queueClock(),
    );
    RunUploadScreen screen;
    try {
      screen = await screener.screen(request);
    } on Object catch (error, stack) {
      _log('upload queue: screener failed for ${record.runId}: $error\n$stack');
      screen = _screenerError(request);
    }
    if (screen.schemaVersion != RunUploadScreen.currentSchemaVersion ||
        screen.screenerVersion != screener.version ||
        screen.artifactHash != artifact.hash) {
      _log('upload queue: screener returned an inconsistent result');
      screen = _screenerError(request);
    }
    return record.withUploadScreen(screen);
  }

  RunUploadScreen _screenerError(UploadScreenRequest request) =>
      RunUploadScreen(
        schemaVersion: RunUploadScreen.currentSchemaVersion,
        screenerVersion: screener.version,
        artifactHash: request.artifactHash,
        verdict: RunUploadScreenVerdict.uncertain,
        reasons: const [RunUploadScreenReason.screenerError],
        screenedAt: request.screenedAt,
      );

  Future<({RunRecord record, bool continuePass})> _uploadOne(
    Uri base,
    String appToken,
    DeviceIdentity identity,
    RunConsentReceipt receipt,
    String? version,
    RunRecord record,
    _Artifact artifact,
  ) async {
    final now = queueClock();
    try {
      final upload = record.forUpload(
        deviceId: identity.deviceId,
        appVersion: version,
        receipt: receipt,
        artifactHash: artifact.hash,
        artifactWidth: artifact.width,
        artifactHeight: artifact.height,
        artifactBytes: artifact.bytes.length,
      );
      // Deterministic bytes → a retried record is verbatim → the
      // Worker's head-first idempotency makes it a free 201.
      final recordJson = jsonEncode(upload.toJson());

      await client.uploadRun(
        base: base,
        identity: identity,
        appToken: appToken,
        recordJson: recordJson,
      );
      await client.uploadImage(
        base: base,
        identity: identity,
        appToken: appToken,
        runId: record.runId,
        bytes: artifact.bytes,
      );
      return (record: record.markUploaded(now), continuePass: true);
    } on ApiException catch (error) {
      if (_isPermanentHttpStatus(error.status)) {
        // A deterministic 4xx (bad record, missing run, payload too
        // large) will never succeed on retry. Mark it permanently
        // failed and keep the pass moving so one bad record cannot
        // starve the backlog behind it.
        _log(
          'upload queue: permanent upload failure for ${record.runId}: '
          '${error.status} $error',
        );
        return (record: record.markUploadFailed(now), continuePass: true);
      }
      if (error.status == 429) {
        // Quota: reschedule to the next UTC midnight — the Worker's
        // per-day counters reset there, which is exactly what its
        // Retry-After says.
        return (
          record: record.markUploadBackoff(_nextUtcMidnight(now)),
          continuePass: false,
        );
      }
      if (error.status == 401 || error.status == 403) {
        // Unenrolled, revoked, or a dead token generation: the pass
        // is over, the backoff keeps the next one polite.
        _log('upload queue: auth refused (${error.status}): $error');
        return (
          record: record.markUploadBackoff(
            _backoff(now, record.uploadAttempts),
          ),
          continuePass: false,
        );
      }
      // Offline or transient: exponential backoff, capped at a day.
      return (
        record: record.markUploadBackoff(_backoff(now, record.uploadAttempts)),
        continuePass: false,
      );
    } catch (error, stack) {
      // #69: anything else — a poison artifact the re-encode cannot
      // decode, a storage read error — must not stall the queue:
      // with only the ApiException catch above, every later pass
      // dies at the same record. Back it off like a transient
      // failure (it may be one) and keep the pass moving, the
      // console loud through the gate. The corrupt-sidecar skip one
      // level up is the same philosophy for unreadable sidecars.
      _log('upload queue: upload failed for ${record.runId}: $error\n$stack');
      return (
        record: record.markUploadBackoff(_backoff(now, record.uploadAttempts)),
        continuePass: true,
      );
    }
  }

  /// Persists the pass's in-memory [records]. A pass holds its list
  /// across network calls, so a record appended to the sidecar in the
  /// meantime (another recognition run on the same photo) is merged
  /// back in instead of being overwritten; the lock keeps that
  /// read-merge-write from racing the append itself.
  Future<void> _checkpoint(String contentHash, List<RunRecord> records) =>
      withRunRecordLock(contentHash, () async {
        List<RunRecord> current;
        try {
          current = await photos.runRecords(contentHash);
        } on FormatException {
          // Corrupt since the pass loaded it: nothing readable to keep.
          current = const [];
        }
        final known = {for (final record in records) record.runId};
        await photos.replaceRunRecords(contentHash, [
          ...records,
          for (final record in current)
            if (!known.contains(record.runId)) record,
        ]);
      });

  /// Consumes [hash]'s entry when nothing on its sidecar still
  /// needs the photo: every record uploaded or policy-excluded.
  /// Re-checked every pass, so a kill between an upload and its
  /// consumption converges on the next pass (the checkpointed
  /// markers are the state). An empty sidecar is consumed too —
  /// nothing references nothing.
  Future<void> _maybeConsume(String hash, List<RunRecord> records) async {
    if (!await consumeResolved()) return;
    if (!records.every(_isResolved)) return;
    if (!await onConsumed(hash)) return;
    await photos.delete(hash);
  }

  /// A record the pass will never select again: already uploaded,
  /// or clean and outside the deterministic ~10% subsample. Either
  /// way its photo has no future — the entry can go. A permanent
  /// failure is different: it stays on disk as a dead letter for
  /// diagnosis, but is never selected for upload.
  bool _isResolved(RunRecord record) =>
      !record.uploadFailedPermanently && !_policySelects(record);

  /// A non-pass verdict from the current screener settles this
  /// record: it must never upload, and it is no longer backlog work.
  /// A stale verdict from an older screener/model does not settle it
  /// — the pass re-assesses it.
  bool _screenSettled(RunRecord record) {
    final screen = record.uploadScreen;
    return screen != null &&
        !screen.isPass &&
        screener.covers(screen, artifactHash: screen.artifactHash);
  }

  /// The upload policy (#44): interesting runs always upload; clean
  /// runs (pure agreement) subsample to ~10% — the true negatives
  /// that guard against regression.
  bool _policySelects(RunRecord record) {
    if (record.uploadedAt != null) return false; // already gone.
    // A deterministic 4xx (or missing photo) is permanent: retrying
    // cannot help, and selecting it would stall the records behind it.
    if (record.uploadFailedPermanently) return false;
    // A current block/uncertain verdict is final for this artifact.
    if (_screenSettled(record)) return false;
    // #62/#63's verdict events (#63's field telemetry): a layout
    // mismatch (the abort the check caught), a selection the user
    // answered, or a seam relax — the field-failure runs the
    // flywheel most wants to see.
    final layoutMismatch =
        record.layoutChecks?.any(
          (check) => check.verdict == RunLayoutCheckVerdict.mismatch,
        ) ??
        false;
    final selection = record.selection;
    final selectionEvent =
        selection != null &&
        (selection.ambiguous ||
            selection.relaxed ||
            selection.userPick != null);
    final interesting =
        record.calibration.autoFailed ||
        record.calibration.redone ||
        layoutMismatch ||
        selectionEvent ||
        record.candidates.any(
          (candidate) =>
              candidate.outcome == RunCandidateOutcome.moved ||
              candidate.outcome == RunCandidateOutcome.dismissed,
        ) ||
        // `missed`: arrows the recognizer never proposed
        // (candidateIndex null in the contract's taxonomy).
        record.arrows.any((arrow) => arrow.candidateIndex == null);
    if (interesting) return true;
    // Deterministic subsample: the same runId always lands on the
    // same side, so retries and re-passes are stable.
    final digest = sha256.convert(utf8.encode(record.runId)).bytes;
    return digest[0] < 26; // ~10.2% of the byte range.
  }

  /// Runs [action] as a local identity/backlog boundary (#143).
  ///
  /// Start fresh must not let the old identity's pending records
  /// ride the replacement identity. The whole reset is serialized
  /// with queue passes, and both sides of the identity change are
  /// swept: records that existed before the boundary — including
  /// any appended while the reset is in flight — are stripped, while
  /// uploaded markers and local sessions/scores are preserved. The
  /// action is the caller's `forget()` + `ensure()`.
  Future<T> resetBacklog<T>(Future<T> Function() action) =>
      _serialize(() async {
        await _dropPending();
        try {
          return await action();
        } finally {
          // Anything appended during the reset is still pre-boundary
          // material; the replacement identity must not inherit it.
          await _dropPending();
        }
      });

  /// Consent revoked (#44): not-yet-uploaded entries drop — records
  /// collected under the revoked consent never ride a later consent
  /// act. Uploaded markers stay set: delete-my-data is the erasure
  /// path for what already left the device.
  ///
  /// With consumption on (the share-backlog retention), revocation
  /// strips every not-yet-uploaded record immediately. Photos whose
  /// rows are gone are deleted; a photo still referenced by the live
  /// end keeps its bytes until the end changes, then
  /// [retryDeferredConsumption] consumes it. The keep-photos switch
  /// holds the raw material here as everywhere else, falling back to
  /// the marker filter above it.
  ///
  /// Serialized with passes (#68): called while a pass is
  /// mid-flight — the settings screen's revoke-then-drop sequence —
  /// it waits. The pass stops at its next consent read, then the
  /// sweep owns the backlog with no checkpoint racing it back.
  Future<void> dropPending() => _serialize(_dropPending);

  /// Retries the file-consumption half of a revocation sweep after
  /// the live end changes. The records were already stripped when
  /// the sweep found the photo held; only the bytes remain. With
  /// consent back on, the normal pass owns consumption (and must
  /// not strip pending records), so it is kicked instead.
  Future<void> retryDeferredConsumption() =>
      _serialize(_retryDeferredConsumption);

  Future<void> _retryDeferredConsumption() async {
    if (!_revocationSweepPending) return;
    if (await consent() != null) {
      // Keep the flag armed until the normal pass has drained the
      // backlog; a live end can still hold the bytes.
      kick();
      return;
    }
    await _dropPending();
  }

  Future<void> _dropPending() async {
    _revocationSweepPending = true;
    final consume = await consumeResolved();
    var heldByLiveEnd = false;
    for (final hash in await photos.photoHashesWithRunRecords()) {
      final List<RunRecord> records;
      try {
        records = await photos.runRecords(hash);
      } on FormatException {
        continue;
      }
      if (consume) {
        if (await onConsumed(hash)) {
          await photos.delete(hash);
        } else {
          // The live end still needs the bytes. Strip the pending
          // records anyway: they must never ride a later consent
          // act. The file waits for retryDeferredConsumption().
          heldByLiveEnd = true;
          await _stripPending(hash, records);
        }
        continue;
      }
      await _stripPending(hash, records);
    }
    _revocationSweepPending = consume && heldByLiveEnd;
  }

  /// Drops never-uploaded records from [hash]'s sidecar, preserving
  /// uploaded markers (delete-my-data is their erasure path).
  Future<void> _stripPending(String hash, List<RunRecord> records) async {
    final kept = [
      for (final record in records)
        if (record.uploadedAt != null) record,
    ];
    if (kept.length != records.length) {
      await photos.replaceRunRecords(hash, kept);
    }
  }
}

/// 4xx statuses that a retry cannot fix. 401/403 are auth/enrollment
/// state (backoff and re-check), 429 is quota (reschedule).
bool _isPermanentHttpStatus(int status) =>
    status >= 400 &&
    status < 500 &&
    status != 401 &&
    status != 403 &&
    status != 429;

DateTime _backoff(DateTime now, int attempts) {
  final exponent = math.min(attempts, 12); // caps at ~34h → a day.
  final delay = Duration(seconds: 30 * (1 << exponent));
  return now.add(delay);
}

DateTime _nextUtcMidnight(DateTime now) {
  final next = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).add(const Duration(days: 1));
  return next.toLocal();
}

/// The 1024-px artifact: bytes plus dimensions, from one encode —
/// the record's `photo.artifact*` fields describe exactly these
/// bytes, and the image PUT sends them verbatim.
({Uint8List bytes, int width, int height}) _reencodeArtifact(
  Uint8List photoBytes,
  int maxDimension,
) => processArtifact(photoBytes, maxDimension: maxDimension);

extension _RunRecordUploadOps on RunRecord {
  /// The sidecar copy with a fresh queue-local screening verdict.
  /// All contract and queue-local fields survive.
  RunRecord withUploadScreen(RunUploadScreen screen) => RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    deviceId: deviceId,
    appVersion: appVersion,
    consent: consent,
    uploadedAt: uploadedAt,
    uploadAttempts: uploadAttempts,
    uploadNotBefore: uploadNotBefore,
    uploadFailedPermanently: uploadFailedPermanently,
    uploadScreen: screen,
    engine: engine,
    photo: photo,
    calibration: calibration,
    candidates: candidates,
    arrows: arrows,
    layoutChecks: layoutChecks,
    selection: selection,
    context: context,
  );

  /// The uploaded copy: the contract fields filled, the queue-local
  /// markers stripped — retries must be byte-identical for
  /// idempotency, and the local state never leaves the device.
  RunRecord forUpload({
    required String deviceId,
    required String? appVersion,
    required RunConsentReceipt receipt,
    required String artifactHash,
    required int artifactWidth,
    required int artifactHeight,
    required int artifactBytes,
  }) => RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    deviceId: deviceId,
    appVersion: appVersion,
    consent: receipt,
    engine: engine,
    photo: RunPhoto(
      contentHash: photo.contentHash,
      width: photo.width,
      height: photo.height,
      artifactHash: artifactHash,
      artifactWidth: artifactWidth,
      artifactHeight: artifactHeight,
      artifactBytes: artifactBytes,
    ),
    calibration: calibration,
    candidates: candidates,
    arrows: arrows,
    layoutChecks: layoutChecks,
    selection: selection,
    context: context,
  );

  RunRecord markUploaded(DateTime at) => RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    deviceId: deviceId,
    appVersion: appVersion,
    consent: consent,
    uploadedAt: at,
    uploadAttempts: 0,
    uploadFailedPermanently: false,
    uploadScreen: uploadScreen,
    engine: engine,
    photo: photo,
    calibration: calibration,
    candidates: candidates,
    arrows: arrows,
    layoutChecks: layoutChecks,
    selection: selection,
    context: context,
  );

  RunRecord markUploadFailed(DateTime at) => RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    deviceId: deviceId,
    appVersion: appVersion,
    consent: consent,
    uploadAttempts: uploadAttempts + 1,
    uploadNotBefore: _backoff(at, uploadAttempts + 1),
    uploadFailedPermanently: true,
    uploadScreen: uploadScreen,
    engine: engine,
    photo: photo,
    calibration: calibration,
    candidates: candidates,
    arrows: arrows,
    layoutChecks: layoutChecks,
    selection: selection,
    context: context,
  );

  RunRecord markUploadBackoff(DateTime notBefore) => RunRecord(
    runId: runId,
    recordedAt: recordedAt,
    deviceId: deviceId,
    appVersion: appVersion,
    consent: consent,
    uploadAttempts: uploadAttempts + 1,
    uploadNotBefore: notBefore,
    uploadFailedPermanently: uploadFailedPermanently,
    uploadScreen: uploadScreen,
    engine: engine,
    photo: photo,
    calibration: calibration,
    candidates: candidates,
    arrows: arrows,
    layoutChecks: layoutChecks,
    selection: selection,
    context: context,
  );
}
