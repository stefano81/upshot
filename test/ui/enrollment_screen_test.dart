/// The enrollment screen (#42) against fakes: the client and the
/// credential store are provider seams, the identity service runs
/// real Ed25519 over a fake store (pure Dart, no platform
/// channels). The QR scanner's camera is never pumped — the scan
/// wiring is covered by pushing and popping the scanner route
/// without building it, which is the part the enrollment screen
/// owns.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:upshot/app_info.dart' show packageInfoProvider;
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/service/transport.dart';
import 'package:upshot/service/upload_queue.dart';
import 'package:upshot/ui/enrollment_screen.dart';
import 'package:upshot/ui/session_controller.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Records the URLs the enrollment screen asks the OS to open —
/// the same seam the settings tests use.
class _RecordingLauncher extends UrlLauncherPlatform {
  _RecordingLauncher(this.launched);

  final List<String> launched;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }
}

class _FakeClient extends CollectionClient {
  _FakeClient() : super(client: _NoClient());

  final List<(String? code, String deviceId)> registrations = [];
  final List<Uri> bases = [];
  final List<(Uri, String)> deleteCalls = [];
  int deletedObjects = 42;
  int statusChecks = 0;
  EnrollmentOutcome outcome = EnrollmentOutcome.approved;

  /// The service's answer for this device — null models the
  /// never-enrolled 404, which the entry-time refresh treats as
  /// "still unknown" rather than an error.
  EnrollmentStatus? status;
  ApiException? failure;

  /// GET /v1/operator's answers: the URL to show (null hides the
  /// section), an optional failure, and the bases asked.
  String? contact;
  ApiException? contactFailure;
  final List<Uri> contactBases = [];

  /// When set, register() waits for it — the mid-flight back-out
  /// tests complete it after the screen is gone.
  Completer<EnrollmentOutcome>? gate;

  @override
  Future<EnrollmentOutcome> register({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
    String? enrollmentCode,
    String? platform,
    String? appVersion,
  }) async {
    if (failure != null) throw failure!;
    bases.add(base);
    final pending = gate;
    if (pending != null) await pending.future;
    registrations.add((enrollmentCode, identity.deviceId));
    return outcome;
  }

  @override
  Future<EnrollmentStatus> enrollmentStatus({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
  }) async {
    if (failure != null) throw failure!;
    statusChecks++;
    final answer = status;
    if (answer == null) {
      throw ApiException(404, 'not_found', 'no enrollment for this device');
    }
    return answer;
  }

  @override
  Future<String?> operatorContact({required Uri base}) async {
    if (contactFailure != null) throw contactFailure!;
    contactBases.add(base);
    return contact;
  }

  @override
  Future<int> deleteMyData({
    required Uri base,
    required DeviceIdentity identity,
    required String appToken,
  }) async {
    if (failure != null) throw failure!;
    deleteCalls.add((base, appToken));
    return deletedObjects;
  }
}

/// Never used — every method is overridden; the real transport must
/// not exist in tests.
class _NoClient implements http.Client {
  @override
  Object noSuchMethod(Invocation invocation) =>
      throw StateError('the fake client must not hit a transport');
}

class _FakeCredentialStore implements AdminCredentialStore {
  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  _FakeCredentialStore({this.endpoint, this.appToken});

  final String? endpoint;
  final String? appToken;
  final List<String?> appTokenWrites = [];
  final List<String?> endpointWrites = [];

  @override
  Future<String?> readAppToken() async => appToken;

  @override
  Future<void> writeAppToken(String? token) async {
    appTokenWrites.add(token);
  }

  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<String?> readEndpoint() async => endpoint;

  @override
  Future<void> writeEndpoint(String? endpoint) async {
    endpointWrites.add(endpoint);
  }

  @override
  Future<bool> readAdminVerified() async => false;

  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

class _FakeIdentityStore implements DeviceIdentityStore {
  Uint8List? seed;

  /// When set, readSeed() throws — the failed-mint scenario.
  StateError? failure;

  @override
  Future<Uint8List?> readSeed() async {
    if (failure != null) throw failure!;
    return seed;
  }

  @override
  Future<void> writeSeed(Uint8List seed) async => this.seed = seed;

  @override
  Future<void> clear() async => seed = null;
}

class _FakeUploadQueue implements UploadQueue {
  int resets = 0;

