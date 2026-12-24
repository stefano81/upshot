/// The consent policy on [AppSettings] (#43/#44/#67): which
/// consent states produce a receipt for the upload path, and
/// which pause it — a superseded agreement must read as off, not
/// keep uploading under terms the user never saw.
library;

import 'package:flutter_test/flutter_test.dart';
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

  test('taskBPipeline defaults to classical and survives copies', () {
    expect(const AppSettings().taskBPipeline, TaskBPipeline.classical);
    const learned = AppSettings(taskBPipeline: TaskBPipeline.learned);
    expect(learned.copyWith().taskBPipeline, TaskBPipeline.learned);
    expect(learned.withLanguageCode('it').taskBPipeline, TaskBPipeline.learned);
    expect(
      learned.copyWith(taskBPipeline: TaskBPipeline.classical).taskBPipeline,
      TaskBPipeline.classical,
    );
  });
}
