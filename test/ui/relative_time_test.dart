import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/l10n/app_localizations_en.dart';
import 'package:upshot/ui/relative_time.dart';

void main() {
  final l10n = AppLocalizationsEn();
  final now = DateTime(2026, 12, 23, 12);

  String label(Duration ago) =>
      lastSessionLabel(l10n, now.subtract(ago), now: now);

  test('under a minute reads as just now', () {
    expect(label(const Duration(seconds: 30)), 'last session just now');
  });

  test('a future timestamp reads as just now, never a negative count', () {
    expect(
      lastSessionLabel(l10n, now.add(const Duration(minutes: 5)), now: now),
      'last session just now',
    );
  });

  test('minutes up to 59', () {
    expect(label(const Duration(minutes: 1)), 'last session 1 min ago');
    expect(label(const Duration(minutes: 59)), 'last session 59 min ago');
  });

  test('hours up to 23', () {
    expect(label(const Duration(hours: 1)), 'last session 1 h ago');
    expect(label(const Duration(hours: 23)), 'last session 23 h ago');
  });

  test('days up to 6', () {
    expect(label(const Duration(days: 1)), 'last session 1 d ago');
    expect(label(const Duration(days: 6)), 'last session 6 d ago');
  });

  test('weeks up to 4', () {
    expect(label(const Duration(days: 7)), 'last session 1 w ago');
    expect(label(const Duration(days: 29)), 'last session 4 w ago');
  });

  test('months up to 12', () {
    expect(label(const Duration(days: 30)), 'last session 1 mo ago');
    expect(label(const Duration(days: 364)), 'last session 12 mo ago');
  });

  test('years beyond 365 days', () {
    expect(label(const Duration(days: 365)), 'last session 1 y ago');
    expect(label(const Duration(days: 730)), 'last session 2 y ago');
  });
}
