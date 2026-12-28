import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../app_info.dart';
import '../db/database.dart';
import '../db/repository.dart';
import '../domain/equipment.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/session.dart';
import '../photos/photo_processing.dart';
import '../photos/photo_store.dart';
import '../photos/run_record.dart';
import '../service/admin_credentials.dart';
import '../service/collection_client.dart';
import '../service/device_identity.dart';
import '../service/upload_queue.dart';
import '../service/upload_screener.dart';
import 'settings_controller.dart';

/// The app database; drift-backed.
final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase());

/// The persistence seam: drift today, fakes in widget tests, a sync
/// backend someday (docs/DESIGN.md).
final repositoryProvider = Provider<SessionRepository>(
  (ref) => DriftSessionRepository(ref.watch(databaseProvider)),
);

/// The session-lifetime transient store — one instance for the
/// app's life, so the durability upgrade below can flush it.
final transientPhotoStoreProvider = Provider<TransientPhotoStore>(
  (_) => TransientPhotoStore(),
);

/// Content-addressed photo storage; local files today, a remote
/// backup backend someday. The base directory resolves lazily.
///
/// Where photos live (2026-12-19 privacy decision: photos exist on
/// device only to share or to debug): on disk when the user
/// consented to the recognition-data program (the photos are the
/// upload backlog) or flipped the developer keep-photos switch
/// (recognition debugging wants the raw material); otherwise in
/// memory for the session, dying with the process — nothing ever
/// touches disk without one of the two. The capture and scoring
/// flows are unchanged: the photo-scoring UI already falls back to
/// the face view when bytes are missing, so the one loss is
/// resuming an interrupted end's photo scoring after a process kill
/// (accepted with the decision).
///
/// The durability upgrade drains the transient store into the local
/// one (unawaited — a few file writes behind the swap), so flipping
/// consent or the switch mid-session keeps the photo being looked
/// at. The downgrade persists deliberately: files already on disk
/// stay (auto-deleting data on a settings toggle would be
/// surprising) — deleteSession sweeps them with their sessions.
final photoStoreProvider = Provider<PhotoStore>((ref) {
  final settings = ref.watch(settingsProvider).value;
  final durable =
      (settings?.recognitionDataConsent ?? false) ||
      (settings?.keepPhotosOnDevice ?? false);
  if (!durable) return ref.watch(transientPhotoStoreProvider);
  final local = LocalPhotoStore(getApplicationDocumentsDirectory);
  final transient = ref.read(transientPhotoStoreProvider);
  if (transient.isNotEmpty) {
    unawaited(transient.drainInto(local));
  }
  return local;
});

/// The durable photo backlog — always local, never gated. The
/// upload queue is a backlog processor: it only ever acts while
/// consent is on (when the gated store above *is* this directory),
/// but its cleanup paths — consumption, revocation's dropPending —
/// must reach the files even after a consent flip has swapped the
/// UI's store to the transient one. Widget tests override this
/// seam alongside [photoStoreProvider].
final durablePhotoStoreProvider = Provider<PhotoStore>(
  (ref) => LocalPhotoStore(getApplicationDocumentsDirectory),
);

/// The on-device screening backend (#121). Lazy: the model loads
/// only when the queue first has a selected record, so app startup
/// and local-only scoring pay nothing.
final uploadScreenerProvider = Provider<UploadScreener>((ref) {
  final screener = EvidenceUploadScreener(
    people: EfficientDetPersonPresenceDetector(),
  );
  ref.onDispose(() => unawaited(screener.dispose()));
  return screener;
});

