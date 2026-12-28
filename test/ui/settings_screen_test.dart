import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart' show XFile;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/app_info.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/domain/target_face.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/recognition/engine.dart';
import 'package:upshot/recognition/open_cv_engine.dart';
import 'package:upshot/service/admin_api.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/service/collection_client.dart';
import 'package:upshot/service/device_identity.dart';
import 'package:upshot/service/transport.dart';
import 'package:upshot/ui/magnifier_lens.dart';
import 'package:upshot/ui/settings_controller.dart';
import 'package:upshot/ui/settings_group.dart';
import 'package:upshot/ui/settings_screen.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'scoring_flow_test.dart' show pumpApp;

/// Records the URLs the About section asks the OS to open — the
/// same seam image_picker and the share sheet use in these tests.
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

/// The admin screen loads its credentials on entry; the secure
/// storage plugin has no test implementation, so navigating into it
/// from settings needs the store seam too.
class _NullAdminStore implements AdminCredentialStore {
  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  @override
  Future<String?> readToken() async => null;

  @override
  Future<String?> readAppToken() async => null;

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<String?> readEndpoint() async => null;

  @override
  Future<void> writeEndpoint(String? endpoint) async {}

  @override
  Future<bool> readAdminVerified() async => false;

  @override
  Future<void> writeAdminVerified(bool verified) async {}
}

// The verified-admin gate (#49) against fakes: the credential
// store, the admin API, and the device-signed client are all
// provider seams, so the gate's every path runs without a real
// network — and the no-credentials path is pinned to zero calls.

/// Never used — every method the gate reaches is overridden; a
/// real transport must not exist in these tests.
class _NoHttpClient implements http.Client {
  @override
  Object noSuchMethod(Invocation invocation) =>
      throw StateError('the gate must not hit a transport');
}

class _GateStore implements AdminCredentialStore {
  @override
  Future<String?> readAdminSecret() async => null;

  @override
  Future<void> writeAdminSecret(String? secret) async {}

  _GateStore({this.token, this.endpoint, this.verified = false});

  final String? token;
  final String? endpoint;
  bool verified;
  final List<bool> verifiedWrites = [];

  @override
  Future<String?> readToken() async => token;

  @override
  Future<void> writeToken(String? token) async {}

  @override
  Future<String?> readAppToken() async => null;

  @override
  Future<void> writeAppToken(String? token) async {}

  @override
  Future<String?> readEndpoint() async => endpoint;

  @override
  Future<void> writeEndpoint(String? endpoint) async {}

  @override
  Future<bool> readAdminVerified() async => verified;

  @override
  Future<void> writeAdminVerified(bool value) async {
    verified = value;
    verifiedWrites.add(value);
  }
}

class _GateApi extends AdminApi {
  _GateApi() : super(client: _NoHttpClient());

  final List<(Uri, String)> meCalls = [];
  ApiException? meFailure;

  /// The echo a successful me() returns — the count varies per
  /// test, the kind does not.
  AdminActorEcho echo = const AdminActorEcho(kind: 'operator');

  @override
  Future<AdminActorEcho> me({required Uri base, required String token}) async {
    if (meFailure != null) throw meFailure!;
    meCalls.add((base, token));
    return echo;
  }
}

class _GateCollectionClient extends CollectionClient {
  _GateCollectionClient() : super(client: _NoHttpClient());

  final List<Uri> adminMeCalls = [];
  ApiException? adminMeFailure;

  @override
  Future<AdminActorEcho> adminMe({
    required Uri base,
    required DeviceIdentity identity,
    String? secret,
  }) async {
    if (adminMeFailure != null) throw adminMeFailure!;
    adminMeCalls.add(base);
    return AdminActorEcho(kind: 'admin', deviceId: identity.deviceId);
  }
}

class _GateIdentityStore implements DeviceIdentityStore {
  _GateIdentityStore(this.seed);

  final Uint8List? seed;

  @override
  Future<Uint8List?> readSeed() async => seed;

  @override
  Future<void> writeSeed(Uint8List seed) async {}

  @override
  Future<void> clear() async {}
}

