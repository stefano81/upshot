/// The admin screen (#36, app half) against fakes: the admin API
/// and the credential store are provider seams, the same pattern
/// the repository and photo store use — no real IO, no real HTTP
/// under the widget test's fake-async clock.
library;

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'package:upshot/app_info.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/service/admin_api.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/ui/admin_screen.dart';
import 'package:upshot/ui/enrollment_qr_view.dart';

/// Belt-and-braces (#53): the prefill tests assert the built-in
/// default as a constant against fakes — nothing dials the
/// endpoint — but they are skipped on CI anyway, so the suite
/// can never come to depend on the official instance while it is
/// dev-mode infrastructure.
final bool _onCi = Platform.environment['CI'] == 'true';

/// Records every call and answers from canned state — immediate
/// futures, per the suite's fake-async constraint.
class _FakeApi extends AdminApi {
  _FakeApi() : super(client: _NoClient());

  final List<int> mintCounts = [];
  final List<(String deviceId, bool approve)> decisions = [];
  final List<String> promotions = [];
  List<MintedCode> minted = const [];
  List<EnrollmentInfo> pending = const [];
  Object? failure;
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
  Future<String> promoteDevice({
    required Uri base,
    required String token,
    required String deviceId,
  }) async {
    if (failure != null) throw failure!;
    promotions.add(deviceId);
    return 'admin-id-1';
  }
}

/// Never used — every method is overridden; the real transport must
/// not exist in tests.
class _NoClient implements http.Client {
  @override
  Object noSuchMethod(Invocation invocation) =>
      throw StateError('the fake API must not hit a transport');
}

class _FakeStore implements AdminCredentialStore {
  String? token;
  String? endpoint;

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

Widget _harness({required AdminApi api, required AdminCredentialStore store}) =>
    ProviderScope(
      overrides: [
        adminApiProvider.overrideWithValue(api),
        adminCredentialStoreProvider.overrideWithValue(store),
      ],
      child: MaterialApp(
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AdminScreen(),
      ),
    );

Future<void> _configure(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const ValueKey('admin-endpoint')),
    _testEndpoint,
  );
  await tester.enterText(find.byKey(const ValueKey('admin-token')), _testToken);
}

/// A store whose endpoint read hangs until the test completes it —
/// the shape of a slow secure-storage read.
class _CompleterStore implements AdminCredentialStore {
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
      find.text('Set the endpoint and the admin token first'),
      findsOneWidget,
    );
  });

  testWidgets('a fresh install prefills the official endpoint', (tester) async {
    await tester.pumpWidget(_harness(api: _FakeApi(), store: _FakeStore()));
    await tester.pumpAndSettle();

    // The built-in default (#53), visible and editable — not a
    // silent fallback.
    final field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(const ValueKey('admin-endpoint')),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.controller.text, defaultServiceEndpoint);
  }, skip: _onCi);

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
    await tester.tap(find.byKey(const ValueKey('admin-promote')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('admin-promote-device-id')),
      '0123456789abcdef0123456789abcdef',
    );
    await tester.tap(find.byKey(const ValueKey('admin-promote-confirm')));
    await tester.pumpAndSettle();

    expect(api.promotions, ['0123456789abcdef0123456789abcdef']);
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
}

DateTime _daysFromNow(int days) => DateTime.fromMillisecondsSinceEpoch(
  (DateTime.now().millisecondsSinceEpoch) + days * 24 * 3600 * 1000,
  isUtc: true,
);