/// The upload queue (#44) over the app's real seams: the consent
/// receipt read fresh per pass (revocation stops it without a
/// restart), the app version the About section shows, and the
/// credential store's endpoint/token resolution (stored override →
/// baked token → official default). Consumption (2026-12-19): the
/// share-backlog retention deletes fully-resolved entries, rows
/// before files, held by the developer keep-photos switch.
final uploadQueueProvider = Provider<UploadQueue>((ref) {
  final queue = UploadQueue(
    photos: ref.watch(durablePhotoStoreProvider),
    client: ref.watch(collectionClientProvider),
    identities: ref.watch(deviceIdentityProvider),
    credentials: ref.watch(adminCredentialStoreProvider),
    screener: ref.watch(uploadScreenerProvider),
    // The consent policy lives on AppSettings (#67): off, not yet
    // granted, or agreed to a superseded text version all read as
    // null here — the whole pass is a no-op until the user
    // re-agrees to the current terms.
    consent: () async =>
        (await ref.read(settingsProvider.future)).consentReceipt,
    // #72: the queue's console voice rides the developer-mode gate —
    // debugPrint is not stripped from release builds.
    verboseLogging: () =>
        ref.read(settingsProvider).value?.developerMode ?? false,
    appVersion: () async =>
        appVersionString(await ref.read(packageInfoProvider.future)),
    consumeResolved: () async =>
        !(await ref.read(settingsProvider.future)).keepPhotosOnDevice,
    onConsumed: (contentHash) async {
      // Rows before files (the deleteSession invariant), and the
      // live end's row holds the entry — the same gallery photo
      // re-picked for a new end is one content-addressed entry
      // (byte-identical, so one hash) the user may still be
      // scoring. A nonzero remainder answer holds the files.
      final session = ref.read(sessionProvider);
      return await ref
              .read(repositoryProvider)
              .deletePhotosByHash(
                contentHash,
                exceptEndId: session?.currentEndId,
              ) ==
          0;
    },
  );
  // A revocation sweep can strip an entry's pending records while
  // the live end still holds its photo. Retry the file half when
  // the end changes (or the session parks); the queue no-ops unless
  // a sweep is actually pending.
  ref.listen<String?>(
    sessionProvider.select((session) => session?.currentEndId),
    (previous, next) {
      if (previous == next) return;
      unawaited(queue.retryDeferredConsumption());
    },
  );
  return queue;
});

/// Whether the target section scores on the end's photo (when one is
/// attached) instead of the painted face. Persists across ends; the
/// view falls back to the painted face whenever the current end has
/// no photo.
class PhotoScoringModeController extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool value) => state = value;
}

final photoScoringProvider = NotifierProvider<PhotoScoringModeController, bool>(
  PhotoScoringModeController.new,
);

/// Free practice's Next presses (#106), as a monotonic counter.
/// The end panel bumps it instead of declaring directly when a
/// photo run is live: the photo view sees the bump while it is
/// still mounted (the declare would unmount it — the new end has
/// no photo yet), finalizes its run with `endCompleted: true`,
/// and calls back `onEndDeclared`, which declares for real. The
/// counter never resets; consumers edge-detect.
class FreeEndDeclaresController extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state += 1;
}

final freeEndDeclaresProvider =
    NotifierProvider<FreeEndDeclaresController, int>(
      FreeEndDeclaresController.new,
    );

/// Decoded photo bytes by content hash (the viewer and the
/// photo-scoring view read through this).
final endPhotoBytesProvider = FutureProvider.autoDispose
    .family<Uint8List?, String>((ref, contentHash) {
      return ref.watch(photoStoreProvider).get(contentHash);
    });

/// Photo attachment state of the end currently being shot — the
/// capture button reflects it.
final currentEndPhotoProvider = StreamProvider<EndPhoto?>((ref) {
  final session = ref.watch(sessionProvider);
  if (session == null) return const Stream.empty();
  return ref.watch(repositoryProvider).watchPhotoForEnd(session.currentEndId);
});

/// The equipment library, straight from the database.
final equipmentProfilesProvider = StreamProvider<List<EquipmentProfile>>(
  (ref) => ref.watch(repositoryProvider).watchEquipment(),
);

/// Session history, newest first.
final sessionSummariesProvider = StreamProvider<List<SessionSummary>>(
  (ref) => ref.watch(repositoryProvider).watchSessionSummaries(),
);

/// All stored sessions, in full, for cross-session comparison —
/// stats trends, and the round summary's personal-best countback
/// (#19). Auto-dispose: the list reloads on every visit, so
/// deletions and new sessions are reflected instead of surviving
/// from the first load until an app restart.
final allSessionsProvider = FutureProvider.autoDispose<List<ScoringSession>>((
  ref,
) async {
  return ref.watch(repositoryProvider).loadAllSessions();
});

/// The active session; null while on the start screen.
final sessionProvider = NotifierProvider<SessionController, ScoringSession?>(
  SessionController.new,
);