Widget _gateHarness({
  required AdminCredentialStore store,
  required _GateApi api,
  required _GateCollectionClient client,
  Uint8List? seed,
}) => ProviderScope(
  overrides: [
    packageInfoProvider.overrideWith(
      (ref) => PackageInfo(
        appName: 'upshot',
        packageName: 'com.github.stefano81.upshot',
        version: '1.2.3',
        buildNumber: '42',
      ),
    ),
    adminCredentialStoreProvider.overrideWithValue(store),
    adminApiProvider.overrideWithValue(api),
    collectionClientProvider.overrideWithValue(client),
    // Real Ed25519 over the fake store — pure Dart, no channels;
    // a seed means an identity exists, no seed means none.
    deviceIdentityProvider.overrideWithValue(
      DeviceIdentityService(store: _GateIdentityStore(seed)),
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const SettingsScreen(),
  ),
);

Widget _harness({double textScale = 1.0}) => ProviderScope(
  // A fixed build identity: the footer must name the build exactly,
  // deterministically in tests.
  overrides: [
    packageInfoProvider.overrideWith(
      (ref) => PackageInfo(
        appName: 'upshot',
        packageName: 'com.github.stefano81.upshot',
        version: '1.2.3',
        buildNumber: '42',
      ),
    ),
    adminCredentialStoreProvider.overrideWithValue(_NullAdminStore()),
  ],
  child: MaterialApp(
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: const SettingsScreen(),
  ),
);

/// The segment Material rects of an expanded SegmentedButton, in
/// visual order. These are the actual hit/paint bounds, not just
/// the label text, so they catch selection-dependent geometry.
List<Rect> _segmentRects(WidgetTester tester, Key key) {
  final materials = find.descendant(
    of: find.byKey(key),
    matching: find.byType(Material),
  );
  return [
    for (final element in materials.evaluate())
      if ((element.widget as Material).type == MaterialType.button)
        tester.getRect(find.byWidget(element.widget)),
  ];
}

/// Every selection state must keep the same control rect, segment
/// rects, and single-line labels — the fixed-geometry acceptance
/// from #132.
Future<void> _expectFixedSegments(
  WidgetTester tester,
  Key key,
  List<String> labels,
) async {
  final control = find.byKey(key);
  // Later settings sections can push a control past the lazy list's
  // built range; scroll it into existence before measuring it.
  if (control.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      control,
      200,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  final controlRect = tester.getRect(control);
  final segments = _segmentRects(tester, key);
  expect(segments, hasLength(labels.length));
  for (var i = 1; i < segments.length; i++) {
    expect(segments[i].width, closeTo(segments.first.width, 0.1));
  }

  for (final label in labels) {
    final text = find.descendant(of: control, matching: find.text(label));
    await tester.tap(text);
    await tester.pumpAndSettle();

    expect(tester.getRect(control), controlRect);
    final current = _segmentRects(tester, key);
    expect(current, hasLength(segments.length));
    for (var i = 0; i < segments.length; i++) {
      expect(current[i], segments[i]);
    }
    // At the large-font step a second line would mean a wrapping
    // regression ("Syste/m", "Hybrid" on three lines).
    expect(tester.getRect(text).height, lessThan(36));
  }
}

void _useLogicalSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows both settings with their defaults', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // Defaults: peak engine, auto calibration, imperial
    // units, system theme.
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.imperial});
    // The theme section sits below units — scroll it into the lazy
    // list before reading its state.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('theme-choice')),
      200,
    );
    final themeButton = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('theme-choice')),
    );
    expect(themeButton.selected, {ThemeMode.system});
    // Developer mode defaults off everywhere — diagnostics are
    // opt-in, including in debug builds (tests run debug). The
    // language section pushed the toggle below the fold — scroll
    // to it first.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    // ensureVisible can leave the tile just below the fold when the
    // list is at its extent; nudge it fully into view.
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Developer mode'), findsWidgets);
    expect(find.textContaining('On by default in debug builds'), findsNothing);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('developer-mode-toggle')),
          )
          .value,
      isFalse,
    );
    // The diagnostics stay hidden until the toggle flips on — the
    // recognition-data rows included, developer-mode territory
    // again.
    expect(find.byKey(const ValueKey('contrast-threshold')), findsNothing);
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('recognition-data-toggle')), findsNothing);

    // Switched on, the recognition controls and the sliders appear
    // — the developer-mode content sits below the fold in the test
    // viewport. (The M0 record switch retired with #44 — recording
    // follows consent.)
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    // The recognition engine's controls live inside developer mode
    // now — the pipeline stages first.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('calibration-choice')),
      200,
    );
    expect(find.text('Face alignment'), findsOneWidget);
    expect(find.text('Impact detection'), findsOneWidget);
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.auto});
    expect(calibrationButton.segments.map((segment) => segment.value), [
      CalibrationMode.manual,
      CalibrationMode.auto,
      CalibrationMode.contour,
      CalibrationMode.neural,
    ]);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('engine-choice')),
      200,
    );
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.hybrid});
    // The keep-photos switch (photo persistence for debugging) sits
    // below the recognition-data rows in the developer block — off
    // by default like every diagnostic.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('keep-photos-toggle')),
      200,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('keep-photos-toggle')),
          )
          .value,
      isFalse,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('contrast-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('contrast-threshold')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsNothing,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('score-threshold')), findsOneWidget);
  });

  testWidgets('the pre-split calibration storage migrates to one mode', (
    tester,
  ) async {
    // Before the split: automatic + the learned pipeline in its own
    // key. It must come back as the single neural mode, and the old
    // key must be folded away.
    SharedPreferences.setMockInitialValues({
      'recognition.calibration': 'automatic',
      'recognition.taskBPipeline': 'learned',
    });
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    // The recognition controls live inside developer mode now.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('calibration-choice')),
      200,
    );

    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.neural});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('recognition.taskBPipeline'), isFalse);
  });

  testWidgets('the pre-split automatic default migrates to auto', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'recognition.calibration': 'automatic',
      'recognition.taskBPipeline': 'classical',
    });
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    // The recognition controls live inside developer mode now.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('calibration-choice')),
      200,
    );

    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.auto});
  });

  testWidgets('the About screen names the build and links the repo', (
    tester,
  ) async {
    final launches = <String>[];
    final realLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _RecordingLauncher(launches);
    addTearDown(() => UrlLauncherPlatform.instance = realLauncher);

    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // The About entry pushes the About screen; no inline about rows
    // remain in the panel (#46).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('about-entry')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('about-entry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('version-row')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('about-entry')));
    await tester.pumpAndSettle();

    // Version + build number — the same string M2 will put in the
    // run-record envelope's appVersion.
    expect(find.text('Version'), findsOneWidget);
    expect(find.text('1.2.3+42'), findsOneWidget);

    // The brand marks: the GitHub mark on the repo row, the GNU
    // head on the license row, the Sponsors heart on support
    // (assets/icons/).
    expect(find.byKey(const ValueKey('logo-github')), findsOneWidget);
    expect(find.byKey(const ValueKey('logo-gnu')), findsOneWidget);
    expect(find.byKey(const ValueKey('logo-sponsors')), findsOneWidget);

    // The source row opens the project's public home.
    await tester.ensureVisible(find.byKey(const ValueKey('source-code-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('source-code-row')));
    await tester.pumpAndSettle();

    // #47: the people, the license, and the support entry.
    expect(find.text('Stefano Braghin, Fabio Lorenzi'), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const ValueKey('about-acknowledgement')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('about-acknowledgement')), findsOneWidget);
    expect(find.text('With the support of Millennium Archers'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('about-acknowledgement')));
    await tester.pumpAndSettle();
    expect(find.text('GNU GPL v3'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('about-support')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('about-support')));
    await tester.pumpAndSettle();
    expect(launches, [sourceRepoUrl, millenniumArchersUrl, sponsorsUrl]);
  });

  // The dev easter egg: each tap of the version row shoots one
  // arrow; the sixth completes an indoor end and scores it. The
  // verdict text is English-only by design.
  testWidgets('the About screen scores a six-tap end', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('about-entry')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('about-entry')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('about-entry')));
    await tester.pumpAndSettle();

    final row = find.byKey(const ValueKey('version-row'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();

    // Five arrows: an incomplete end stays quiet.
    for (var i = 0; i < 5; i++) {
      await tester.tap(row);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('about-easter-egg')), findsNothing);

    // The sixth completes the end — the snackbar scores it.
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('about-easter-egg')), findsOneWidget);
    expect(
      find.textContaining(RegExp('End complete: .* = \\d+\\.')),
      findsOneWidget,
    );
  });

  // The recognition-data rows sit inside the developer-mode box
  // (#115 folded the card in; before that, behind its toggle): the
  // regular archer's panel never shows them. Placement only — the
  // consent act and its stored receipt are unchanged.
  testWidgets('the recognition-data section needs developer mode', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // Developer mode defaults off — the rows are absent.
    expect(find.byKey(const ValueKey('recognition-data-toggle')), findsNothing);

    // Flipped on, the rows appear inside the developer box, below
    // its toggle — one box, one gate.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('recognition-data-toggle')),
      findsOneWidget,
    );
    // The fold itself: the consent toggle lives in the same
    // SettingsSection as the developer-mode switch, not a card of
    // its own.
    final developerSection = find.ancestor(
      of: find.byKey(const ValueKey('developer-mode-toggle')),
      matching: find.byType(SettingsSection),
    );
    expect(
      find.descendant(
        of: developerSection,
        matching: find.byKey(const ValueKey('recognition-data-toggle')),
      ),
      findsOneWidget,
    );

    // The consent screen is reachable and records the stored
    // receipt exactly as before.
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('consent-agree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('enrollment-entry')), findsOneWidget);

    // The stored receipt records exactly as it does with developer
    // mode on — placement only, the consent act is unchanged.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('recognition.dataConsent'), isTrue);
    expect(prefs.getInt('recognition.consentTextVersion'), 3);
    expect(prefs.getInt('recognition.consentedAt'), isNotNull);

    // Revoking withdraws the enrollment entry and the receipt.
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('enrollment-entry')), findsNothing);
    expect(prefs.getBool('recognition.dataConsent'), isFalse);

    // The admin entry stays hidden without credentials whatever
    // the developer-mode flag says (#49).
    expect(find.byKey(const ValueKey('admin-section')), findsNothing);
  });

  // The verified-admin gate (#49): no credentials → the entry never
  // renders and no admin request is ever made — a regular user's
  // device does not touch the service for this, developer mode or
  // not.
  testWidgets('without credentials the admin entry stays hidden silently', (
    tester,
  ) async {
    final api = _GateApi();
    final client = _GateCollectionClient();
    await tester.pumpWidget(
      _gateHarness(
        store: _GateStore(), // no token, no endpoint, no identity
        api: api,
        client: client,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('admin-section')), findsNothing);
    expect(api.meCalls, isEmpty);
    expect(client.adminMeCalls, isEmpty);
  });

  testWidgets('a stale verified flag without credentials resets', (
    tester,
  ) async {
    final api = _GateApi();
    // Last-known says admin, but the credentials are gone — the
    // persisted yes cannot outlive its credentials.
    final stale = _GateStore(verified: true);
    await tester.pumpWidget(
      _gateHarness(store: stale, api: api, client: _GateCollectionClient()),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('admin-section')), findsNothing);
    expect(stale.verifiedWrites, [false]);
    expect(api.meCalls, isEmpty);
  });

  testWidgets('pending requests replace the admin tile description', (
    tester,
  ) async {
    final api = _GateApi()
      ..echo = const AdminActorEcho(kind: 'operator', pendingEnrollments: 3);
    final store = _GateStore(
      token: 'operator-token',
      endpoint: 'https://svc.example',
    );
    await tester.pumpWidget(
      _gateHarness(store: store, api: api, client: _GateCollectionClient()),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-section')),
      200,
    );
    await tester.pumpAndSettle();

    // The number is the workload — the list and the decision live
    // in the operator CLI, not the app.
    expect(find.text('3 enrollment requests waiting'), findsOneWidget);
  });

  testWidgets(
    'a stored token that verifies shows the entry and opens the admin screen',
    (tester) async {
      final api = _GateApi();
      final store = _GateStore(
        token: 'operator-token',
        endpoint: 'https://svc.example',
      );
      await tester.pumpWidget(
        _gateHarness(store: store, api: api, client: _GateCollectionClient()),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('admin-section')),
        200,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('admin-section')), findsOneWidget);
      expect(api.meCalls, [
        (Uri.parse('https://svc.example'), 'operator-token'),
      ]);
      expect(store.verifiedWrites, [true]);

      // The screen still opens from the entry, and returning from it
      // re-checks (credentials may have changed inside).
      await tester.ensureVisible(find.byKey(const ValueKey('admin-section')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('admin-section')));
      await tester.pumpAndSettle();
      expect(find.text('Service connection'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(api.meCalls, hasLength(2));
    },
  );

  testWidgets('a revoked credential re-hides the entry at the next check', (
    tester,
  ) async {
    final api = _GateApi()..meFailure = ApiException(401, 'unauthorized', 'no');
    final store = _GateStore(
      token: 'revoked-token',
      endpoint: 'https://svc.example',
      verified: true, // last-known — the cold start begins visible
    );
    await tester.pumpWidget(
      _gateHarness(store: store, api: api, client: _GateCollectionClient()),
    );
    await tester.pumpAndSettle();

    // The 401 is the only authoritative no: entry gone, flag cleared.
    expect(find.byKey(const ValueKey('admin-section')), findsNothing);
    expect(store.verifiedWrites, [false]);
  });

  testWidgets('an unreachable service keeps the last-known entry', (
    tester,
  ) async {
    final api = _GateApi()..meFailure = ApiException(0, null, 'request failed');
    final store = _GateStore(
      token: 'operator-token',
      endpoint: 'https://svc.example',
      verified: true,
    );
    await tester.pumpWidget(
      _gateHarness(store: store, api: api, client: _GateCollectionClient()),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-section')),
      200,
    );
    await tester.pumpAndSettle();

    // Offline is not a no — last-known stands, flag untouched.
    expect(find.byKey(const ValueKey('admin-section')), findsOneWidget);
    expect(store.verifiedWrites, isEmpty);
  });

  testWidgets('a promoted device verifies with its own signature', (
    tester,
  ) async {
    final api = _GateApi();
    final client = _GateCollectionClient();
    final store = _GateStore(endpoint: 'https://svc.example'); // no token
    await tester.pumpWidget(
      _gateHarness(
        store: store,
        api: api,
        client: client,
        // A seeded store: the #42 keypair exists, so the signature
        // path is this device's credential.
        seed: Uint8List(32),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('admin-section')),
      200,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('admin-section')), findsOneWidget);
    expect(client.adminMeCalls, [Uri.parse('https://svc.example')]);
    expect(api.meCalls, isEmpty); // the bearer path is not taken
    expect(store.verifiedWrites, [true]);
  });

  // The enrollment entry (#42) appears only once consent is
  // granted — no network call before the opt-in.
  testWidgets('the enrollment entry follows consent', (tester) async {
    // The section lives behind the developer-mode gate — seed it
    // on so the consent flow is reachable.
    SharedPreferences.setMockInitialValues({'debug.developerMode': true});
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('enrollment-entry')), findsNothing);

    // Consent through the screen, then the entry appears.
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('consent-agree')));
    await tester.pumpAndSettle();
    // The dialog is gone and consent is granted.
    expect(find.byKey(const ValueKey('consent-agree')), findsNothing);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('recognition-data-toggle')),
          )
          .value,
      isTrue,
    );
    // The section just grew by the entry — scroll to it.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('enrollment-entry')),
      200,
    );
    expect(find.byKey(const ValueKey('enrollment-entry')), findsOneWidget);
  });

  // The consent gate (#43): off by default, granted only through
  // the consent screen, revocable, with the receipt recorded (text
  // version + timestamp) for the signed upload path to carry.
  testWidgets(
    'the recognition-data consent toggle gates through the consent screen',
    (tester) async {
      // The section lives behind the developer-mode gate — seed it
      // on so the consent flow is reachable.
      SharedPreferences.setMockInitialValues({'debug.developerMode': true});
      await tester.pumpWidget(_harness());
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('recognition-data-toggle')),
        200,
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('recognition-data-toggle')),
            )
            .value,
        isFalse,
      );

      // Switching on shows the terms — the operator's exact wording.
      await tester.ensureVisible(
        find.byKey(const ValueKey('recognition-data-toggle')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
      await tester.pumpAndSettle();
      expect(
        find.text('Help improve Upshot’s recognition engines.'),
        findsOneWidget,
      );
      expect(find.textContaining('never the original'), findsOneWidget);
      expect(find.textContaining('after 90 days'), findsOneWidget);

      // Cancel: no consent.
      await tester.tap(find.byKey(const ValueKey('consent-cancel')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('recognition-data-toggle')),
            )
            .value,
        isFalse,
      );

      // Agree: consent granted, the receipt persisted.
      await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('consent-agree')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('recognition-data-toggle')),
            )
            .value,
        isTrue,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('recognition.dataConsent'), isTrue);
      expect(prefs.getInt('recognition.consentTextVersion'), 3);
      expect(prefs.getInt('recognition.consentedAt'), isNotNull);

      // Revocation is immediate — no dialog, no friction.
      await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('recognition-data-toggle')),
            )
            .value,
        isFalse,
      );
      expect(prefs.getBool('recognition.dataConsent'), isFalse);
    },
  );

  testWidgets('non-English consent falls back to the English v3 text', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'debug.developerMode': true});
    tester.platformDispatcher.localeTestValue = const Locale('de');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();

    expect(
      find.text('Help improve Upshot’s recognition engines.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('not published or redistributed as a dataset'),
      findsOneWidget,
    );
  });

  // #67: a consent agreed against an older text version reads as
  // off to the upload path, and the settings screen re-presents
  // the terms — a material text change must reach a consented
  // device, not only fresh opt-ins.
  testWidgets('a superseded consent re-prompts on the settings screen', (
    tester,
  ) async {
    // Consented at version 2 while the app carries 3. No developer
    // mode: the re-prompt follows consent itself, not the
    // recognition-data section's placement.
    SharedPreferences.setMockInitialValues({
      'recognition.dataConsent': true,
      'recognition.consentTextVersion': 2,
      'recognition.consentedAt': 1700000000,
    });
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // The terms present themselves; agreeing refreshes the
    // receipt to the current version.
    expect(find.byKey(const ValueKey('consent-agree')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('consent-agree')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('consent-agree')), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('recognition.dataConsent'), isTrue);
    expect(prefs.getInt('recognition.consentTextVersion'), 3);
  });

  testWidgets('a current consent does not re-prompt', (tester) async {
    SharedPreferences.setMockInitialValues({
      'recognition.dataConsent': true,
      'recognition.consentTextVersion': 3,
      'recognition.consentedAt': 1700000000,
    });
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('consent-agree')), findsNothing);
  });

  testWidgets('canceling the stale re-prompt keeps consent stored and paused', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'debug.developerMode': true,
      'recognition.dataConsent': true,
      'recognition.consentTextVersion': 1,
      'recognition.consentedAt': 1700000000,
    });
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('consent-cancel')));
    await tester.pumpAndSettle();

    // No refire within the visit; the stored consent is untouched
    // (stale — uploads paused), and the toggle still reads on.
    expect(find.byKey(const ValueKey('consent-agree')), findsNothing);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('recognition-data-toggle')),
          )
          .value,
      isTrue,
    );

    // The switch-on path re-presents the terms; agreeing resumes
    // at the current version. Off first (the revoke), then on.
    await tester.ensureVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('recognition-data-toggle')),
          )
          .value,
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('consent-agree')));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('recognition.dataConsent'), isTrue);
    expect(prefs.getInt('recognition.consentTextVersion'), 3);
  });

  testWidgets('the consent screen links the full privacy policy', (
    tester,
  ) async {
    final launches = <String>[];
    final realLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _RecordingLauncher(launches);
    addTearDown(() => UrlLauncherPlatform.instance = realLauncher);

    // The section lives behind the developer-mode gate — seed it
    // on so the consent flow is reachable.
    SharedPreferences.setMockInitialValues({'debug.developerMode': true});
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('recognition-data-toggle')));
    await tester.pumpAndSettle();
    // The link sits at the bottom of the dialog's own scroll view.
    await tester.ensureVisible(
      find.byKey(const ValueKey('consent-policy-link')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('consent-policy-link')));
    await tester.pumpAndSettle();
    expect(launches, [privacyPolicyUrl]);

    await tester.tap(find.byKey(const ValueKey('consent-cancel')));
    await tester.pumpAndSettle();
  });

  testWidgets('the language choice persists and shows as current', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('language-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();

    // The picker leads with the club locales — English (the
    // default) first — then the rest alphabetically.
    final options = tester
        .widgetList<SimpleDialogOption>(find.byType(SimpleDialogOption))
        .toList();
    expect(options.take(5).map((o) => (o.child as Text).data).toList(), [
      'System default',
      'English',
      'Gaeilge',
      'Italiano',
      'Français',
    ]);

    // Every option shows in its own language, plus the system
    // default (which is also the row's current value — two finds).
    expect(find.text('System default'), findsWidgets);
    expect(find.text('English'), findsOneWidget);
    expect(find.text('Italiano'), findsOneWidget);
    expect(find.text('Français'), findsOneWidget);
    expect(find.text('Gaeilge'), findsOneWidget);
    // The wider federation set (added later, best-effort).
    expect(find.text('Deutsch'), findsOneWidget);
    expect(find.text('Türkçe'), findsOneWidget);
    expect(find.text('Português (Brasil)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('language-it')));
    await tester.pumpAndSettle();

    // Persisted, and the row now names the choice.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app.language'), 'it');
    expect(find.text('Italiano'), findsOneWidget);

    // Back to the system default clears the override.
    await tester.ensureVisible(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('language-system')));
    await tester.pumpAndSettle();
    expect(prefs.getString('app.language'), isNull);
    expect(find.text('System default'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('selectors keep fixed geometry at 360 dp (scale $scale)', (
      tester,
    ) async {
      _useLogicalSize(tester, const Size(360, 800));
      SharedPreferences.setMockInitialValues({'debug.developerMode': true});
      await tester.pumpWidget(_harness(textScale: scale));
      await tester.pumpAndSettle();

      await _expectFixedSegments(tester, const ValueKey('unit-system-choice'), [
        'Imperial',
        'Metric',
      ]);
      await _expectFixedSegments(tester, const ValueKey('theme-choice'), [
        'System',
        'Light',
        'Dark',
      ]);
      await _expectFixedSegments(tester, const ValueKey('engine-choice'), [
        'Hybrid',
        'Peak',
        'Holes',
        'AI',
      ]);
      await _expectFixedSegments(tester, const ValueKey('calibration-choice'), [
        'Manual',
        'Auto',
        'Contour',
        'Neural',
      ]);
    });
  }

  testWidgets('photo-scoring help is reachable from both sections', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'debug.developerMode': true});
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('impact-help')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('impact-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('impact-help')));
    await tester.pumpAndSettle();
    await tester.pumpAndSettle();
    expect(find.text('Photo scoring help'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('alignment-help')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('alignment-help')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('alignment-help')));
    await tester.pumpAndSettle();
    expect(find.text('Photo scoring help'), findsOneWidget);
  });

  testWidgets('the theme choice persists and reloads', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // Dark is a real override — system is the default.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('theme-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('theme-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('app.theme'), 'dark');

    // A fresh screen (and settings controller) shows the stored
    // choice.
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('theme-choice')),
      200,
    );
    final themeButton = tester.widget<SegmentedButton<ThemeMode>>(
      find.byKey(const ValueKey('theme-choice')),
    );
    expect(themeButton.selected, {ThemeMode.dark});
  });

  testWidgets('the lens size choice persists and reloads', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // Small is a real override — large is the default.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('lens-size-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('lens-size-choice')));
    await tester.pumpAndSettle();
    // Drag the slider to its far-left stop.
    await tester.drag(
      find.byKey(const ValueKey('lens-size-choice')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('Small'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('scoring.lensSize'), 'small');

    // A fresh screen (and settings controller) shows the stored
    // choice.
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('lens-size-choice')),
      200,
    );
    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('lens-size-choice')),
    );
    expect(slider.value, LensSize.small.index);
  });

  testWidgets('the lens slider shows a transient size popup', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('lens-size-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('lens-size-choice')));
    await tester.pumpAndSettle();

    // Drag left: the popup appears at the smaller size, then goes
    // away on release.
    final center = tester.getCenter(
      find.byKey(const ValueKey('lens-size-choice')),
    );
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(-120, 0));
    await tester.pump();
    final popup = tester.widget<MagnifierLens>(
      find.byKey(const ValueKey('lens-preview-lens')),
    );
    expect(popup.diameter, lessThan(LensSize.large.diameter));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('lens-preview-lens')), findsNothing);
  });

  testWidgets('the marker-size slider persists and previews', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('marker-size-slider')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('marker-size-slider')),
    );
    await tester.pumpAndSettle();

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey('marker-size-slider')),
    );
    expect(slider.value, 6.0);
    expect(find.text('6.0 mm'), findsOneWidget);
    // The preview is transient now: it appears above the slider
    // while dragging, not as a permanent block below it.
    expect(find.byKey(const ValueKey('marker-preview')), findsNothing);
    expect(
      tester
          .widget<TextButton>(find.byKey(const ValueKey('marker-size-reset')))
          .onPressed,
      isNull,
    );

    slider.onChanged!(6.5);
    await tester.pumpAndSettle();

    expect(find.text('6.5 mm'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('scoring.impactMarkerDiameterMm'), 6.5);

    await tester.ensureVisible(find.byKey(const ValueKey('marker-size-reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('marker-size-reset')));
    await tester.pumpAndSettle();
    expect(find.text('6.0 mm'), findsOneWidget);
    expect(prefs.getDouble('scoring.impactMarkerDiameterMm'), 6.0);
  });

  testWidgets('the marker-size slider shows a transient preview popup', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('marker-size-slider')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('marker-size-slider')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('marker-size-popup')), findsNothing);

    final center = tester.getCenter(
      find.byKey(const ValueKey('marker-size-slider')),
    );
    final gesture = await tester.startGesture(center);
    await gesture.moveBy(const Offset(80, 0));
    await tester.pump();

    final popup = find.byKey(const ValueKey('marker-size-popup'));
    expect(popup, findsOneWidget);
    // The popup floats clear of the slider: above it when there
    // is room, below it when the slider is at the top of the
    // viewport.
    expect(
      tester
          .getRect(popup)
          .overlaps(
            tester.getRect(find.byKey(const ValueKey('marker-size-slider'))),
          ),
      isFalse,
    );
    expect(find.byKey(const ValueKey('marker-preview')), findsOneWidget);
    // The preview canvases must have real width; a zero-width
    // CustomPaint renders neither the yellow background nor the
    // marker.
    final canvases = find.descendant(
      of: find.byKey(const ValueKey('marker-preview')),
      matching: find.byType(CustomPaint),
    );
    expect(canvases, findsNWidgets(2));
    for (final canvas in canvases.evaluate()) {
      expect((canvas.renderObject! as RenderBox).size.width, greaterThan(0));
    }
    expect(find.byKey(const ValueKey('marker-popup-value')), findsOneWidget);
    expect(
      find.descendant(of: popup, matching: find.text(face40Single.name)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: popup, matching: find.text(metricFace122.name)),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('marker-popup-value')))
          .data,
      isNot('6.0 mm'),
    );

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('marker-size-popup')), findsNothing);
    expect(find.byKey(const ValueKey('marker-preview')), findsNothing);
  });

  testWidgets('a stored language override localizes the whole app', (
    tester,
  ) async {
    // Italian stored — the app must come up Italian, not English.
    SharedPreferences.setMockInitialValues({'app.language': 'it'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Nuova sessione'), findsOneWidget);
    expect(find.text('Cronologia'), findsOneWidget);
    expect(find.text('Attrezzatura'), findsOneWidget);
  });

  testWidgets('a stored theme override switches the whole app', (tester) async {
    // Dark stored — the app root must force dark, not follow the
    // system (the same loading story as the locale override).
    SharedPreferences.setMockInitialValues({'app.theme': 'dark'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
  });

  testWidgets('a pt-BR override resolves through the country code', (
    tester,
  ) async {
    // 'pt-BR' is the one stored code with a country subtag — the
    // Locale must build as Locale('pt', 'BR'), not 'pt-BR'.
    SharedPreferences.setMockInitialValues({'app.language': 'pt-BR'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Nova sessão'), findsOneWidget);
    expect(find.text('Histórico'), findsOneWidget);
  });

  testWidgets('an unmatched system locale falls back to English', (
    tester,
  ) async {
    // Korean matches no supported language; the app must come up
    // in English — the declared fallback — not in whatever locale
    // happens to sort first in the generated list (Czech).
    tester.platformDispatcher.localeTestValue = const Locale('ko');
    addTearDown(tester.platformDispatcher.clearLocaleTestValue);
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('New session'), findsOneWidget);
  });

  testWidgets('an Irish override localizes too (five-way plurals)', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'app.language': 'ga'});
    await pumpApp(tester);
    await tester.pumpAndSettle();

    expect(find.text('Seisiún nua'), findsOneWidget);
    expect(find.text('Stair'), findsOneWidget);
    expect(find.text('Níl aon seisiún fós'), findsOneWidget);
  });

  testWidgets('selecting a provider persists and reloads', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // The recognition controls live inside developer mode now.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('engine-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('engine-choice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Holes'));
    await tester.pumpAndSettle();
    // Automatic is the default now — the persistence exercise
    // switches away from it.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('calibration-choice')),
      -200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('calibration-choice')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manual'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('unit-system-choice')),
      -200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Metric'));
    await tester.pumpAndSettle();
    // Tuning a threshold persists too (while developer mode — and
    // with it the sliders — is on).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('contrast-threshold')),
      200,
    );
    // The Data section (two more tiles) shifts where the scroll
    // lands — make sure the slider is really on screen before the
    // drag, or the drag hits whatever sits at its center.
    await tester.ensureVisible(
      find.byKey(const ValueKey('contrast-threshold')),
    );
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('contrast-threshold')),
      const Offset(100, 0),
    );
    await tester.pumpAndSettle();
    // The fling that reveals the slider no longer bottoms out at
    // the list's end (the About section extends it), so the rows
    // above it can sit off-screen — bring each into view before
    // tapping instead of relying on where the scroll happens to
    // stop.
    // The dev-mode toggle sits above the fold here, and a lazy
    // ListView does not build what is above the cache extent —
    // scroll up to it (which realizes it) before tapping.
    // The developer-mode section sits below the recognition-data
    // section — scroll down to it (the earlier negative delta only
    // worked because the target was already in view).
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('recognition.engine'), 'holes');
    expect(prefs.getString('recognition.calibration'), 'manual');
    expect(prefs.getString('units.system'), 'metric');
    expect(prefs.getBool('debug.developerMode'), isFalse);
    expect(prefs.getDouble('recognition.contrastThreshold'), isNotNull);

    // A fresh screen (and settings controller) shows the stored
    // values — the settings screen stores raw strings that survive
    // app restarts. The scroll offset survives pumpWidget, so bring
    // each control back into the lazy list's cache before reading.
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('engine-choice')),
      200,
    );
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.holes});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('calibration-choice')),
      -200,
    );
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.manual});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('unit-system-choice')),
      -200,
    );
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.metric});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('developer-mode-toggle')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('developer-mode-toggle')),
          )
          .value,
      isFalse,
    );
    // Developer mode off: the tuning sliders and the record toggle
    // are hidden.
    expect(find.byKey(const ValueKey('contrast-threshold')), findsNothing);
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsNothing,
    );
  });

  testWidgets('the Data section offers export and import', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('export-data')),
      200,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('import-data')),
      200,
    );
    expect(find.text('Export data'), findsOneWidget);
    expect(find.text('Import data'), findsOneWidget);
  });

  // Task A's impact-detection picker offers the hybrid default and
  // the individual engines for comparison, without a developer gate.
  testWidgets('impact detection offers the hybrid default and AI', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('engine-choice')),
      200,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('engine-choice')));
    await tester.pumpAndSettle();
    expect(find.text('Hybrid'), findsOneWidget);
    expect(find.text('AI'), findsOneWidget);
    expect(find.textContaining('AnyUp-taught'), findsOneWidget);
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.hybrid});

    // Choosing AI persists the choice and the picker names it.
    await tester.tap(find.text('AI'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('recognition.engine'), 'ai');
    expect(
      tester
          .widget<SegmentedButton<RecognitionEngineChoice>>(
            find.byKey(const ValueKey('engine-choice')),
          )
          .selected,
      {RecognitionEngineChoice.ai},
    );

    // And the hybrid default is one tap away.
    await tester.tap(find.text('Hybrid'));
    await tester.pumpAndSettle();
    expect(prefs.getString('recognition.engine'), 'hybrid');
    expect(
      tester
          .widget<SegmentedButton<RecognitionEngineChoice>>(
            find.byKey(const ValueKey('engine-choice')),
          )
          .selected,
      {RecognitionEngineChoice.hybrid},
    );
  });

  testWidgets('import asks before replacing anything', (tester) async {
    // Sync file IO only: awaited dart:io futures (createTemp and
    // friends) never complete inside the widget test's fake-async
    // zone — a hard-learned constraint of this suite.
    final archive = File('${Directory.systemTemp.path}/upshot-import-test.zip')
      ..writeAsBytesSync([1, 2, 3]);
    addTearDown(() {
      if (archive.existsSync()) archive.deleteSync();
    });
    final realPicker = FilePickerPlatform.instance;
    FilePickerPlatform.instance = _FakeFilePickerPlatform(archive.path);
    addTearDown(() => FilePickerPlatform.instance = realPicker);

    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('import-data')),
      200,
    );
    // scrollUntilVisible can stop a few pixels short of the tile's
    // center being tappable — ensureVisible scrolls precisely.
    await tester.ensureVisible(find.byKey(const ValueKey('import-data')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('import-data')));
    await tester.pumpAndSettle();

    // The destructive step is named and confirmed before it runs.
    expect(find.text('Replace all data?'), findsOneWidget);
    expect(find.byKey(const ValueKey('import-confirm')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('import-cancel')));
    await tester.pumpAndSettle();
    expect(find.text('Backup restored'), findsNothing);
  });

  test(
    'a mutation before the initial load completes is not reverted',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // Mutate immediately, without awaiting the initial load — the
      // slow-first-launch race.
      await container
          .read(settingsProvider.notifier)
          .setEngine(RecognitionEngineChoice.holes);
      await container.read(settingsProvider.future);

      // The write won: the late-completing load must not stomp it.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('recognition.engine'), 'holes');
      expect(
        container.read(settingsProvider).value?.engine,
        RecognitionEngineChoice.holes,
      );
    },
  );

  test('the engine provider follows the setting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // While settings load the provider falls back to peak; the
    // persisted default is the hybrid.
    expect(container.read(recognitionEngineProvider).id.name, 'peak');

    await container.read(settingsProvider.future);
    expect(container.read(recognitionEngineProvider).id.name, 'hybrid');

    await container
        .read(settingsProvider.notifier)
        .setEngine(RecognitionEngineChoice.ai);
    expect(container.read(recognitionEngineProvider).id.name, 'learned');

    await container
        .read(settingsProvider.notifier)
        .setEngine(RecognitionEngineChoice.holes);
    // One holes choice: the provider hands out OpenCV where the
    // native library loads, the pure-Dart engine elsewhere.
    expect(
      container.read(recognitionEngineProvider).id.name,
      OpenCvEngine.isAvailable ? 'openCv' : 'dartCv',
    );
  });

  // AI is a normal engine choice. When its model asset cannot load,
  // it declines per run with the reason rather than silently scoring
  // under another engine.
  test('the AI engine fails visibly when its asset cannot load', () async {
    SharedPreferences.setMockInitialValues({'recognition.engine': 'ai'});
    final container = ProviderContainer(
      overrides: [
        // A failing asset load, deterministic regardless of whether
        // a binding resolved in this test file: the decline path is
        // what a broken or missing artifact must produce.
        learnedModelBytesProvider.overrideWith(
          (ref) => throw StateError('no asset in this test'),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(settingsProvider.future);
    // Behind the gate: the learned engine (id recorded per arrow —
    // it must name what would actually score).
    var engine = container.read(recognitionEngineProvider);
    expect(engine.id.name, 'learned');

    // The failed load lands; the engine stays learned and declines
    // with the reason on an actual run.
    await container
        .read(learnedModelBytesProvider.future)
        .then((_) {}, onError: (_) {});
    engine = container.read(recognitionEngineProvider);
    expect(engine.id.name, 'learned');
    final image = img.Image(width: 512, height: 512, numChannels: 3);
    image.setPixelRgb(0, 0, 255, 255, 255);
    await expectLater(
      engine.detectArrows(
        RecognitionImage(
          image: image,
          face: const TargetFace(
            id: 'test',
            name: 'Test 40',
            diameterCm: 40,
            zoneCount: 10,
          ),
        ),
      ),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(contains('declined'), contains('could not be loaded')),
        ),
      ),
    );

    // The choice is independent of developer mode.
    await container.read(settingsProvider.notifier).setDeveloperMode(false);
    expect(container.read(recognitionEngineProvider).id.name, 'learned');
    expect(
      container.read(settingsProvider).value?.engine,
      RecognitionEngineChoice.ai,
    );
  });
}

/// The platform-interface seam (file_picker 13's static delegates to
/// FilePickerPlatform.instance) — the same pattern the suite uses
/// for ImagePickerPlatform and SharePlatform. pickFile for real;
/// the other members keep their throwing defaults.
class _FakeFilePickerPlatform extends FilePickerPlatform {
  _FakeFilePickerPlatform(this.path);

  final String path;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => _FakePlatformFile(path);
}

/// file_picker 13's PlatformFile is an abstract base — the fake
/// implements the surface the import flow touches (path, via the
/// uri-derived default) plus the cheap one-liners.
base class _FakePlatformFile extends PlatformFile {
  _FakePlatformFile(String path) : _uri = Uri.file(path);

  final Uri _uri;

  @override
  String get name => 'backup.zip';

  @override
  Uri get uri => _uri;

  @override
  XFile get xFile => XFile(uri.toFilePath());

  @override
  int? lengthSync() => 10;

  @override
  Future<int?> length() async => 10;

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Stream<Uint8List> readAsByteStream() => const Stream.empty();
}