  @override
  Future<T> resetBacklog<T>(Future<T> Function() action) async {
    resets++;
    return action();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _harness({
  required CollectionClient client,
  required AdminCredentialStore store,
  DeviceIdentityStore? identities,
  UploadQueue? queue,
}) => ProviderScope(
  overrides: [
    collectionClientProvider.overrideWithValue(client),
    adminCredentialStoreProvider.overrideWithValue(store),
    deviceIdentityStoreProvider.overrideWithValue(
      identities ?? _FakeIdentityStore(),
    ),
    uploadQueueProvider.overrideWithValue(queue ?? _FakeUploadQueue()),
    packageInfoProvider.overrideWith(
      (ref) => PackageInfo(
        appName: 'upshot',
        packageName: 'com.github.stefano81.upshot',
        version: '1.2.3',
        buildNumber: '42',
      ),
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const EnrollmentScreen(),
  ),
);

final _configuredStore = _FakeCredentialStore(
  endpoint: 'https://svc.example',
  appToken: 'app-token',
);

void main() {
  testWidgets('the code door enrolls with the entered code', (tester) async {
    final client = _FakeClient()..outcome = EnrollmentOutcome.approved;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    // The device identity was minted on entry.
    expect(find.byKey(const ValueKey('enrollment-device-id')), findsOneWidget);
    expect(find.text('Not enrolled yet'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    expect(client.registrations.single.$1, 'AB1CD2EFGH');
    expect(find.text('Enrolled — this device can contribute'), findsOneWidget);
    // Enrolled: the doors are gone.
    expect(find.byKey(const ValueKey('enrollment-submit')), findsNothing);
  });

  testWidgets('the request door polls to approval', (tester) async {
    // No status at setup: the entry refresh must find the
    // never-enrolled 404, so the doors start open.
    final client = _FakeClient()..outcome = EnrollmentOutcome.pending;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();
    // No code in the registration — the request door.
    expect(client.registrations.single.$1, isNull);
    expect(
      find.text('Awaiting approval — the operator decides'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('enrollment-check')), findsOneWidget);

    // The operator approves; the next check clears the pending state.
    client.status = EnrollmentStatus.approved;
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();
    // The entry refresh plus the explicit check.
    expect(client.statusChecks, 2);
    expect(find.text('Enrolled — this device can contribute'), findsOneWidget);
  });

  testWidgets('re-entry reflects the service-side enrollment state', (
    tester,
  ) async {
    // The regression: the state was screen-local, so a device that
    // enrolled on an earlier visit saw "not enrolled yet" and the
    // doors again. Entry now asks the service.
    final client = _FakeClient()..status = EnrollmentStatus.approved;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    expect(client.statusChecks, 1);
    expect(find.text('Enrolled — this device can contribute'), findsOneWidget);
    expect(find.byKey(const ValueKey('enrollment-submit')), findsNothing);
    expect(find.byKey(const ValueKey('enrollment-request')), findsNothing);
  });

  testWidgets('re-entry lands on pending with the check button', (
    tester,
  ) async {
    final client = _FakeClient()..status = EnrollmentStatus.pending;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    expect(
      find.text('Awaiting approval — the operator decides'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('enrollment-check')), findsOneWidget);
    expect(find.byKey(const ValueKey('enrollment-request')), findsNothing);
  });

  testWidgets('a pending request offers the operator contact', (tester) async {
    final client = _FakeClient()
      ..outcome = EnrollmentOutcome.pending
      ..contact = 'https://github.com/stefano81/upshot/issues';
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();

    // The contact is fetched against the endpoint the request went
    // to — the operator of that service, not of some other.
    expect(client.contactBases.single, Uri.parse('https://svc.example'));
    final contact = find.byKey(const ValueKey('enrollment-contact'));
    await tester.ensureVisible(contact);
    await tester.pumpAndSettle();

    // The launch seam: the OS never opens anything in tests.
    final launched = <String>[];
    final realLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _RecordingLauncher(launched);
    try {
      await tester.tap(contact);
      await tester.pumpAndSettle();
    } finally {
      UrlLauncherPlatform.instance = realLauncher;
    }
    expect(launched, ['https://github.com/stefano81/upshot/issues']);
  });

  testWidgets('no configured contact hides the section', (tester) async {
    final client = _FakeClient()..outcome = EnrollmentOutcome.pending;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();

    expect(client.contactBases.single, Uri.parse('https://svc.example'));
    // No URL configured (the official instance's stance): the
    // expectation text stands, the button does not.
    expect(find.byKey(const ValueKey('enrollment-contact')), findsNothing);
    expect(
      find.text(
        'Requests are reviewed by hand. Nothing personal is collected or '
        'needed — the operator sees only the device ID above.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a failed contact fetch hides the section', (tester) async {
    final client = _FakeClient()
      ..outcome = EnrollmentOutcome.pending
      ..contactFailure = ApiException(500, 'internal', 'boom');
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();

    // A nicety, never a flow step: the pending state stands, the
    // button never appears — the expectation text is unaffected.
    expect(find.byKey(const ValueKey('enrollment-check')), findsOneWidget);
    expect(find.byKey(const ValueKey('enrollment-contact')), findsNothing);
    expect(
      find.text(
        'Requests are reviewed by hand. Nothing personal is collected or '
        'needed — the operator sees only the device ID above.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a dead identity is explained and recoverable in-app', (
    tester,
  ) async {
    final client = _FakeClient()
      ..failure = ApiException(
        403,
        'forbidden',
        'device is revoked or deleted',
      );
    final queue = _FakeUploadQueue();
    await tester.pumpWidget(
      _harness(client: client, store: _configuredStore, queue: queue),
    );
    await tester.pumpAndSettle();

    final oldId = tester.widget<ListTile>(
      find.byKey(const ValueKey('enrollment-device-id')),
    );
    final oldSubtitle = (oldId.subtitle as SelectableText).data!;

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    // Sticky deletion, explained — with the way back.
    expect(find.byKey(const ValueKey('enrollment-fresh')), findsOneWidget);
    // The dead state shows twice by design: the status row and the
    // fresh-start explanation.
    expect(find.textContaining('only way back'), findsWidgets);

    // The fresh start mints a new identity (a new deviceId).
    client.failure = null;
    client.outcome = EnrollmentOutcome.approved;
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-fresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-fresh')));
    await tester.pumpAndSettle();
    expect(queue.resets, 1);
    final newSubtitle =
        (tester
                    .widget<ListTile>(
                      find.byKey(const ValueKey('enrollment-device-id')),
                    )
                    .subtitle
                as SelectableText)
            .data!;
    expect(newSubtitle, isNot(oldSubtitle));
    expect(find.byKey(const ValueKey('enrollment-submit')), findsOneWidget);
  });

  testWidgets('a missing app token explains itself', (tester) async {
    final client = _FakeClient();
    await tester.pumpWidget(
      _harness(
        client: client,
        store: _FakeCredentialStore(endpoint: 'https://svc.example'),
      ),
    );
    await tester.pumpAndSettle();

    // A code is entered so the empty-code guard does not fire first:
    // this is the connection check's failure.
    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();
    expect(client.registrations, isEmpty);
    // The token is the missing piece (the endpoint prefilled from
    // the store) — the message names it, not the endpoint.
    expect(find.text('Enter the app token first'), findsOneWidget);
  });

  testWidgets('a fresh install has no endpoint until a QR delivers one', (
    tester,
  ) async {
    final client = _FakeClient();
    await tester.pumpWidget(
      _harness(client: client, store: _FakeCredentialStore()),
    );
    await tester.pumpAndSettle();

    // No built-in default (the #53 default fell, 2026-12-21): the
    // field is empty, and the doors explain instead of dialing
    // anywhere.
    final field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('enrollment-endpoint')),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.controller.text, '');

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();
    expect(client.registrations, isEmpty);
    expect(find.text('Set the service endpoint first'), findsOneWidget);
  });

  testWidgets('a plain-http endpoint is refused before anything is sent', (
    tester,
  ) async {
    final client = _FakeClient();
    // An http endpoint persisted before #57: the door must still
    // refuse it locally, not discover the cleartext channel on
    // the wire.
    await tester.pumpWidget(
      _harness(
        client: client,
        store: _FakeCredentialStore(
          endpoint: 'http://svc.example',
          appToken: 'app-token',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    expect(client.registrations, isEmpty);
    expect(
      find.text('The endpoint must use https — plain http only for localhost'),
      findsOneWidget,
    );
  });

  testWidgets('an empty code is explained locally, never sent', (tester) async {
    final client = _FakeClient();
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    // The Worker validates the body only after consuming one of the
    // day's 20 per-IP register attempts — the empty field must fail
    // here, not there.
    expect(client.registrations, isEmpty);
    expect(find.text('Enter an enrollment code first'), findsOneWidget);
    // An ordinary failure, not the dead state.
    expect(find.byKey(const ValueKey('enrollment-fresh')), findsNothing);
  });

  testWidgets('an invalid enrollment code is not read as sticky deletion', (
    tester,
  ) async {
    final client = _FakeClient()
      ..failure = ApiException(
        403,
        'invalid_enrollment_code',
        'code is unknown, used, revoked, or expired',
      );
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'TYPOEDCODE',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    // The server's reason is surfaced and the doors stay: a typo
    // must not offer the fresh start that destroys the keypair.
    expect(find.byKey(const ValueKey('enrollment-fresh')), findsNothing);
    expect(find.byKey(const ValueKey('enrollment-submit')), findsOneWidget);
    expect(
      find.textContaining('unknown, used, revoked, or expired'),
      findsOneWidget,
    );
  });

  testWidgets('a register resolving after back-out is dropped', (tester) async {
    final client = _FakeClient()
      ..gate = Completer<EnrollmentOutcome>()
      ..outcome = EnrollmentOutcome.approved;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pump();

    // Back out while the request is in flight, then let it land.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    client.gate!.complete(EnrollmentOutcome.approved);
    await tester.pumpAndSettle();

    // Without the mounted guards this fails with "setState()
    // called after dispose()" on its own.
    expect(tester.takeException(), isNull);
  });

  testWidgets('a 403 landing after back-out is dropped the same way', (
    tester,
  ) async {
    final client = _FakeClient()
      ..gate = Completer<EnrollmentOutcome>()
      ..outcome = EnrollmentOutcome.approved;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pump();

    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    client.gate!.completeError(
      ApiException(403, 'forbidden', 'device is deleted'),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a scanned code lands in the field and enrolls', (tester) async {
    final client = _FakeClient()
      ..gate = Completer<EnrollmentOutcome>()
      ..outcome = EnrollmentOutcome.approved;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    // The scanner route is pushed but never built (no camera in
    // tests); popping it with the string covers the enrollment
    // screen's popped-string handling.
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pop('SCANNED-CODE');
    await tester.pump();

    // Mid-flight: the doors (and the code field) are still mounted,
    // and the scanned code is visible in it for correction.
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('enrollment-code')))
          .controller!
          .text,
      'SCANNED-CODE',
    );

    client.gate!.complete(EnrollmentOutcome.approved);
    await tester.pumpAndSettle();

    expect(client.registrations.single.$1, 'SCANNED-CODE');
    expect(find.text('Enrolled — this device can contribute'), findsOneWidget);
  });

  // #52: the scan is the full bootstrap. A v1 envelope carries the
  // endpoint; a non-official domain is confirmed once, then the
  // endpoint is consumed and persisted — the code door enrolls
  // against it with zero typing.
  testWidgets(
    'a v1 QR with a non-official domain is confirmed once, then enrolls',
    (tester) async {
      final client = _FakeClient()..outcome = EnrollmentOutcome.approved;
      final store = _FakeCredentialStore(
        endpoint: 'https://svc.example',
        appToken: 'app-token',
      );
      await tester.pumpWidget(_harness(client: client, store: store));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pop('{"v":1,"code":"QR1CODE23","url":"https://club.example"}');
      await tester.pumpAndSettle();

      // The confirm names the domain before anything is consumed.
      expect(find.text('Connect to club.example?'), findsOneWidget);
      expect(client.registrations, isEmpty);
      expect(store.endpointWrites, isEmpty);

      await tester.tap(
        find.byKey(const ValueKey('enrollment-confirm-connect')),
      );
      await tester.pumpAndSettle();

      // Consumed: endpoint + code from the payload, the QR's endpoint
      // persisted as this device's service, enrollment against it.
      expect(client.registrations.single.$1, 'QR1CODE23');
      expect(client.bases.single, Uri.parse('https://club.example'));
      expect(store.endpointWrites, ['https://club.example']);
      expect(
        tester
            .widget<TextField>(
              find.byKey(const ValueKey('enrollment-endpoint')),
            )
            .controller!
            .text,
        'https://club.example',
      );
      expect(
        find.text('Enrolled — this device can contribute'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a declined non-official QR changes nothing', (tester) async {
    final client = _FakeClient();
    final store = _FakeCredentialStore(
      endpoint: 'https://svc.example',
      appToken: 'app-token',
    );
    await tester.pumpWidget(_harness(client: client, store: store));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pop('{"v":1,"code":"QR1CODE23","url":"https://club.example"}');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-confirm-cancel')));
    await tester.pumpAndSettle();

    expect(client.registrations, isEmpty);
    expect(store.endpointWrites, isEmpty);
    // The scan scroll pushed the connection section out of the lazy
    // list's cache — scroll back to the top before reading the
    // field (the settings tests' pattern).
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('enrollment-endpoint')))
          .controller!
          .text,
      'https://svc.example', // the stored override stands
    );
    expect(find.text('Not enrolled yet'), findsOneWidget);
  });

  testWidgets('a QR with an insecure endpoint is refused with the reason', (
    tester,
  ) async {
    final client = _FakeClient();
    final store = _FakeCredentialStore(
      endpoint: 'https://svc.example',
      appToken: 'app-token',
    );
    await tester.pumpWidget(_harness(client: client, store: store));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .pop('{"v":1,"code":"QR1CODE23","url":"http://club.example"}');
    await tester.pumpAndSettle();

    // #57's policy holds for QR-carried endpoints too: cleartext to
    // a non-loopback host is refused before any confirm.
    expect(
      find.text('The endpoint must use https — plain http only for localhost'),
      findsOneWidget,
    );
    expect(client.registrations, isEmpty);
    expect(store.endpointWrites, isEmpty);
  });

  testWidgets(
    'a future-version QR asks for an app update instead of failing as a bad code',
    (tester) async {
      final client = _FakeClient();
      await tester.pumpWidget(
        _harness(client: client, store: _configuredStore),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
      tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .pop('{"v":2,"code":"QR1CODE23","url":"https://club.example"}');
      await tester.pumpAndSettle();

      expect(
        find.text('This QR code needs a newer version of the app.'),
        findsOneWidget,
      );
      expect(client.registrations, isEmpty);
    },
  );

  // #54: a 401 at the gate is a dead token generation (or a dev's
  // mistyped token) — named as such, not a generic failure.
  testWidgets('a refused app token explains itself', (tester) async {
    final client = _FakeClient()
      ..failure = ApiException(401, 'unauthorized', 'no');
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "The service refused this app's token. If you entered it by hand, "
        'check it; otherwise this app version is too old — update it.',
      ),
      findsOneWidget,
    );
    expect(client.registrations, isEmpty);
  });

  testWidgets('a cancelled scan changes nothing', (tester) async {
    final client = _FakeClient();
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-scan')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-scan')));
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();

    expect(client.registrations, isEmpty);
    expect(find.text('Not enrolled yet'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const ValueKey('enrollment-code')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('a rejected request surfaces its state and reopens the doors', (
    tester,
  ) async {
    // Status lands mid-flow: the entry refresh must see the
    // never-enrolled 404, not the rejection that comes later.
    final client = _FakeClient()..outcome = EnrollmentOutcome.pending;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();

    client.status = EnrollmentStatus.rejected;
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();

    expect(find.text('Rejected — request again or use a code'), findsOneWidget);
    // Rejection is not deletion: the doors come back.
    expect(find.byKey(const ValueKey('enrollment-submit')), findsOneWidget);
    expect(find.byKey(const ValueKey('enrollment-fresh')), findsNothing);
  });

  testWidgets('an expired request surfaces its state', (tester) async {
    // Status lands mid-flow, after the request — same shape as the
    // rejected-request test.
    final client = _FakeClient()..outcome = EnrollmentOutcome.pending;
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    await tester.ensureVisible(
      find.byKey(const ValueKey('enrollment-request')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-request')));
    await tester.pumpAndSettle();

    client.status = EnrollmentStatus.expired;
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-check')));
    await tester.pumpAndSettle();

    expect(find.text('Request expired — try again'), findsOneWidget);
    expect(find.byKey(const ValueKey('enrollment-submit')), findsOneWidget);
  });

  testWidgets('the entered app token is persisted on enroll', (tester) async {
    final client = _FakeClient()..outcome = EnrollmentOutcome.approved;
    final store = _FakeCredentialStore(
      endpoint: 'https://svc.example',
      appToken: 'app-token',
    );
    await tester.pumpWidget(_harness(client: client, store: store));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-app-token')),
      'new-token',
    );
    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    // The token field survives restarts via this write — nothing
    // else in the app persists it.
    expect(store.appTokenWrites, ['new-token']);
    expect(client.registrations.single.$1, 'AB1CD2EFGH');
  });

  testWidgets('a failed identity mint is retried and surfaces its reason', (
    tester,
  ) async {
    final client = _FakeClient();
    final identities = _FakeIdentityStore()
      ..failure = StateError('keychain unavailable');
    await tester.pumpWidget(
      _harness(client: client, store: _configuredStore, identities: identities),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')),
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')));
    await tester.pumpAndSettle();

    // The tap re-attempted the mint (the doors' "try again" is
    // real) and the failure surfaced with its technical reason
    // instead of an unhandled async error.
    expect(client.registrations, isEmpty);
    expect(find.textContaining('keychain unavailable'), findsOneWidget);
  });

  testWidgets('stacked screens act on the current identity, not a snapshot', (
    tester,
  ) async {
    // A double-tapped tile stacks two enrollment screens. The top
    // one goes dead and fresh-starts (minting a new identity); the
    // lower one's snapshot is now stale — its door action must
    // resolve the current identity from the service, not destroy
    // it by acting (or fresh-starting) on the stale one.
    final client = _FakeClient()
      ..failure = ApiException(403, 'forbidden', 'device is deleted');
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    String bottomDeviceId() =>
        (tester
                    .widget<ListTile>(
                      find.byKey(const ValueKey('enrollment-device-id')).first,
                    )
                    .subtitle
                as SelectableText)
            .data!;
    final oldId = bottomDeviceId();

    // Stack the second screen (the double-tap).
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .push(
          MaterialPageRoute<void>(builder: (_) => const EnrollmentScreen()),
        );
    await tester.pumpAndSettle();

    // Top screen: dead identity, then the fresh start mints a new one.
    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')).last,
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('enrollment-fresh')), findsOneWidget);

    client
      ..failure = null
      ..outcome = EnrollmentOutcome.approved;
    await tester.ensureVisible(find.byKey(const ValueKey('enrollment-fresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('enrollment-fresh')));
    await tester.pumpAndSettle();
    final newId =
        (tester
                    .widget<ListTile>(
                      find.byKey(const ValueKey('enrollment-device-id')).last,
                    )
                    .subtitle
                as SelectableText)
            .data!;
    expect(newId, isNot(oldId));

    // Back to the bottom screen: its snapshot still shows the dead
    // identity, but its door resolves the live one from the service.
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pumpAndSettle();
    expect(bottomDeviceId(), oldId); // the stale display…

    await tester.enterText(
      find.byKey(const ValueKey('enrollment-code')).first,
      'AB1CD2EFGH',
    );
    await tester.tap(find.byKey(const ValueKey('enrollment-submit')).first);
    await tester.pumpAndSettle();

    // …but the registration used the current identity, and the
    // display syncs to it.
    expect(client.registrations.single.$2, newId);
    expect(bottomDeviceId(), newId);
    expect(find.text('Enrolled — this device can contribute'), findsOneWidget);
  });

  // #44: the data right, in-app. The button appears once an identity
  // exists, confirms once, and reports what left the service.
  testWidgets('delete-my-data confirms, then deletes and reports', (
    tester,
  ) async {
    final client = _FakeClient();
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    // The data-right section sits below the fold — scroll until the
    // lazy list builds it (ensureVisible needs the widget to exist).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('delete-my-data')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-my-data')));
    await tester.pumpAndSettle();

    // The confirm dialog explains the scope before anything moves.
    expect(find.text('Delete everything?'), findsOneWidget);
    expect(client.deleteCalls, isEmpty);

    await tester.tap(find.byKey(const ValueKey('delete-data-confirm')));
    await tester.pumpAndSettle();

    expect(client.deleteCalls.single.$1, Uri.parse('https://svc.example'));
    expect(client.deleteCalls.single.$2, 'app-token');
    expect(find.text('42 objects deleted from the service'), findsOneWidget);
  });

  testWidgets('a cancelled delete changes nothing', (tester) async {
    final client = _FakeClient();
    await tester.pumpWidget(_harness(client: client, store: _configuredStore));
    await tester.pumpAndSettle();

    // The data-right section sits below the fold — scroll until the
    // lazy list builds it (ensureVisible needs the widget to exist).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('delete-my-data')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-my-data')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete-data-cancel')));
    await tester.pumpAndSettle();

    expect(client.deleteCalls, isEmpty);
  });
}