/// How arrows are entered on the scoring screen. A preference, not
/// session state — it survives screen and session switches.
enum InputMode { pad, target }

class InputModeController extends Notifier<InputMode> {
  @override
  InputMode build() => InputMode.pad;

  void toggle() =>
      state = state == InputMode.pad ? InputMode.target : InputMode.pad;

  void use(InputMode mode) => state = mode;
}

final inputModeProvider = NotifierProvider<InputModeController, InputMode>(
  InputModeController.new,
);

class SessionController extends Notifier<ScoringSession?> {
  @override
  ScoringSession? build() => null;

  void startRound(
    RoundDefinition round, {
    EquipmentProfile? equipment,
    int practiceEnds = 0,
    int practiceArrowsPerEnd = 3,
    bool lineBreaker = true,
    bool? xRing,
    bool autoBeginScoring = false,
  }) {
    state = ScoringSession.forRound(
      round,
      id: _newId(),
      equipment: equipment,
      practiceEnds: practiceEnds,
      practiceArrowsPerEnd: practiceArrowsPerEnd,
      lineBreaker: lineBreaker,
      xRing: xRing,
      autoBeginScoring: autoBeginScoring,
    );
    _persist();
  }

  void startFreePractice(
    FreePracticeSpec spec, {
    EquipmentProfile? equipment,
    bool lineBreaker = true,
    bool? xRing,
  }) {
    state = ScoringSession.forFreePractice(
      spec,
      id: _newId(),
      equipment: equipment,
      lineBreaker: lineBreaker,
      xRing: xRing,
    );
    _persist();
    // The setup sheet pre-fills with the last setup actually shot —
    // fire-and-forget like the session write: the session starts
    // regardless, and a failed preference write is only a lost
    // convenience.
    unawaited(
      ref
          .read(settingsProvider.notifier)
          .setLastFreePractice(
            faceId: spec.face.id,
            distanceM: spec.distanceM,
            // The slider position: 0 is the unlimited choice.
            arrowsPerEnd: spec.arrowsPerEnd ?? 0,
          )
          .catchError((error, stack) {
            if (ref.read(settingsProvider).value?.developerMode ?? false) {
              debugPrint(
                'free-practice preference persist failed: '
                '$error\n$stack',
              );
            }
          }),
    );
  }

  void addArrow(
    int value, {
    bool isX = false,
    int spot = 0,
    double? x,
    double? y,
    ArrowSource source = ArrowSource.manual,
    String? engine,
  }) {
    final session = state;
    if (session == null) return;
    state = session.addArrow(
      ScoredArrow(
        value: value,
        isX: isX,
        spot: spot,
        x: x,
        y: y,
        source: source,
        engine: engine,
      ),
    );
    _persist();
  }

  void undo() {
    final session = state;
    if (session == null) return;
    state = session.undo();
    _persist();
  }

  /// Declares the free-practice end over (#106): the Next
  /// button's domain half. When a photo run is live, the scoring
  /// screen bumps [freeEndDeclaresProvider] instead — the photo
  /// view finalizes its run first, then routes back here through
  /// its `onEndDeclared` callback, so the record's endCompleted
  /// is honest and the declare happens with the run closed.
  void declareEnd() {
    final session = state;
    if (session == null) return;
    state = session.declareEnd();
    _persist();
  }

  /// The explicit practice→scoring transition.
  void beginScoring({required bool faceChanged}) {
    final session = state;
    if (session == null) return;
    state = session.beginScoring(faceChanged: faceChanged);
    _persist();
  }

  /// Parks the live session (#105): the stored session stays —
  /// history lists unfinished rounds with one-tap resume, while
  /// complete and explicitly ended sessions reopen in their
  /// read-only summary — and the app returns to the start screen.
  /// The system back gesture parks the same way.
  void parkSession() => state = null;

  /// Ends the session for good (#164): the score is preserved, but
  /// no further arrows or transitions are accepted. The session
  /// stays open in its read-only summary; history and statistics
  /// remain available after parking. Back/park is the resumable
  /// path — this is the final one.
  void endSession() {
    final session = state;
    if (session == null || session.ended) return;
    state = session.end();
    _persist();
  }

  /// Records fresh paper from the next arrowless end: hole tracking
  /// resets there, and the run records' corpus-quality flag follows.
  void markNewFace() {
    final session = state;
    if (session == null) return;
    state = session.markNewFace();
    _persist();
  }

