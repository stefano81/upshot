/// The consent policy on [AppSettings] (#43/#44/#67): which
/// consent states produce a receipt for the upload path, and
/// which pause it — a superseded agreement must read as off, not
/// keep uploading under terms the user never saw.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:upshot/ui/impact_marker.dart';
import 'package:upshot/ui/settings_controller.dart';

void main() {
  test('consentStale is true only for a superseded agreement', () {
    // Never consented.
    expect(const AppSettings().consentStale, isFalse);
    // Consented to the current text.
    expect(
      const AppSettings(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion,
        consentedAt: 1,
      ).consentStale,
      isFalse,
    );
    // Consented to an older text — the #67 case.
    expect(
      const AppSettings(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion - 1,
        consentedAt: 1,
      ).consentStale,
      isTrue,
    );
    // A newer agreement than the build carries (an app downgrade)
    // is not stale — the agreement outranks the build's text.
    expect(
      const AppSettings(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion + 1,
        consentedAt: 1,
      ).consentStale,
      isFalse,
    );
    // Revoked: the version history stays, staleness does not
    // apply — nothing uploads anyway.
    expect(
      const AppSettings(
        recognitionDataConsent: false,
        agreedConsentTextVersion: 1,
        consentedAt: 1,
      ).consentStale,
      isFalse,
    );
  });

  test('v2 consent is stale under private-only v3', () {
    const settings = AppSettings(
      recognitionDataConsent: true,
      agreedConsentTextVersion: 2,
      consentedAt: 1,
    );
    expect(settings.consentStale, isTrue);
    expect(settings.consentReceipt, isNull);
  });

  test('consentReceipt is null for off, stale, or receiptless consent', () {
    // Off, never granted.
    expect(const AppSettings().consentReceipt, isNull);
    // On but stale — #67: uploads pause until re-agreement.
    expect(
      const AppSettings(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion - 1,
        consentedAt: 1,
      ).consentReceipt,
      isNull,
    );
    // On but no timestamp (a corrupt or hand-restored pref set):
    // no receipt, no upload.
    expect(
      const AppSettings(
        recognitionDataConsent: true,
        agreedConsentTextVersion: AppSettings.consentTextVersion,
      ).consentReceipt,
      isNull,
    );
  });

  test('consentReceipt carries the agreed version and timestamp', () {
    final receipt = const AppSettings(
      recognitionDataConsent: true,
      agreedConsentTextVersion: AppSettings.consentTextVersion,
      consentedAt: 1700000000,
    ).consentReceipt!;
    expect(receipt.version, AppSettings.consentTextVersion);
    expect(
      receipt.consentedAt,
      DateTime.fromMillisecondsSinceEpoch(1700000000 * 1000),
    );
    // The downgrade edge: a newer agreement than the build carries
    // still produces its receipt — the honest record of the act,
    // not a lockout.
    final newer = const AppSettings(
      recognitionDataConsent: true,
      agreedConsentTextVersion: AppSettings.consentTextVersion + 1,
      consentedAt: 1700000000,
    ).consentReceipt!;
    expect(newer.version, AppSettings.consentTextVersion + 1);
  });

  for (final stored in ['dartCv', 'openCv']) {
    test('$stored migrates to the holes choice', () async {
      SharedPreferences.setMockInitialValues({'recognition.engine': stored});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        (await container.read(settingsProvider.future)).engine,
        RecognitionEngineChoice.holes,
      );
    });
  }

  test('the old learned choice migrates to AI', () async {
    SharedPreferences.setMockInitialValues({'recognition.engine': 'learned'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      (await container.read(settingsProvider.future)).engine,
      RecognitionEngineChoice.ai,
    );
  });

  test('a stored calibration mode is retired, not resurrected', () async {
    // The mode picker is gone (automatic is the only behavior): a
    // stored value from before the removal must be dropped, not
    // interpreted.
    SharedPreferences.setMockInitialValues({
      'recognition.calibration': 'contour',
      'recognition.taskBPipeline': 'learned',
    });
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(settingsProvider.future);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('recognition.calibration'), isFalse);
    expect(prefs.containsKey('recognition.taskBPipeline'), isFalse);
  });

  test('impact marker diameter defaults and persists', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      (await container.read(settingsProvider.future)).impactMarkerDiameterMm,
      defaultImpactMarkerDiameterMm,
    );

    await container
        .read(settingsProvider.notifier)
        .setImpactMarkerDiameterMm(5.6);
    expect(container.read(settingsProvider).value?.impactMarkerDiameterMm, 5.6);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('scoring.impactMarkerDiameterMm'), 5.6);
  });
}
