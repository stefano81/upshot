/// The upload queue (#44) against fakes: the end-to-end pass
/// (record + image, hash-verified, checkpointed), the resume-after-
/// kill, the gates (consent, enrollment), the upload policy
/// (interesting always, clean ~10%), quota backoff to UTC midnight,
/// and revocation's pending-drop. The identity service runs real
/// Ed25519 over a fake store; the artifact pipeline runs on a real
/// (tiny) JPEG.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/service/transport.dart';
import 'package:upshot/service/upload_queue.dart';
import 'package:upshot/service/upload_screener.dart';

class _FakePhotoStore implements PhotoStore {
  final stored = <String, Uint8List>{};
  final runRecordsByHash = <String, List<RunRecord>>{};
  final runRecordsErrors = <String, Exception>{};

  @override
  Future<String> put(Uint8List bytes) async {
    final hash = sha256.convert(bytes).toString();
    stored[hash] = bytes;
    return hash;
  }

  @override
  Future<Uint8List?> get(String contentHash) async => stored[contentHash];

  @override
  Future<void> delete(String contentHash) async {
    stored.remove(contentHash);
    runRecordsByHash.remove(contentHash);
  }

  @override
  Future<void> clear() async {
    stored.clear();
    runRecordsByHash.clear();
    runRecordsErrors.clear();
  }

  @override
  Future<bool> exists(String contentHash) async =>
      stored.containsKey(contentHash);

  @override
  Future<void> appendRunRecord(String contentHash, RunRecord record) async =>
      runRecordsByHash.putIfAbsent(contentHash, () => []).add(record);

  @override
  Future<void> replaceRunRecords(
    String contentHash,
    List<RunRecord> records,
  ) async => runRecordsByHash[contentHash] = List.of(records);

  @override
  Future<List<RunRecord>> runRecords(String contentHash) async {
    final error = runRecordsErrors[contentHash];
    if (error != null) throw error;
    return List.of(runRecordsByHash[contentHash] ?? const []);
  }

  @override
  Future<List<String>> photoHashesWithRunRecords() async =>
      runRecordsByHash.keys.toList();
}

class _FakeClient extends CollectionClient {
  _FakeClient() : super(client: _NoClient());

  final uploadRunBodies = <String>[];
  final uploadImageBytes = <(String runId, Uint8List bytes)>[];
  EnrollmentStatus status = EnrollmentStatus.approved;
  ApiException? runFailure;
  ApiException? imageFailure;

  /// Test hooks: awaited inside the upload calls before the bodies
  /// record, so a test can observe ordering or park a pass mid-flight.
  Future<void> Function()? beforeUploadRun;
  Future<void> Function()? beforeUploadImage;

  @override
  Future<EnrollmentStatus> enrollmentStatus({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
  }) async => status;

  @override
  Future<void> uploadRun({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    required String recordJson,
  }) async {
    if (beforeUploadRun != null) await beforeUploadRun!();
    uploadRunBodies.add(recordJson);
    if (runFailure != null) throw runFailure!;
  }

  @override
  Future<void> uploadImage({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    required String runId,
    required Uint8List bytes,
  }) async {
    if (beforeUploadImage != null) await beforeUploadImage!();
    if (imageFailure != null) throw imageFailure!;
    uploadImageBytes.add((runId, bytes));
  }
}

class _NoClient implements http.Client {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('the fake client must not hit a transport');
}

class _FakeCredentials implements AdminCredentialStore {
  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  _FakeCredentials({this.appToken});

  final String? appToken;

  @override
  Future<String?> readAppToken() async => appToken;
  @override
  Future<void> writeAppToken(String? token) async {}
  @override
  Future<String?> readToken() async => null;
  @override
  Future<void> writeToken(String? token) async {}
  @override
  Future<String?> readEndpoint() async => 'https://svc.example';
  @override
  Future<void> writeEndpoint(String? endpoint) async {}
  @override
  Future<bool> readAdminVerified() async => false;
  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

class _FakeIdentityStore implements DeviceIdentityStore {
  _FakeIdentityStore();

  Uint8List? seed;

  @override
  Future<Uint8List?> readSeed() async => seed;
  @override
  Future<void> writeSeed(Uint8List seed) async => this.seed = seed;
  @override
  Future<void> clear() async => seed = null;
}

class _FakeScreener implements UploadScreener {
  _FakeScreener();

  RunUploadScreenVerdict verdict = RunUploadScreenVerdict.pass;
  @override
  final String version = 'fake-screener-v1';
  Object? error;
  List<UploadScreenRequest>? calls;
  RunUploadScreen Function(UploadScreenRequest request)? onScreen;
  int releases = 0;

  @override
  bool covers(RunUploadScreen? screen, {required String artifactHash}) =>
      screen != null &&
      screen.schemaVersion == RunUploadScreen.currentSchemaVersion &&
      screen.screenerVersion == version &&
      screen.artifactHash == artifactHash;

  @override
  Future<RunUploadScreen> screen(UploadScreenRequest request) async {
    calls?.add(request);
    if (error != null) return Future.error(error!);
    final custom = onScreen?.call(request);
    if (custom != null) return custom;
    return _screenResult(request, verdict: verdict, version: version);
  }

  @override
  Future<void> release() async {
    releases++;
  }

