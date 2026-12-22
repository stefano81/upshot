/// The admin screen (#36, app half) against fakes: the admin API
/// and the credential store are provider seams, the same pattern
/// the repository and photo store use — no real IO, no real HTTP
/// under the widget test's fake-async clock.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/service/admin_api.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/ui/admin_screen.dart';
import 'package:upshot/ui/enrollment_qr_view.dart';

/// Records every call and answers from canned state — immediate
/// futures, per the suite's fake-async constraint.
class _FakeApi extends AdminApi {
  _FakeApi() : super(client: _NoClient());

  final List<int> mintCounts = [];
  final List<(String deviceId, bool approve)> decisions = [];
  final List<String> promotions = [];
  List<MintedCode> minted = const [];
  List<EnrollmentInfo> pending = const [];
  AdminApiException? failure;
  String healthVersion = '0.1.0-test';

  @override
  Future<String> serviceHealth(Uri base) async => healthVersion;

  @override
  Future<List<MintedCode>> mintCodes({
    required Uri base,
    required String token,
    int count = 1,
    int ttlSeconds = 14 * 24 * 3600,
  }) async {
    if (failure != null) throw failure!;
    mintCounts.add(count);
    return minted;
  }

  @override
  Future<List<EnrollmentInfo>> listEnrollments({
    required Uri base,
    required String token,
    String status = 'pending',
  }) async => pending;

  @override
  Future<void> decideEnrollment({
    required Uri base,
    required String token,
    required String deviceId,
    required bool approve,
  }) async {
    if (failure != null) throw failure!;
    decisions.add((deviceId, approve));
    // The screen refreshes after deciding; the approved row leaves
    // the queue.
    pending = [
      for (final e in pending)
        if (e.deviceId != deviceId) e,
    ];
  }

  @override
  Future<PromotionResult> promoteDevice({
    required Uri base,
    required String token,
    required String deviceId,
  }) async {
    if (failure != null) throw failure!;
    promotions.add(deviceId);
    return (adminId: 'admin-id-1', secret: 'promo-secret');
  }
}

/// Never used — every method is overridden; the real transport must
/// not exist in tests.
class _NoClient implements http.Client {
  @override
  Object noSuchMethod(Invocation invocation) =>
      throw StateError('the fake API must not hit a transport');
}

/// The signature door's fake: the promoted device's signed admin
/// actions, recording what the screen asked of them.
class _FakeSignedClient extends CollectionClient {
  _FakeSignedClient() : super(client: _NoClient());

  final List<int> mintCounts = [];
  final List<(String, bool)> decisions = [];
  final List<String> promotions = [];
  List<MintedCode> minted = const [];
  List<EnrollmentInfo> pending = const [];
  AdminApiException? failure;

  @override
  Future<List<MintedCode>> adminMintCodes({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    int count = 1,
    int ttlSeconds = 14 * 24 * 3600,
  }) async {
    if (failure != null) throw failure!;
    mintCounts.add(count);
    return minted;
  }

  @override
  Future<List<EnrollmentInfo>> adminListEnrollments({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    String status = 'pending',
  }) async => pending;

  @override
  Future<void> adminDecideEnrollment({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    required String deviceId,
    required bool approve,
  }) async {
    if (failure != null) throw failure!;
    decisions.add((deviceId, approve));
    pending = [
      for (final e in pending)
        if (e.deviceId != deviceId) e,
    ];
  }

  @override
  Future<PromotionResult> adminPromoteDevice({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
    required String deviceId,
  }) async {
    if (failure != null) throw failure!;
    promotions.add(deviceId);
    return (adminId: 'admin-id-2', secret: 'promo-secret');
  }
}

class _FakeStore implements AdminCredentialStore {
  String? secret;
  String? token;
  String? endpoint;

  @override
  Future<String?> readAdminSecret() async => secret;

  @override
  Future<void> writeAdminSecret(String? secret) async => this.secret = secret;

  @override
  Future<String?> readToken() async => token;

  @override
  Future<String?> readAppToken() async => null;

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<void> writeToken(String? token) async => this.token = token;

  @override
  Future<String?> readEndpoint() async => endpoint;

