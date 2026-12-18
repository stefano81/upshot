import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart' show XFile;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:upshot/app_info.dart';
import 'package:upshot/l10n/delegates.dart';
import 'package:upshot/service/admin_credentials.dart';
import 'package:upshot/ui/settings_controller.dart';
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
}

Widget _harness() => ProviderScope(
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
    home: const SettingsScreen(),
  ),
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('shows both settings with their defaults', (tester) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    expect(find.text('Recognition engine'), findsOneWidget);
    expect(find.text('Face calibration'), findsOneWidget);
    // Defaults: peak engine, manual calibration, imperial units.
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.peak});
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.manual});
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.imperial});
    // Developer mode defaults on in debug builds (tests run debug),
    // which also reveals the threshold sliders. The language
    // section pushed it below the fold — scroll to it first.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
    expect(find.text('Developer mode'), findsWidgets);
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('developer-mode-toggle')),
          )
          .value,
      isTrue,
    );
    // The developer-mode sliders sit below the fold in the test
    // viewport.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('contrast-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('contrast-threshold')), findsOneWidget);
    // Recording is opt-in and off by default.
    expect(
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsOneWidget,
    );
    expect(
      tester
          .widget<SwitchListTile>(
            find.byKey(const ValueKey('record-recognition-toggle')),
          )
          .value,
      isFalse,
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('score-threshold')),
      200,
    );
    expect(find.byKey(const ValueKey('score-threshold')), findsOneWidget);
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

    // The source row opens the project's public home.
    await tester.ensureVisible(find.byKey(const ValueKey('source-code-row')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('source-code-row')));
    await tester.pumpAndSettle();

    // #47: the people, the license, and the support entry.
    expect(find.text('Stefano Braghin, Fabio Lorenzi'), findsOneWidget);
    expect(find.text('GNU GPL v3'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('about-support')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('about-support')));
    await tester.pumpAndSettle();
    expect(launches, [sourceRepoUrl, sponsorsUrl]);
  });

  // The operator surfaces (#46, superseding #43's placement): the
  // recognition-data section and the admin entry appear only in
  // developer mode — a regular user's panel stays clean. A UI gate
  // only: stored consent is untouched by the hiding.
  testWidgets('the operator surfaces appear only in developer mode', (
    tester,
  ) async {
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();

    // Developer mode defaults on in debug builds — both present,
    // and the admin screen still opens from there.
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('recognition-data-toggle')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('recognition-data-toggle')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const ValueKey('admin-section')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-section')));
    await tester.pumpAndSettle();
    expect(find.text('Service connection'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Developer mode off: the section, the entry, and the
    // diagnostics all go.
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
      find.byKey(const ValueKey('record-recognition-toggle')),
      findsNothing,
    );
    expect(find.byKey(const ValueKey('recognition-data-toggle')), findsNothing);
    expect(find.byKey(const ValueKey('admin-section')), findsNothing);
  });

  // The enrollment entry (#42) appears only once consent is
  // granted — no network call before the opt-in.
  testWidgets('the enrollment entry follows consent', (tester) async {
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
        find.text(
          'Help improve Upshot’s recognition engines and publish de-identified training datasets.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('never the original'), findsOneWidget);
      expect(find.textContaining('deleted after 12 months'), findsOneWidget);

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
      expect(prefs.getInt('recognition.consentTextVersion'), 1);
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

  testWidgets('the consent screen links the full privacy policy', (
    tester,
  ) async {
    final launches = <String>[];
    final realLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _RecordingLauncher(launches);
    addTearDown(() => UrlLauncherPlatform.instance = realLauncher);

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

    await tester.tap(find.text('OpenCV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Automatic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Metric'));
    await tester.pumpAndSettle();
    // Tuning a threshold persists too (while developer mode — and
    // with it the sliders — is still on).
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
    await tester.ensureVisible(
      find.byKey(const ValueKey('record-recognition-toggle')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('record-recognition-toggle')));
    await tester.pumpAndSettle();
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
    expect(prefs.getString('recognition.engine'), 'openCv');
    expect(prefs.getString('recognition.calibration'), 'automatic');
    expect(prefs.getString('units.system'), 'metric');
    expect(prefs.getBool('debug.developerMode'), isFalse);
    expect(prefs.getBool('recognition.recordRuns'), isTrue);
    expect(prefs.getDouble('recognition.contrastThreshold'), isNotNull);

    // A fresh screen (and settings controller) shows the stored
    // values — the settings screen stores raw strings that survive
    // app restarts. The scroll offset survives pumpWidget, so scroll
    // back to the top first (the engine section is out of the lazy
    // list's cache down there).
    await tester.pumpWidget(_harness());
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 2000));
    await tester.pumpAndSettle();
    final engineButton = tester
        .widget<SegmentedButton<RecognitionEngineChoice>>(
          find.byKey(const ValueKey('engine-choice')),
        );
    expect(engineButton.selected, {RecognitionEngineChoice.openCv});
    final calibrationButton = tester.widget<SegmentedButton<CalibrationMode>>(
      find.byKey(const ValueKey('calibration-choice')),
    );
    expect(calibrationButton.selected, {CalibrationMode.automatic});
    final unitsButton = tester.widget<SegmentedButton<UnitSystem>>(
      find.byKey(const ValueKey('unit-system-choice')),
    );
    expect(unitsButton.selected, {UnitSystem.metric});
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('developer-mode-toggle')),
      200,
    );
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
          .setEngine(RecognitionEngineChoice.openCv);
      await container.read(settingsProvider.future);

      // The write won: the late-completing load must not stomp it.
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('recognition.engine'), 'openCv');
      expect(
        container.read(settingsProvider).value?.engine,
        RecognitionEngineChoice.openCv,
      );
    },
  );

  test('the engine provider follows the setting', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    // Default (and while loading): the peak engine.
    expect(container.read(recognitionEngineProvider).id.name, 'peak');

    await container.read(settingsProvider.future);
    expect(container.read(recognitionEngineProvider).id.name, 'peak');

    await container
        .read(settingsProvider.notifier)
        .setEngine(RecognitionEngineChoice.openCv);
    // On this host the OpenCV library is available (its tests run),
    // so the provider hands out the OpenCV engine.
    expect(container.read(recognitionEngineProvider).id.name, 'openCv');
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