  @override
  Future<void> dispose() async {}
}

RunUploadScreen _screenResult(
  UploadScreenRequest request, {
  RunUploadScreenVerdict verdict = RunUploadScreenVerdict.pass,
  String version = 'fake-screener-v1',
  List<RunUploadScreenReason>? reasons,
  double? personScore,
}) => RunUploadScreen(
  schemaVersion: RunUploadScreen.currentSchemaVersion,
  screenerVersion: version,
  artifactHash: request.artifactHash,
  verdict: verdict,
  reasons:
      reasons ??
      switch (verdict) {
        RunUploadScreenVerdict.pass => const [],
        RunUploadScreenVerdict.block => const [
          RunUploadScreenReason.personDetected,
        ],
        RunUploadScreenVerdict.uncertain => const [
          RunUploadScreenReason.screenerError,
        ],
      },
  screenedAt: request.screenedAt,
  personScore:
      personScore ?? (verdict == RunUploadScreenVerdict.pass ? 0 : 0.9),
);

/// A real, tiny JPEG — the artifact pipeline must decode it.
Uint8List _tinyPhoto() {
  final image = Image(width: 64, height: 48);
  fill(image, color: ColorRgb8(200, 180, 60));
  return encodeJpg(image);
}

/// Larger than the 1024-px upload cap, so the screening/upload
/// artifact must be the resized bytes, not the stored original.
Uint8List _largePhoto() {
  final image = Image(width: 1600, height: 1200);
  fill(image, color: ColorRgb8(40, 120, 180));
  return encodeJpg(image);
}

/// A minimal valid record; [runId] and interestingness vary per
/// test. The shape mirrors the queue-local sidecar form (no
/// deviceId/consent — the queue fills those).
RunRecord _record(
  String runId, {
  bool interesting = true,
  List<RunLayoutCheck>? layoutChecks,
  RunSelection? selection,
}) => RunRecord(
  runId: runId,
  recordedAt: DateTime.utc(2026, 12, 18, 10),
  engine: const RunEngine(id: 'peak', paramsVersion: 1),
  photo: RunPhoto(contentHash: 'hash', width: 64, height: 48),
  calibration: RunCalibration(
    mode: RunCalibrationMode.automatic,
    taps: const [],
    homography: const [1, 0, 0, 0, 1, 0, 0, 0, 1],
    autoAttempted: true,
    autoFailed: interesting,
    failureReason: null,
    redone: false,
  ),
  candidates: const [],
  arrows: const [],
  layoutChecks: layoutChecks,
  selection: selection,
  context: RunContext(
    faceId: 'wa-40',
    discipline: 'indoor',
    distanceM: 18,
    lineBreaker: true,
    knownHoleCoverage: 0,
    degradedToManual: false,
  ),
);

void main() {
  late _FakePhotoStore photos;
  late _FakeClient client;
  late DeviceIdentityService identities;
  late RunConsentReceipt receipt;
  late UploadQueue queue;
  late _FakeScreener screener;
  late String photoHash;

  setUp(() async {
    photos = _FakePhotoStore();
    client = _FakeClient();
    screener = _FakeScreener();
    final identityStore = _FakeIdentityStore();
    identities = DeviceIdentityService(store: identityStore);
    await identities.ensure();
    receipt = RunConsentReceipt(
      version: 2,
      consentedAt: DateTime.utc(2026, 12, 18, 9),
    );
    queue = UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => receipt,
      appVersion: () async => '1.2.3+42',
      screener: screener,
    );
    photoHash = await photos.put(_tinyPhoto());
  });

  tearDown(() {
    queueClock = DateTime.now;
  });

  /// A record pointing at the real stored photo (the sidecar form),
  /// for tests that build their own record lists — or at [hash]
  /// when given.
  RunRecord atPhoto(
    RunRecord record, {
    String? hash,
    RunUploadScreen? uploadScreen,
  }) => RunRecord(
    runId: record.runId,
    recordedAt: record.recordedAt,
    engine: record.engine,
    photo: RunPhoto(
      contentHash: hash ?? photoHash,
      width: record.photo.width,
      height: record.photo.height,
    ),
    calibration: record.calibration,
    candidates: record.candidates,
    arrows: record.arrows,
    layoutChecks: record.layoutChecks,
    selection: record.selection,
    uploadScreen: uploadScreen ?? record.uploadScreen,
    context: record.context,
  );

  RunRecord sidecarRecord({bool interesting = true}) {
    final record = _record(
      '00000000-0000-4000-8000-00000000000${interesting ? '1' : '0'}',
      interesting: interesting,
    );
    final fixed = atPhoto(record);
    photos.runRecordsByHash[photoHash] = [fixed];
    return fixed;
  }

  test(
    'a run uploads end-to-end: filled record, hash-verified image, checkpoint',
    () async {
      final record = sidecarRecord();

      await queue.process();

      expect(client.uploadRunBodies, hasLength(1));
      final uploaded = jsonDecode(client.uploadRunBodies.single) as Map;
      // Queue-local failure state never leaves the device.
      expect(uploaded.containsKey('uploadFailedPermanently'), isFalse);
      // The upload fields are filled…
      expect(uploaded['deviceId'], (await identities.load())!.deviceId);
      expect(uploaded['appVersion'], '1.2.3+42');
      expect(uploaded['consent'], {
        'version': 2,
        'consentedAt': '2026-12-18T09:00:00.000Z',
      });
      // …the artifact fields describe exactly the image PUT's bytes…
      final photo = uploaded['photo'] as Map;
      final artifactHash = photo['artifactHash'] as String;
      final (runId, bytes) = client.uploadImageBytes.single;
      expect(runId, record.runId);
      expect(sha256.convert(bytes).toString(), artifactHash);
      expect(photo['artifactBytes'], bytes.length);
      // …and the queue-local markers never leave the device.
      expect(uploaded.containsKey('uploadedAt'), isFalse);
      expect(uploaded.containsKey('uploadAttempts'), isFalse);

      // The sidecar is checkpointed: the marker is set, so the next
      // pass is a no-op.
      final stored = await photos.runRecords(photoHash);
      expect(stored.single.uploadedAt, isNotNull);
      await queue.process();
      expect(client.uploadRunBodies, hasLength(1));
    },
  );