  @override
  Future<void> writeEndpoint(String? endpoint) async =>
      this.endpoint = endpoint;

  @override
  Future<bool> readAdminVerified() async => false;

  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

const _testEndpoint = 'https://svc.example';
const _testToken = 'operator-token';
const _testSecret = 'promo-secret';

Widget _harness({
  required AdminApi api,
  required AdminCredentialStore store,
  CollectionClient? client,
  DeviceIdentityStore? identities,
}) => ProviderScope(
  overrides: [
    adminApiProvider.overrideWithValue(api),
    adminCredentialStoreProvider.overrideWithValue(store),
    collectionClientProvider.overrideWithValue(client ?? _FakeSignedClient()),
    // The real identity service over the fake store — pure-Dart
    // Ed25519, no platform channels (the enrollment suite's seam).
    deviceIdentityStoreProvider.overrideWithValue(
      identities ?? _FakeIdentityStore(),
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const AdminScreen(),
  ),
);

/// The identity-store fake (the enrollment suite's shape).
class _FakeIdentityStore implements DeviceIdentityStore {
  Uint8List? seed;

  @override
  Future<Uint8List?> readSeed() async => seed;

  @override
  Future<void> writeSeed(Uint8List seed) async => this.seed = seed;

  @override
  Future<void> clear() async => seed = null;
}

Future<void> _configure(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('admin-endpoint')),
    _testEndpoint,
  );
  await tester.enterText(find.byKey(const ValueKey('admin-token')), _testToken);
}

/// Endpoint + promotion secret, no token — the signature door's
/// configuration.
Future<void> _configureSigned(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('admin-endpoint')),
    _testEndpoint,
  );
  await tester.enterText(
    find.byKey(const ValueKey('admin-secret')),
    _testSecret,
  );
}

/// A store whose endpoint read hangs until the test completes it —
/// the shape of a slow secure-storage read.
class _CompleterStore implements AdminCredentialStore {
  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  _CompleterStore({required this.endpoint});

  final Future<String?> endpoint;

  @override
  Future<String?> readAppToken() async => null;

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<String?> readEndpoint() => endpoint;

  @override
  Future<String?> readToken() async => null;

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<void> writeEndpoint(String? endpoint) async {}

