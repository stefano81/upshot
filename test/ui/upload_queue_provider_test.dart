/// The upload queue's provider wiring: a revocation sweep can strip
/// an entry's pending records while the live end holds its photo;
/// when the session's current end changes, the queue retries the
/// file half. Plain test — no widgets or platform channels.
library;

import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/db/repository.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/scoring_session.dart';
import 'package:upshot/photos/photo_store.dart';
import 'package:upshot/photos/run_record.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:upshot/ui/settings_controller.dart';

import 'fake_repository.dart';

class _PhotoStore implements PhotoStore {
  final stored = <String, Uint8List>{};
  final runRecordsByHash = <String, List<RunRecord>>{};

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
  Future<List<RunRecord>> runRecords(String contentHash) async =>
      List.of(runRecordsByHash[contentHash] ?? const []);

  @override
  Future<List<String>> photoHashesWithRunRecords() async =>
      runRecordsByHash.keys.toList();
}

class _IdentityStore implements DeviceIdentityStore {
  @override
  Future<Uint8List?> readSeed() async => null;

  @override
  Future<void> writeSeed(Uint8List seed) async {}

  @override
  Future<void> clear() async {}
}

class _Credentials implements AdminCredentialStore {
  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  @override
  Future<String?> readAppToken() async => 'app-token';

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<String?> readEndpoint() async => 'https://svc.example';

  @override
  Future<void> writeEndpoint(String? endpoint) async {}

  @override
  Future<bool> readAdminVerified() async => false;

  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

class _TestSessionController extends SessionController {
  void setSession(ScoringSession? session) => state = session;
}

RunRecord _record(String contentHash) => RunRecord(
  runId: '00000000-0000-4000-8000-000000000001',
  recordedAt: DateTime.utc(2026, 12, 25),
  engine: const RunEngine(id: 'peak', paramsVersion: 1),
  photo: RunPhoto(contentHash: contentHash, width: 64, height: 48),
  calibration: const RunCalibration(
    mode: RunCalibrationMode.manual,
    taps: [],
    homography: [1, 0, 0, 0, 1, 0, 0, 0, 1],
    autoAttempted: false,
    autoFailed: false,
    redone: false,
  ),
  candidates: const [],
  arrows: const [],
  context: const RunContext(
    faceId: 'wa-40',
    discipline: 'indoor',
    distanceM: 18,
    lineBreaker: true,
    knownHoleCoverage: 0,
    degradedToManual: false,
  ),
);

ScoringSession _session(String id) => ScoringSession.forFreePractice(
  const FreePracticeSpec(distanceM: 18, face: face40Single),
  id: id,
);

void main() {
  test('a live-end change retries deferred revocation cleanup', () async {
    SharedPreferences.setMockInitialValues({});
    final photos = _PhotoStore();
    final repository = FakeSessionRepository();
    final first = _session('first');
    final second = _session('second');
    final hash = await photos.put(Uint8List.fromList([1, 2, 3]));
    photos.runRecordsByHash[hash] = [_record(hash)];
    repository.endPhotos[first.currentEndId] = EndPhoto(
      endId: first.currentEndId,
      contentHash: hash,
      capturedAt: DateTime.utc(2026, 12, 25),
    );

    final container = ProviderContainer(
      overrides: [
        durablePhotoStoreProvider.overrideWithValue(photos),
        repositoryProvider.overrideWithValue(repository),
        collectionClientProvider.overrideWithValue(
          CollectionClient(
            client: MockClient((_) async => http.Response('{}', 200)),
          ),
        ),
        deviceIdentityProvider.overrideWithValue(
          DeviceIdentityService(store: _IdentityStore()),
        ),
        adminCredentialStoreProvider.overrideWithValue(_Credentials()),
        sessionProvider.overrideWith(_TestSessionController.new),
      ],
    );
    addTearDown(container.dispose);
    await container.read(settingsProvider.future);
    final sessions =
        container.read(sessionProvider.notifier) as _TestSessionController;
    sessions.setSession(first);
    final queue = container.read(uploadQueueProvider);

    // Revoke while the first session's live end holds the photo:
    // records go, bytes wait.
    await queue.dropPending();
    expect(photos.runRecordsByHash[hash], isEmpty);
    expect(photos.stored.containsKey(hash), isTrue);

    // Moving the live end releases the old row; the provider's
    // session listener retries the file half.
    sessions.setSession(second);
    await pumpEventQueue(times: 10);

    expect(photos.stored.containsKey(hash), isFalse);
    expect(photos.runRecordsByHash.containsKey(hash), isFalse);
  });
}