  test('a record appended mid-pass survives the pass checkpoint', () async {
    sidecarRecord();
    final late = atPhoto(_record('00000000-0000-4000-8000-0000000000b2'));
    var appended = false;
    client.beforeUploadRun = () async {
      if (appended) return;
      appended = true;
      await photos.appendRunRecord(photoHash, late);
    };

    await queue.process();

    final stored = await photos.runRecords(photoHash);
    expect(stored.map((record) => record.runId), contains(late.runId));
    expect(stored.where((record) => record.uploadedAt != null), hasLength(1));
  });

  test('the exact artifact is screened before either upload call', () async {
    final order = <String>[];
    final calls = <UploadScreenRequest>[];
    screener.calls = calls;
    screener.onScreen = (request) {
      order.add('screen');
      return _screenResult(request);
    };
    client.beforeUploadRun = () async => order.add('run');
    client.beforeUploadImage = () async => order.add('image');
    sidecarRecord();

    await queue.process();

    expect(order, ['screen', 'run', 'image']);
    final request = calls.single;
    final (_, uploadedBytes) = client.uploadImageBytes.single;
    expect(request.artifactBytes, equals(uploadedBytes));
    expect(request.artifactHash, sha256.convert(uploadedBytes).toString());
    // The queue-local verdict never enters the service contract.
    expect(client.uploadRunBodies.single, isNot(contains('uploadScreen')));
    expect(client.uploadRunBodies.single, isNot(contains('personScore')));
    final stored = await photos.runRecords(photoHash);
    expect(stored.single.uploadScreen?.verdict, RunUploadScreenVerdict.pass);
  });

  test('screens the whole backlog before any upload, then releases', () async {
    final order = <String>[];
    screener.onScreen = (request) {
      order.add('screen');
      return _screenResult(request);
    };
    client.beforeUploadRun = () async => order.add('run');
    client.beforeUploadImage = () async => order.add('image');
    photos.runRecordsByHash[photoHash] = [
      atPhoto(_record('00000000-0000-4000-8000-000000000001')),
      atPhoto(_record('00000000-0000-4000-8000-000000000002')),
    ];

    await queue.process();

    expect(order, ['screen', 'screen', 'run', 'image', 'run', 'image']);
    expect(screener.releases, 1);
  });

  for (final verdict in [
    RunUploadScreenVerdict.block,
    RunUploadScreenVerdict.uncertain,
  ]) {
    test('$verdict screening never uploads and persists the verdict', () async {
      screener.verdict = verdict;
      sidecarRecord();

      await queue.process();

      expect(client.uploadRunBodies, isEmpty);
      expect(client.uploadImageBytes, isEmpty);
      final stored = await photos.runRecords(photoHash);
      expect(stored.single.uploadScreen?.verdict, verdict);
    });
  }

  test('a screener error fails closed and persists uncertainty', () async {
    screener.error = StateError('model unavailable');
    sidecarRecord();

    await queue.process();

    expect(client.uploadRunBodies, isEmpty);
    expect(client.uploadImageBytes, isEmpty);
    final stored = await photos.runRecords(photoHash);
    expect(
      stored.single.uploadScreen?.verdict,
      RunUploadScreenVerdict.uncertain,
    );
    expect(stored.single.uploadScreen?.reasons, [
      RunUploadScreenReason.screenerError,
    ]);
  });

  test('an old screener version is re-assessed before upload', () async {
    final calls = <UploadScreenRequest>[];
    screener.calls = calls;
    final base = sidecarRecord();
    photos.runRecordsByHash[photoHash] = [
      atPhoto(
        base,
        uploadScreen: RunUploadScreen(
          schemaVersion: RunUploadScreen.currentSchemaVersion,
          screenerVersion: 'old-model',
          artifactHash: 'old-artifact',
          verdict: RunUploadScreenVerdict.pass,
          reasons: const [],
          screenedAt: DateTime.utc(2026, 12, 25),
        ),
      ),
    ];

    await queue.process();

    expect(calls, hasLength(1));
    final stored = await photos.runRecords(photoHash);
    expect(stored.single.uploadScreen?.screenerVersion, screener.version);
    expect(client.uploadRunBodies, hasLength(1));
  });

  test('a current non-pass is settled and not re-screened', () async {
    final calls = <UploadScreenRequest>[];
    screener.calls = calls;
    screener.verdict = RunUploadScreenVerdict.block;
    sidecarRecord();

    await queue.process();
    await queue.process();

    expect(calls, hasLength(1));
    expect(client.uploadRunBodies, isEmpty);
  });

  test(
    'Start fresh strips the old backlog and allows post-reset records',
    () async {
      final calls = <UploadScreenRequest>[];
      screener.calls = calls;
      sidecarRecord(); // old identity's pending record.
      const duringReset = '00000000-0000-4000-8000-000000000002';
      const afterReset = '00000000-0000-4000-8000-000000000003';

      await queue.resetBacklog(() async {
        // A record appended while the reset is in flight is still
        // pre-boundary material.
        final existing = await photos.runRecords(photoHash);
        photos.runRecordsByHash[photoHash] = [
          ...existing,
          atPhoto(_record(duringReset)),
        ];
      });

      // Neither the old record nor the one appended during the reset
      // survives, and neither reached the screener.
      expect(await photos.runRecords(photoHash), isEmpty);
      expect(calls, isEmpty);

      // A record created after the boundary can upload normally.
      photos.runRecordsByHash[photoHash] = [atPhoto(_record(afterReset))];
      await queue.process();

      expect(calls, hasLength(1));
      expect(client.uploadRunBodies, hasLength(1));
      expect(
        (jsonDecode(client.uploadRunBodies.single) as Map)['runId'],
        afterReset,
      );
    },
  );