  @override
  Future<bool> readAdminVerified() async => false;

  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

void main() {
  testWidgets('actions without credentials explain themselves', (tester) async {
    await tester.pumpWidget(_harness(api: _FakeApi(), store: _FakeStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        "Set the endpoint and an admin credential first — the admin token or this device's promotion secret",
      ),
      findsOneWidget,
    );
  });

  testWidgets('a fresh install leaves the endpoint field empty', (
    tester,
  ) async {
    await tester.pumpWidget(_harness(api: _FakeApi(), store: _FakeStore()));
    await tester.pumpAndSettle();

    // No built-in default (the #53 default fell, 2026-12-21): the
    // operator types the service, or a QR delivered it elsewhere.
    final field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('admin-endpoint')),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.controller.text, '');
  });

  testWidgets('a plain-http remote endpoint is refused as insecure', (
    tester,
  ) async {
    final api = _FakeApi();
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('admin-endpoint')),
      'http://svc.example',
    );
    await tester.enterText(
      find.byKey(const ValueKey('admin-token')),
      _testToken,
    );
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    // Refused before any call exists — and with the reason (#57).
    expect(api.mintCounts, isEmpty);
    expect(
      find.text('The endpoint must use https — plain http only for localhost'),
      findsOneWidget,
    );
  });

  testWidgets('mints codes, shows them as QR + text, persists credentials', (
    tester,
  ) async {
    final api = _FakeApi()
      ..minted = [MintedCode(code: 'AB1CD2EFGH', expiresAt: _daysFromNow(14))];
    final store = _FakeStore();
    await tester.pumpWidget(_harness(api: api, store: store));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    // The QR carries the v1 envelope — the code plus the endpoint
    // this mint ran against (#52) — and nothing else: no token key
    // anywhere in the payload (the codec test pins the shape; this
    // pins what the screen actually renders).
    final qr = tester.widget<EnrollmentQrView>(
      find.descendant(
        of: find.byKey(const ValueKey('admin-code-AB1CD2EFGH')),
        matching: find.byType(EnrollmentQrView),
      ),
    );
    expect(qr.payload.code, 'AB1CD2EFGH');
    expect(qr.payload.endpoint, _testEndpoint);
    expect(qr.payload.encode().contains('token'), isFalse);
    expect(find.text('AB1CD2EFGH'), findsOneWidget);

    // Credentials persisted through the store seam.
    expect(api.mintCounts, [1]);
    expect(store.endpoint, _testEndpoint);
    expect(store.token, _testToken);
  });

  testWidgets('the mint count is selectable', (tester) async {
    final api = _FakeApi();
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    // The segments carry no keys of their own; the '10' label is
    // unique on the screen.
    await tester.tap(find.text('10'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    expect(api.mintCounts, [10]);
  });

  testWidgets('check connection reports the service version', (tester) async {
    final api = _FakeApi()..healthVersion = '9.9.9';
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.tap(find.byKey(const ValueKey('admin-check')));
    await tester.pumpAndSettle();

    expect(find.text('Service version: 9.9.9'), findsOneWidget);
  });

  testWidgets('pending enrollments list, approve refreshes the queue', (
    tester,
  ) async {
    final api = _FakeApi()
      ..pending = [
        EnrollmentInfo(
          deviceId: '0123456789abcdef0123456789abcdef',
          publicKey: 'cHVi',
          status: 'pending',
          platform: 'android',
          appVersion: '0.4.0+42',
          createdAt: _daysFromNow(-1),
          expiresAt: _daysFromNow(13),
        ),
      ];
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-refresh')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('admin-refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-refresh')));
    await tester.pumpAndSettle();

    // The row is keyed by deviceId; the title shows platform + short id.
    final rowKey = const ValueKey(
      'admin-enrollment-0123456789abcdef0123456789abcdef',
    );
    expect(find.byKey(rowKey), findsOneWidget);

    await tester.ensureVisible(
      find.byKey(
        const ValueKey('admin-approve-0123456789abcdef0123456789abcdef'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(
        const ValueKey('admin-approve-0123456789abcdef0123456789abcdef'),
      ),
    );
    await tester.pumpAndSettle();

    expect(api.decisions, [('0123456789abcdef0123456789abcdef', true)]);
    // The approved request left the queue.
    expect(
      find.byKey(
        const ValueKey('admin-enrollment-0123456789abcdef0123456789abcdef'),
      ),
      findsNothing,
    );
    expect(
      find.text('No pending enrollment requests. Refresh to check again.'),
      findsOneWidget,
    );
  });

  testWidgets('promote asks for a device id and reports the new admin', (
    tester,
  ) async {
    final api = _FakeApi();
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-promote')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();

    // Cancel first: no promotion, dialog gone.
    await tester.tap(find.byKey(const ValueKey('admin-promote-cancel')));
    await tester.pumpAndSettle();
    expect(api.promotions, isEmpty);
    expect(find.byKey(const ValueKey('admin-promote-device-id')), findsNothing);

    // Then the full flow.
    await tester.ensureVisible(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('admin-promote-device-id')),
      '0123456789abcdef0123456789abcdef',
    );
    await tester.tap(find.byKey(const ValueKey('admin-promote-confirm')));
    await tester.pumpAndSettle();

    expect(api.promotions, ['0123456789abcdef0123456789abcdef']);
    // The minted secret's hand-off dialog precedes the receipt —
    // close it (the dedicated test below covers its contents).
    await tester.tap(find.byKey(const ValueKey('admin-promoted-secret-close')));
    await tester.pumpAndSettle();
    expect(find.text('Promoted; admin id admin-id-1'), findsOneWidget);
  });

  testWidgets('errors surface the technical reason', (tester) async {
    final api = _FakeApi()
      ..failure = AdminApiException(
        409,
        'identity_dead',
        'deviceId is revoked or deleted',
      );
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    expect(
      find.text('Action failed: identity_dead: deviceId is revoked or deleted'),
      findsOneWidget,
    );
  });

  testWidgets('saved credentials fill the fields on entry', (tester) async {
    final store = _FakeStore()
      ..endpoint = _testEndpoint
      ..token = _testToken;
    await tester.pumpWidget(_harness(api: _FakeApi(), store: store));
    await tester.pumpAndSettle();

    String fieldText(String key) => tester
        .widget<EditableText>(
          find.descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(EditableText),
          ),
        )
        .controller
        .text;
    expect(fieldText('admin-endpoint'), _testEndpoint);
    expect(fieldText('admin-token'), _testToken);
  });

  // The regression test for the dispose race: platform-channel reads
  // (secure storage) can complete after the screen is popped, and
  // must not touch the disposed TextEditingControllers. Without the
  // mounted guards this fires "A TextEditingController was used
  // after being disposed".
  testWidgets('a slow credential read never touches disposed controllers', (
    tester,
  ) async {
    final endpoint = Completer<String?>();
    final store = _CompleterStore(endpoint: endpoint.future);
    await tester.pumpWidget(_harness(api: _FakeApi(), store: store));
    await tester.pumpAndSettle();

    // Pop the screen, then let the storage answer.
    await tester.pumpWidget(const SizedBox());
    endpoint.complete(_testEndpoint);
    await tester.pumpAndSettle();
    // Reaching here without an exception is the assertion.
  });

  testWidgets('a promotion secret alone opens the signature door', (
    tester,
  ) async {
    final api = _FakeApi();
    final client = _FakeSignedClient()
      ..minted = [MintedCode(code: 'SIGNEDCODE1', expiresAt: _daysFromNow(14))];
    final store = _FakeStore();
    await tester.pumpWidget(_harness(api: api, store: store, client: client));
    await tester.pumpAndSettle();

    await _configureSigned(tester);
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    // The signed door minted; the bearer door stayed closed.
    expect(client.mintCounts, [1]);
    expect(api.mintCounts, isEmpty);
    expect(find.text('SIGNEDCODE1'), findsOneWidget);

    // The secret persisted like the token does.
    expect(store.secret, _testSecret);
    expect(store.token, isNull);
  });

  testWidgets('the typed token wins over the signature door', (tester) async {
    final api = _FakeApi();
    final client = _FakeSignedClient();
    await tester.pumpWidget(
      _harness(api: api, store: _FakeStore(), client: client),
    );
    await tester.pumpAndSettle();

    await _configure(tester); // endpoint + token
    await tester.enterText(
      find.byKey(const ValueKey('admin-secret')),
      _testSecret,
    );
    await tester.tap(find.byKey(const ValueKey('admin-mint')));
    await tester.pumpAndSettle();

    // The gate's precedence, on the screen: the bearer acted, the
    // signature door stayed closed.
    expect(api.mintCounts, [1]);
    expect(client.mintCounts, isEmpty);
  });

  testWidgets('promote shows the minted secret once for hand-off', (
    tester,
  ) async {
    final api = _FakeApi();
    await tester.pumpWidget(_harness(api: api, store: _FakeStore()));
    await tester.pumpAndSettle();

    await _configure(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-promote')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('admin-promote-device-id')),
      '0123456789abcdef0123456789abcdef',
    );
    await tester.tap(find.byKey(const ValueKey('admin-promote-confirm')));
    await tester.pumpAndSettle();

    // The secret's one clear moment: the hand-off dialog, copyable.
    expect(find.text('promo-secret'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('admin-promoted-secret-copy')));
    await tester.pumpAndSettle();
    expect(find.text('Secret copied'), findsOneWidget);

    // The copied-feedback snackbar queues ahead of the receipt —
    // let its 4 s timer run out before closing the dialog.
    await tester.pump(const Duration(seconds: 4, milliseconds: 100));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-promoted-secret-close')));
    await tester.pumpAndSettle();

    // Then the adminId receipt, and the secret is gone.
    expect(find.text('Promoted; admin id admin-id-1'), findsOneWidget);
    expect(find.text('promo-secret'), findsNothing);
  });
}

DateTime _daysFromNow(int days) => DateTime.fromMillisecondsSinceEpoch(
  (DateTime.now().millisecondsSinceEpoch) + days * 24 * 3600 * 1000,
  isUtc: true,
);
