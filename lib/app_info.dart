/// The app's build identity, from one source.
///
/// The version and build number are baked in at build time: pubspec
///.yaml's `version` for local runs, and on the release path both are
/// set explicitly — CI derives the version from the tag (`v1.2.0` →
/// `1.2.0`) and the build number from the workflow run, so every
/// shipped APK/AAB is distinguishable without touching pubspec.yaml.
///
/// [packageInfoProvider] + [appVersionString] are the single source
/// for everywhere that identity surfaces: the About screen today,
/// and the run-record envelope's `appVersion` once the upload path
/// exists (M2) — so a tester's report and an uploaded record always
/// name the same build.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The platform's package info (version, build number), loadable
/// once and watched everywhere.
final packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
);

/// The pubspec-style identity string: `1.2.0+42` — the version CI
/// took from the tag, plus the build number it took from the run.
String appVersionString(PackageInfo info) =>
    '${info.version}+${info.buildNumber}';

/// The project's public home, linked from the About section.
const String sourceRepoUrl = 'https://github.com/stefano81/archery-scorer';

/// The full privacy policy, linked from the consent screen — the
/// screen is the gist; this is the detail.
const String privacyPolicyUrl =
    'https://github.com/stefano81/archery-scorer/blob/main/docs/PRIVACY.md';

/// The project's support entry — GitHub Sponsors. The campaign is
/// the operator's to create; the URL is stable and goes live with
/// it (#47).
const String sponsorsUrl = 'https://github.com/sponsors/stefano81';

/// The official collection service (#53) — the built-in default,
/// prefilled wherever a service URL is entered; a stored or
/// QR-carried (#52) endpoint overrides it.
const String defaultServiceEndpoint =
    'https://archery-scorer-collect.stefanob.workers.dev';