  test('screening and upload use the same 1024-px artifact', () async {
    final calls = <UploadScreenRequest>[];
    screener.calls = calls;
    photoHash = await photos.put(_largePhoto());
    sidecarRecord();

    await queue.process();

    final artifact = decodeJpg(calls.single.artifactBytes)!;
    expect(artifact.width, 1024);
    expect(artifact.height, 768);
    expect(
      calls.single.artifactBytes,
      equals(client.uploadImageBytes.single.$2),
    );
  });

  test('a kill mid-queue resumes on the next pass without duplicates on the service', () async {
    sidecarRecord();
    client.imageFailure = ApiException(0, null, 'offline');

    await queue.process();
    // The record POST made it, the image did not — no marker yet,
    // the backoff is scheduled.
    var stored = await photos.runRecords(photoHash);
    expect(stored.single.uploadedAt, isNull);
    expect(stored.single.uploadAttempts, 1);
    expect(stored.single.uploadNotBefore, isNotNull);

    // Before the backoff elapses: nothing.
    queueClock = () => DateTime(2026, 12, 18, 12);
    await queue.process();
    expect(client.uploadImageBytes, isEmpty);

    // After it: the pass resumes — the retried record is byte-wise
    // the same, so the service's idempotency makes it free.
    final notBefore = stored.single.uploadNotBefore!;
    queueClock = () => notBefore.add(const Duration(seconds: 1));
    client.imageFailure = null;
    await queue.process();
    stored = await photos.runRecords(photoHash);
    expect(stored.single.uploadedAt, isNotNull);
    expect(client.uploadRunBodies, hasLength(2));
    expect(client.uploadRunBodies.first, client.uploadRunBodies.last);
  });

