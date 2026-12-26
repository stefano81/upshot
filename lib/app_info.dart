/// The app's build identity, from one source.
///
/// The version and build number are baked in at build time: pubspec
///.yaml's `version` for local runs (stamped at release time by
/// tool/set_version.sh), and on the release path both are set
/// explicitly — tool/version.sh derives the build name from the tag
/// and the commit graph (`0.0.2` on the tag, `0.0.2+27` twenty-seven
/// commits later) and the build number from the commit count, so
/// every shipped build is distinguishable without touching
/// pubspec.yaml.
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

/// The pubspec-style identity string: `0.0.2+494` for a release —
/// the version from the tag, plus the commit count. A dev build's
/// name already carries the `+distance` (`0.0.2+27`), so its build
/// number goes in parentheses — `0.0.2+27 (521)` — rather than a
/// second `+` that would read as part of the name.
String appVersionString(PackageInfo info) {
  final version = info.version;
  final build = info.buildNumber;
  return version.contains('+') ? '$version ($build)' : '$version+$build';
}

/// The project's public home, linked from the About section.
const String sourceRepoUrl = 'https://github.com/stefano81/upshot';

/// The full privacy policy, linked from the consent screen — the
/// screen is the gist; this is the detail.
const String privacyPolicyUrl =
    'https://github.com/stefano81/upshot/blob/main/docs/PRIVACY.md';

/// The project's support entry — GitHub Sponsors. The campaign is
/// the operator's to create; the URL is stable and goes live with
/// it (#47).
const String sponsorsUrl = 'https://github.com/sponsors/stefano81';

/// The club behind the app's mark, linked from the About
/// acknowledgement.
const String millenniumArchersUrl =
    'https://www.instagram.com/millennium_archers/';