  /// The capture pipeline (docs/DESIGN.md): pick → downscale + EXIF
  /// strip → content-addressed store → row for the current end. A
  /// cancelled pick is a no-op; a confirmed capture opens photo
  /// scoring right away — nobody photographs an end they do not want
  /// to score on. A failure anywhere in the pipeline is *reported*
  /// ([PhotoCaptureFailed]), never swallowed: "nothing happened"
  /// without a reason is unfalsifiable from the outside.
  ///
  /// [replacing] is what the end already carries, supplied by the
  /// caller: when the new photo differs, the result is
  /// [PhotoReplaced] (#111) so the swap can be said out loud.
  Future<PhotoCaptureResult> capturePhoto(
    ImageSource source, {
    EndPhoto? replacing,
  }) async {
    final session = state;
    if (session == null) return const PhotoPickCancelled();
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(
        source: source,
        // The ingestion bound at the source (#71): the platform
        // scales before the bytes ever reach Dart — a bit above
        // the store's 1600-px cap so the app's own pipeline stays
        // the authoritative resizer, with photo_processing's caps
        // as the enforcement backstop behind it.
        maxWidth: 2048,
        maxHeight: 2048,
        // The JPEG request, made explicit (#23): both platforms
        // re-encode HEIC picks through their image codecs when
        // resize/quality parameters are set (Android's resizer
        // decodes and re-encodes; iOS maps unknown types to JPEG
        // data) — the pure-Dart pipeline cannot decode HEIC, so
        // the conversion must happen at the pick. The residual
        // unreachable case: a device whose platform decoder cannot
        // read the file hands back original bytes, which fail
        // loudly with the capture-failure report.
        imageQuality: 92,
      );
    } on Object catch (error, stack) {
      return _captureFailed(error, stack);
    }
    if (picked == null) return const PhotoPickCancelled();
    final Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } on Object catch (error, stack) {
      // The pick itself can fail on read — same reporting contract
      // as the pipeline below, never a thrown surprise.
      return _captureFailed(error, stack);
    }
    return _attachProcessedPhoto(session, bytes, replacing: replacing);
  }

  /// The in-app capture door (#117): JPEG bytes straight from the
  /// capture screen — no picker, no file round-trip. The same
  /// pipeline from processPhoto on, the same result types (the
  /// #111 replacement note rides along).
  Future<PhotoCaptureResult> capturePhotoBytes(
    Uint8List bytes, {
    EndPhoto? replacing,
  }) async {
    final session = state;
    if (session == null) return const PhotoPickCancelled();
    return _attachProcessedPhoto(session, bytes, replacing: replacing);
  }

  /// The shared tail of both capture doors (#117): bytes →
  /// processPhoto → content-addressed store → row for the current
  /// end → photo scoring open. The swap report (#111) rides the
  /// result; what the end carried arrives from the caller — reading
  /// the end-photo provider from in here would be circular (it
  /// watches this controller's own state).
  Future<PhotoCaptureResult> _attachProcessedPhoto(
    ScoringSession session,
    Uint8List bytes, {
    EndPhoto? replacing,
  }) async {
    var replaced = false;
    try {
      final processed = processPhoto(bytes);
      final contentHash = await ref.read(photoStoreProvider).put(processed);
      await ref
          .read(repositoryProvider)
          .attachPhotoToEnd(
            endId: session.currentEndId,
            contentHash: contentHash,
            capturedAt: DateTime.now(),
          );
      // The swap is real only when the photo differs — identical
      // bytes hash identically and nothing moved.
      replaced = replacing != null && replacing.contentHash != contentHash;
    } on Object catch (error, stack) {
      return _captureFailed(error, stack);
    }
    ref.read(photoScoringProvider.notifier).setEnabled(true);
    // Photo scoring lives in the target input mode.
    ref.read(inputModeProvider.notifier).use(InputMode.target);
    return replaced ? const PhotoReplaced() : const PhotoAttached();
  }

  PhotoCaptureFailed _captureFailed(Object error, StackTrace stack) {
    if (ref.read(settingsProvider).value?.developerMode ?? false) {
      debugPrint('photo capture failed: $error\n$stack');
    }
    return PhotoCaptureFailed(error, stack);
  }

  /// Appends a finalized run record to its photo's sidecar (M0
  /// corpus capture) and kicks the upload queue (#44): recording
  /// follows consent, and a consented device's fresh sidecar is the
  /// queue's next work. Recording must never disturb scoring:
  /// failures are logged in developer mode and swallowed.
  Future<void> appendRunRecord(RunRecord record) async {
    try {
      await ref
          .read(photoStoreProvider)
          .appendRunRecord(record.photo.contentHash, record);
      ref.read(uploadQueueProvider).kick();
    } on Object catch (error, stack) {
      if (ref.read(settingsProvider).value?.developerMode ?? false) {
        debugPrint('run-record append failed: $error\n$stack');
      }
    }
  }

  /// Loads a stored session into the active slot: incomplete rounds
  /// resume exactly where they stopped; complete and explicitly
  /// ended sessions reopen in the read-only summary — the phase
  /// machine picks the right screen.
  Future<void> openSession(String id) async {
    final session = await ref.read(repositoryProvider).loadSession(id);
    if (session != null) state = session;
  }

  /// Deletes a stored session for good: rows first (one
  /// transaction), then the photo files the delete orphaned — rows
  /// before files, so a crash mid-way can at worst leave an
  /// unreferenced file, never a row pointing at nothing. Deleting
  /// the open session closes it.
  Future<void> deleteSession(String id) async {
    final orphanedHashes = await ref.read(repositoryProvider).deleteSession(id);
    final photoStore = ref.read(photoStoreProvider);
    for (final hash in orphanedHashes) {
      await photoStore.delete(hash);
    }
    if (state?.id == id) state = null;
  }

  /// Restarts the round from scratch as a *new* session (the previous
  /// attempt stays in the database), keeping equipment, practice
  /// configuration and the scoring rules.
  void restartRound() {
    final session = state;
    final round = session?.round;
    if (session == null || round == null) return;
    state = ScoringSession.forRound(
      round,
      id: _newId(),
      equipment: session.equipment,
      practiceEnds: session.practiceEndsTotal,
      practiceArrowsPerEnd: session.practiceArrowsPerEnd,
      lineBreaker: session.lineBreaker,
      xRing: session.xRing,
      autoBeginScoring: session.autoBeginScoring,
    );
    _persist();
  }

  // -- Internals ----------------------------------------------------------

  /// Sessions are synced to the database after every mutation; the
  /// write is small (a reconcile of one session's rows), so
  /// fire-and-forget with error logging keeps the UI snappy.
  void _persist() {
    final session = state;
    if (session == null) return;
    unawaited(
      ref.read(repositoryProvider).syncSession(session).catchError((
        error,
        stack,
      ) {
        if (ref.read(settingsProvider).value?.developerMode ?? false) {
          debugPrint('session persist failed: $error\n$stack');
        }
      }),
    );
  }

  /// Session identity: UUIDs per docs/DESIGN.md ("Sync-friendly
  /// identity"), so a future sync backend never has to re-key.
  String _newId() => const Uuid().v4();
}

/// What a capture attempt did — the caller turns failures into user
/// feedback instead of leaving "nothing happened" to guesswork.
sealed class PhotoCaptureResult {
  const PhotoCaptureResult();
}

/// The photo was processed, stored and attached to the end, and photo
/// scoring opened on it.
class PhotoAttached extends PhotoCaptureResult {
  const PhotoAttached();
}

/// The photo was processed, stored and attached to the end —
/// replacing one already attached there (#111). The swap is bounded:
/// the end's scores live on the end, the run records on each photo's
/// sidecar by hash — but the caller says it happened rather than
/// leaving a mid-session surprise to guesswork.
class PhotoReplaced extends PhotoCaptureResult {
  const PhotoReplaced();
}

/// The user closed the camera or picker without confirming a picture.
/// Not an error — a no-op.
class PhotoPickCancelled extends PhotoCaptureResult {
  const PhotoPickCancelled();
}

/// The pipeline failed. The error and stack trace ride along so the
/// UI can explain itself (verbosely, when diagnostics are on).
class PhotoCaptureFailed extends PhotoCaptureResult {
  const PhotoCaptureFailed(this.error, this.stackTrace);

  final Object error;
  final StackTrace stackTrace;
}
