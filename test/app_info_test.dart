import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:upshot/app_info.dart';

PackageInfo _info(String version, String buildNumber) => PackageInfo(
  appName: 'upshot',
  packageName: 'com.github.stefano81.upshot',
  version: version,
  buildNumber: buildNumber,
);

void main() {
  test('a release reads version+build', () {
    expect(appVersionString(_info('0.0.2', '494')), '0.0.2+494');
  });

  test('a dev build keeps its +distance and parenthesizes the build', () {
    expect(appVersionString(_info('0.0.2+27', '521')), '0.0.2+27 (521)');
  });
}