  test('nothing uploads while consent is off', () async {
    sidecarRecord();
    final offQueue = UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => null,
      appVersion: () async => '1.2.3+42',
      screener: _FakeScreener(),
    );
    await offQueue.process();
    expect(client.uploadRunBodies, isEmpty);
    expect(client.uploadImageBytes, isEmpty);
  });

  test('nothing uploads while the device is not enrolled', () async {
    sidecarRecord();
    client.status = EnrollmentStatus.pending;
    await queue.process();
    expect(client.uploadRunBodies, isEmpty);
  });

  test(
    'quota exhaustion reschedules to the next UTC midnight and stops the pass',
    () async {
      photos.runRecordsByHash[photoHash] = [
        _record('00000000-0000-4000-8000-000000000001'),
        _record('00000000-0000-4000-8000-000000000002'),
      ];
      // Point both records at the real photo.
      photos.runRecordsByHash[photoHash] = [
        for (final record in photos.runRecordsByHash[photoHash]!)
          RunRecord(
            runId: record.runId,
            recordedAt: record.recordedAt,
            engine: record.engine,
            photo: RunPhoto(
              contentHash: photoHash,
              width: record.photo.width,
              height: record.photo.height,
            ),
            calibration: record.calibration,
            candidates: record.candidates,
            arrows: record.arrows,
            context: record.context,
          ),
      ];
      client.runFailure = ApiException(429, 'quota_exceeded', 'daily cap');

      queueClock = () => DateTime(2026, 12, 18, 22);
      await queue.process();

      // One attempt, then the pass aborted — the second record was
      // not tried, and both wait for UTC midnight.
      expect(client.uploadRunBodies, hasLength(1));
      final records = await photos.runRecords(photoHash);
      expect(
        records.first.uploadNotBefore,
        DateTime.utc(2026, 12, 19).toLocal(),
      );
      expect(records.last.uploadNotBefore, isNull);
    },
  );

  test('the upload policy: interesting always, clean ~10%', () async {
    // Find one clean runId inside the subsample and one outside —
    // deterministically, by the same hash the queue uses.
    String findRunId(bool inside) {
      for (var i = 0; ; i++) {
        final id = 'aaaaaaaa-0000-4000-8000-${i.toString().padLeft(12, '0')}';
        final digest = sha256.convert(utf8.encode(id)).bytes;
        if ((digest[0] < 26) == inside) return id;
      }
    }

    final inId = findRunId(true);
    final outId = findRunId(false);
    RunRecord sidecarOf(String runId, {required bool interesting}) {
      final record = _record(runId, interesting: interesting);
      return RunRecord(
        runId: record.runId,
        recordedAt: record.recordedAt,
        engine: record.engine,
        photo: RunPhoto(
          contentHash: photoHash,
          width: record.photo.width,
          height: record.photo.height,
        ),
        calibration: record.calibration,
        candidates: record.candidates,
        arrows: record.arrows,
        layoutChecks: record.layoutChecks,
        selection: record.selection,
        context: record.context,
      );
    }

    photos.runRecordsByHash[photoHash] = [
      sidecarOf(inId, interesting: false), // clean, subsampled in
      sidecarOf(outId, interesting: false), // clean, left out
      sidecarOf(
        '00000000-0000-4000-8000-000000000003',
        interesting: true,
      ), // interesting
    ];
    await queue.process();

    final uploadedIds = client.uploadRunBodies
        .map((body) => (jsonDecode(body) as Map)['runId'] as String)
        .toList();
    expect(uploadedIds, contains(inId));
    expect(uploadedIds, isNot(contains(outId)));
    expect(uploadedIds, contains('00000000-0000-4000-8000-000000000003'));
    // The left-out clean run stays unmarked — the subsample is
    // deterministic, not a one-time coin flip.
    final records = await photos.runRecords(photoHash);
    final outRecord = records.singleWhere((r) => r.runId == outId);
    expect(outRecord.uploadedAt, isNull);
    expect(outRecord.uploadAttempts, 0);
  });

  test(
    'the upload policy: verdict events upload outside the subsample',
    () async {
      // #62/#63's field-failure runs are interesting regardless of
      // their runId's hash side: a layout mismatch the check caught,
      // a selection the user answered, a seam relax — the runs the
      // flywheel most wants always upload.
      String findRunIdOutside() {
        for (var i = 0; ; i++) {
          final id = 'bbbbbbbb-0000-4000-8000-${i.toString().padLeft(12, '0')}';
          final digest = sha256.convert(utf8.encode(id)).bytes;
          if (digest[0] >= 26) return id;
        }
      }

      RunRecord sidecarOf(
        String runId, {
        List<RunLayoutCheck>? layoutChecks,
        RunSelection? selection,
      }) {
        final record = _record(
          runId,
          interesting: false,
          layoutChecks: layoutChecks,
          selection: selection,
        );
        return RunRecord(
          runId: record.runId,
          recordedAt: record.recordedAt,
          engine: record.engine,
          photo: RunPhoto(
            contentHash: photoHash,
            width: record.photo.width,
            height: record.photo.height,
          ),
          calibration: record.calibration,
          candidates: record.candidates,
          arrows: record.arrows,
          layoutChecks: record.layoutChecks,
          selection: record.selection,
          context: record.context,
        );
      }

      photos.runRecordsByHash[photoHash] = [
        // A layout mismatch, outside the subsample by runId.
        sidecarOf(
          findRunIdOutside(),
          layoutChecks: const [
            RunLayoutCheck(
              spot: 0,
              verdict: RunLayoutCheckVerdict.mismatch,
              reason: 'gold→red at 0.40, want 0.20',
              unclassifiableShare: 0.16,
              measured: {'R': 0.4},
            ),
          ],
        ),
        // An answered ambiguity, outside the subsample by runId.
        sidecarOf(
          findRunIdOutside(),
          selection: const RunSelection(
            candidates: [
              RunSelectionCandidate(
                x: 430,
                y: 400,
                radius: 75,
                source: 'rimContour',
                typeScore: 1.0,
              ),
            ],
            winner: 0,
            margin: 0,
            ambiguous: true,
            relaxed: false,
            userPick: 0,
          ),
        ),
        // A seam relax, outside the subsample by runId.
        sidecarOf(
          findRunIdOutside(),
          selection: const RunSelection(
            candidates: [],
            winner: -1,
            margin: 0,
            ambiguous: false,
            relaxed: true,
          ),
        ),
      ];
      await queue.process();

      final uploadedIds = client.uploadRunBodies
          .map((body) => (jsonDecode(body) as Map)['runId'] as String)
          .toList();
      expect(uploadedIds, hasLength(3));
    },
  );

  group('layout-check and selection telemetry', () {
    // A run outside the ~10% clean subsample: only its layout
    // mismatch makes it upload-worthy.
    String runIdOutsideSubsample() {
      for (var i = 0; ; i++) {
        final id = 'cccccccc-0000-4000-8000-${i.toString().padLeft(12, '0')}';
        if (sha256.convert(utf8.encode(id)).bytes[0] >= 26) return id;
      }
    }

    RunRecord mismatchRecord() {
      final record = _record(
        runIdOutsideSubsample(),
        interesting: false,
        layoutChecks: const [
          RunLayoutCheck(
            spot: 0,
            verdict: RunLayoutCheckVerdict.mismatch,
            reason: 'gold→red at 0.40, want 0.20',
            unclassifiableShare: 0.16,
            measured: {'R': 0.4},
          ),
        ],
        selection: const RunSelection(
          candidates: [],
          winner: -1,
          margin: 0,
          ambiguous: false,
          relaxed: true,
        ),
      );
      return RunRecord(
        runId: record.runId,
        recordedAt: record.recordedAt,
        engine: record.engine,
        photo: RunPhoto(
          contentHash: photoHash,
          width: record.photo.width,
          height: record.photo.height,
        ),
        calibration: record.calibration,
        candidates: record.candidates,
        arrows: record.arrows,
        layoutChecks: record.layoutChecks,
        selection: record.selection,
        context: record.context,
      );
    }

    test('the uploaded record carries them', () async {
      photos.runRecordsByHash[photoHash] = [mismatchRecord()];
      await queue.process();

      final body = jsonDecode(client.uploadRunBodies.single) as Map;
      expect(body['layoutChecks'], isNotNull);
      expect(body['selection'], isNotNull);
    });

    test(
      'a transient failure keeps them, so the retry still uploads',
      () async {
        photos.runRecordsByHash[photoHash] = [mismatchRecord()];
        client.runFailure = ApiException(0, null, 'offline');
        await queue.process();

        final kept = photos.runRecordsByHash[photoHash]!.single;
        expect(kept.layoutChecks, isNotNull);
        expect(kept.selection, isNotNull);

        client.runFailure = null;
        queueClock = () => DateTime.now().add(const Duration(days: 2));
        await queue.process();
        expect(client.uploadRunBodies, hasLength(2));
      },
    );
  });

  test('revocation drops pending entries, keeps uploaded markers', () async {
    final uploaded = sidecarRecord();
    final pending = _record('00000000-0000-4000-8000-000000000009');
    photos.runRecordsByHash[photoHash] = [
      uploaded,
      RunRecord(
        runId: pending.runId,
        recordedAt: pending.recordedAt,
        engine: pending.engine,
        photo: RunPhoto(contentHash: photoHash, width: 64, height: 48),
        calibration: pending.calibration,
        candidates: pending.candidates,
        arrows: pending.arrows,
        context: pending.context,
      ),
    ];
    // Mark the first as uploaded (as a successful pass would).
    photos.runRecordsByHash[photoHash] = [
      for (final record in photos.runRecordsByHash[photoHash]!)
        record.runId == uploaded.runId
            ? RunRecord(
                runId: record.runId,
                recordedAt: record.recordedAt,
                engine: record.engine,
                photo: record.photo,
                calibration: record.calibration,
                candidates: record.candidates,
                arrows: record.arrows,
                context: record.context,
                uploadedAt: DateTime(2026, 12, 18, 11),
              )
            : record,
    ];

    await queue.dropPending();

    final kept = await photos.runRecords(photoHash);
    expect(kept, hasLength(1));
    expect(kept.single.runId, uploaded.runId);
    expect(kept.single.uploadedAt, isNotNull);
  });

  test('a revocation mid-pass stops the very next record (#68)', () async {
    // Two interesting records on one entry. The consent closure
    // counts reads — pass start, then before each record — and
    // turns null after the first record's read: the user revoked
    // while that record was in flight.
    var reads = 0;
    final revokingQueue = UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => ++reads <= 2 ? receipt : null,
      appVersion: () async => '1.2.3+42',
      screener: _FakeScreener(),
    );
    photos.runRecordsByHash[photoHash] = [
      atPhoto(_record('00000000-0000-4000-8000-000000000001')),
      atPhoto(_record('00000000-0000-4000-8000-000000000002')),
    ];

    await revokingQueue.process();

    // The in-flight record left; the next one never did.
    expect(client.uploadRunBodies, hasLength(1));
    // The abort checkpointed: the uploaded marker is set, so the
    // sweep that follows keeps exactly what already left.
    final stored = await photos.runRecords(photoHash);
    expect(stored.first.uploadedAt, isNotNull);
    expect(stored.last.uploadedAt, isNull);
  });

  test('the revocation sweep waits for a running pass; nothing from the revoked era rides a later consent (#68)', () async {
    var consentOn = true;
    final parked = Completer<void>();
    final release = Completer<void>();
    client.beforeUploadRun = () async {
      if (!parked.isCompleted) parked.complete();
      await release.future;
    };
    final raceQueue = UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => consentOn ? receipt : null,
      appVersion: () async => '1.2.3+42',
      screener: _FakeScreener(),
    );
    photos.runRecordsByHash[photoHash] = [
      atPhoto(_record('00000000-0000-4000-8000-000000000001')),
      atPhoto(_record('00000000-0000-4000-8000-000000000002')),
    ];

    // The settings screen's sequence, racing a live pass: the
    // first record's upload parks mid-flight; the user revokes
    // and drops while it is away.
    final pass = raceQueue.process();
    await parked.future;
    consentOn = false;
    final sweep = raceQueue.dropPending();
    release.complete();
    await pass;
    await sweep;

    // Only the in-flight record left under the old consent, and
    // the sweep kept exactly it.
    expect(client.uploadRunBodies, hasLength(1));
    final kept = await photos.runRecords(photoHash);
    expect(kept, hasLength(1));
    expect(kept.single.uploadedAt, isNotNull);

    // A later consent act uploads nothing from the revoked era.
    consentOn = true;
    await raceQueue.process();
    expect(client.uploadRunBodies, hasLength(1));
  });

  test('a poison record backs off without stalling the pass (#69)', () async {
    // Two entries, poison first: bytes no decoder accepts behind
    // the first record, a real photo behind the second. Only
    // ApiException was caught before — the re-encode's ArgumentError
    // killed the pass at the first record, and every later kick
    // died at the same place.
    final poisonHash = await photos.put(Uint8List(64));
    final poison = _record('00000000-0000-4000-8000-000000000001');
    final good = _record('00000000-0000-4000-8000-000000000002');
    photos.runRecordsByHash.clear();
    photos.runRecordsByHash[poisonHash] = [atPhoto(poison, hash: poisonHash)];
    photos.runRecordsByHash[photoHash] = [atPhoto(good)];

    await queue.process();

    // The pass survived the poison record and uploaded the good
    // one behind it.
    expect(client.uploadRunBodies, hasLength(1));
    expect(
      (jsonDecode(client.uploadRunBodies.single) as Map)['runId'],
      good.runId,
    );
    // The poison record backed off — attempts counted, nothing sent.
    final stored = await photos.runRecords(poisonHash);
    expect(stored.single.uploadAttempts, 1);
    expect(stored.single.uploadNotBefore, isNotNull);
    expect(stored.single.uploadedAt, isNull);
  });

  test('a corrupt sidecar is skipped without stalling later entries', () async {
    final badHash = await photos.put(Uint8List(64));
    final good = _record('00000000-0000-4000-8000-000000000002');
    photos.runRecordsByHash.clear();
    photos.runRecordsByHash[badHash] = [
      atPhoto(_record('00000000-0000-4000-8000-000000000001'), hash: badHash),
    ];
    photos.runRecordsByHash[photoHash] = [atPhoto(good)];
    photos.runRecordsErrors[badHash] = const FormatException('bad shape');

    await queue.process();

    expect(client.uploadRunBodies, hasLength(1));
    expect(
      (jsonDecode(client.uploadRunBodies.single) as Map)['runId'],
      good.runId,
    );
  });

  test(
    'wrong-shaped sidecar files do not abort process or dropPending',
    () async {
      final temp = await Directory.systemTemp.createTemp('queue_bad_sidecar');
      addTearDown(() async {
        if (await temp.exists()) await temp.delete(recursive: true);
      });
      final real = LocalPhotoStore(() async => temp);
      final wrongTyped = _record(
        '00000000-0000-4000-8000-000000000003',
      ).toJson()..['runId'] = 1;
      final shapes = [
        '[1]',
        jsonEncode([wrongTyped]),
      ];
      for (var i = 0; i < shapes.length; i++) {
        final hash = await real.put(Uint8List.fromList([i + 1]));
        await File('${temp.path}/photos/$hash.runs.json')
            .writeAsString(shapes[i]);
      }
      final realQueue = UploadQueue(
        photos: real,
        client: client,
        identities: identities,
        credentials: _FakeCredentials(appToken: 'app-token'),
        consent: () async => receipt,
        appVersion: () async => '1.2.3+42',
        screener: _FakeScreener(),
      );

      await realQueue.process();
      await realQueue.dropPending();

      expect(client.uploadRunBodies, isEmpty);
    },
  );

  test('the queue logs only through the developer-mode gate (#72)', () async {
    final logs = <String>[];
    final original = debugPrint;
    debugPrint = (message, {int? wrapWidth}) => logs.add(message ?? '');
    addTearDown(() => debugPrint = original);

    // A poison record drives the catch-all's log line; the default
    // queue (no verboseLogging) stays silent — debugPrint is not
    // stripped from release builds, so silence must be the default.
    final poisonHash = await photos.put(Uint8List(64));
    final poison = _record('00000000-0000-4000-8000-000000000001');
    void seedPoison() {
      photos.runRecordsByHash.clear();
      photos.runRecordsByHash[poisonHash] = [atPhoto(poison, hash: poisonHash)];
    }

    seedPoison();
    await queue.process();
    expect(logs, isEmpty);

    // Opted in, the same failure speaks.
    final verboseQueue = UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => receipt,
      appVersion: () async => '1.2.3+42',
      screener: _FakeScreener(),
      verboseLogging: () => true,
    );
    seedPoison();
    await verboseQueue.process();
    expect(logs, isNotEmpty);
    expect(logs.first, contains('upload queue'));
  });

  group('consumption (2026-12-19: photos exist only to share or debug)', () {
    late List<String> consumedRows;
    late Set<String> heldByLiveEnd;

    UploadQueue consumingQueue({
      bool consume = true,
      bool Function()? consent,
      UploadScreener? screener,
    }) => UploadQueue(
      photos: photos,
      client: client,
      identities: identities,
      credentials: _FakeCredentials(appToken: 'app-token'),
      consent: () async => (consent?.call() ?? true) ? receipt : null,
      appVersion: () async => '1.2.3+42',
      screener: screener ?? _FakeScreener(),
      consumeResolved: () async => consume,
      onConsumed: (hash) async {
        consumedRows.add(hash);
        return !heldByLiveEnd.contains(hash);
      },
    );

    setUp(() {
      consumedRows = [];
      heldByLiveEnd = {};
    });

    test(
      'a fully-uploaded entry is consumed: rows, then the store entry',
      () async {
        sidecarRecord();
        await consumingQueue().process();

        expect(client.uploadRunBodies, isNotEmpty); // it did upload.
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
        expect(photos.stored.containsKey(photoHash), isFalse);
      },
    );

    test(
      'a kill between upload and consumption converges on the next pass',
      () async {
        // A pass without consumption (the default queue): the record
        // uploads and checkpoints, the entry stays — exactly a process
        // kill between the upload and the cleanup.
        sidecarRecord();
        await queue.process();
        expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);

        await consumingQueue().process();
        expect(client.uploadRunBodies, hasLength(1)); // no re-upload.
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
      },
    );

    test('the keep-photos switch holds the entry', () async {
      sidecarRecord();
      await consumingQueue(consume: false).process();

      expect(client.uploadRunBodies, isNotEmpty);
      expect(consumedRows, isEmpty);
      expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);
    });

    test('a pending record holds its entry', () async {
      client.runFailure = ApiException(0, null, 'offline');
      sidecarRecord();
      await consumingQueue().process();

      expect(consumedRows, isEmpty);
      expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);
    });

    test(
      'an empty sidecar is consumed too — nothing references nothing',
      () async {
        photos.runRecordsByHash[photoHash] = [];
        await consumingQueue().process();
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
      },
    );

    test('a clean record outside the subsample resolves its entry without uploading', () async {
      // One clean, left-out record: never selected, so immediately
      // resolved — its photo was never going to be sent.
      String findRunId() {
        for (var i = 0; ; i++) {
          final id = 'aaaaaaaa-0000-4000-8000-${i.toString().padLeft(12, '0')}';
          final digest = sha256.convert(utf8.encode(id)).bytes;
          if (digest[0] >= 26) return id;
        }
      }

      final record = _record(findRunId(), interesting: false);
      photos.runRecordsByHash[photoHash] = [
        RunRecord(
          runId: record.runId,
          recordedAt: record.recordedAt,
          engine: record.engine,
          photo: RunPhoto(contentHash: photoHash, width: 64, height: 48),
          calibration: record.calibration,
          candidates: record.candidates,
          arrows: record.arrows,
          context: record.context,
        ),
      ];

      await consumingQueue().process();

      expect(client.uploadRunBodies, isEmpty); // never uploaded, by policy.
      expect(consumedRows, [photoHash]); // resolved by the same policy.
      expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
    });

    test(
      'a silent non-pass is discarded once the live end releases it',
      () async {
        heldByLiveEnd.add(photoHash);
        final blocking = _FakeScreener()
          ..verdict = RunUploadScreenVerdict.block;
        sidecarRecord();
        final consuming = consumingQueue(screener: blocking);

        await consuming.process();

        // No upload, no user-facing anything: the record is resolved
        // and only the live end's reference holds the bytes.
        expect(client.uploadRunBodies, isEmpty);
        expect(client.uploadImageBytes, isEmpty);
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);

        heldByLiveEnd.clear();
        await consuming.process();
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
        expect(photos.stored.containsKey(photoHash), isFalse);
      },
    );

    test(
      'an entry held by the live end survives, and consumes once released',
      () async {
        heldByLiveEnd.add(photoHash);
        sidecarRecord();
        final consuming = consumingQueue();
        await consuming.process();

        // The rows hook ran, refused, and the store entry stayed.
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);

        heldByLiveEnd.clear();
        await consuming.process();
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
      },
    );

    test(
      'revocation consumes the whole backlog — even never-uploaded entries',
      () async {
        // A pending entry: the device is offline, nothing has left.
        client.runFailure = ApiException(0, null, 'offline');
        sidecarRecord();
        final consuming = consumingQueue();
        await consuming.process();
        expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);

        client.runFailure = null;
        await consuming.dropPending();

        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
        expect(photos.stored.containsKey(photoHash), isFalse);
      },
    );

    test(
      'revocation strips pending records when the live end holds the photo',
      () async {
        heldByLiveEnd.add(photoHash);
        sidecarRecord();
        final consuming = consumingQueue(consent: () => false);

        await consuming.dropPending();

        // The bytes stay for the live end, but the pending record is
        // already gone — it cannot ride a later consent act.
        expect(consumedRows, [photoHash]);
        expect(photos.runRecordsByHash[photoHash], isEmpty);
        expect(photos.stored.containsKey(photoHash), isTrue);
      },
    );

    test(
      'revocation keeps uploaded markers when the live end holds the photo',
      () async {
        heldByLiveEnd.add(photoHash);
        final pending = atPhoto(
          _record('00000000-0000-4000-8000-000000000001'),
        );
        final uploadedBase = atPhoto(
          _record('00000000-0000-4000-8000-000000000002'),
        );
        photos.runRecordsByHash[photoHash] = [
          pending,
          RunRecord(
            runId: uploadedBase.runId,
            recordedAt: uploadedBase.recordedAt,
            engine: uploadedBase.engine,
            photo: uploadedBase.photo,
            calibration: uploadedBase.calibration,
            candidates: uploadedBase.candidates,
            arrows: uploadedBase.arrows,
            context: uploadedBase.context,
            uploadedAt: DateTime.utc(2026, 12, 25),
          ),
        ];
        final consuming = consumingQueue(consent: () => false);

        await consuming.dropPending();

        final kept = photos.runRecordsByHash[photoHash]!;
        expect(kept, hasLength(1));
        expect(kept.single.runId, uploadedBase.runId);
        expect(kept.single.uploadedAt, isNotNull);
        expect(photos.stored.containsKey(photoHash), isTrue);
      },
    );

    test('deferred consumption deletes the held photo after release', () async {
      heldByLiveEnd.add(photoHash);
      sidecarRecord();
      final consuming = consumingQueue(consent: () => false);
      await consuming.dropPending();
      heldByLiveEnd.clear();

      await consuming.retryDeferredConsumption();

      expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
      expect(photos.stored.containsKey(photoHash), isFalse);
    });

    test('a revoked live-end backlog never uploads after re-consent', () async {
      var consentOn = false;
      heldByLiveEnd.add(photoHash);
      sidecarRecord();
      final consuming = consumingQueue(consent: () => consentOn);
      await consuming.dropPending();
      heldByLiveEnd.clear();

      consentOn = true;
      await consuming.process();

      expect(client.uploadRunBodies, isEmpty);
      expect(photos.runRecordsByHash.containsKey(photoHash), isFalse);
    });

    test(
      'a live-end change without revocation does not strip records',
      () async {
        sidecarRecord();
        final consuming = consumingQueue(consent: () => false);

        await consuming.retryDeferredConsumption();

        expect(photos.runRecordsByHash[photoHash], hasLength(1));
      },
    );

    test('a deterministic 4xx is permanent and never retried', () async {
      sidecarRecord();
      client.runFailure = ApiException(422, 'unprocessable', 'bad record');

      await queue.process();

      expect(client.uploadRunBodies, hasLength(1));
      expect(client.uploadImageBytes, isEmpty);
      final stored = await photos.runRecords(photoHash);
      expect(stored.single.uploadFailedPermanently, isTrue);

      // The next pass skips it: no second record POST, no image PUT.
      client.runFailure = null;
      await queue.process();
      expect(client.uploadRunBodies, hasLength(1));
      expect(client.uploadImageBytes, isEmpty);
    });

    test('a permanent failure is dead-lettered, not consumed', () async {
      sidecarRecord();
      client.runFailure = ApiException(422, 'unprocessable', 'bad record');
      final consuming = consumingQueue();

      await consuming.process();

      // Never uploaded, but retained locally for diagnosis rather
      // than silently deleted with the resolved entries.
      expect(client.uploadImageBytes, isEmpty);
      expect(photos.runRecordsByHash.containsKey(photoHash), isTrue);
      expect(
        (await photos.runRecords(photoHash)).single.uploadFailedPermanently,
        isTrue,
      );
    });
  });
}
