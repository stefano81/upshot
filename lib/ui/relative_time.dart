import '../l10n/app_localizations.dart';

/// The home app-bar subtitle: when the most recent session was shot,
/// as a localized sentence ("last session 5 min ago"). The unit
/// abbreviations are translated but invariant, so no plural rules
/// are needed — the count is interpolated into the localized unit.
///
/// [now] is injectable for tests; production callers omit it.
String lastSessionLabel(AppLocalizations l10n, DateTime date, {DateTime? now}) {
  final difference = (now ?? DateTime.now()).difference(date);
  if (difference.isNegative || difference.inMinutes < 1) {
    return l10n.lastSessionJustNow;
  }
  if (difference.inMinutes < 60) {
    return l10n.lastSessionAgo(l10n.timeAgoMinutes(difference.inMinutes));
  }
  if (difference.inHours < 24) {
    return l10n.lastSessionAgo(l10n.timeAgoHours(difference.inHours));
  }
  if (difference.inDays < 7) {
    return l10n.lastSessionAgo(l10n.timeAgoDays(difference.inDays));
  }
  if (difference.inDays < 30) {
    final weeks = (difference.inDays / 7).floor();
    return l10n.lastSessionAgo(l10n.timeAgoWeeks(weeks));
  }
  if (difference.inDays < 365) {
    final months = (difference.inDays / 30).floor();
    return l10n.lastSessionAgo(l10n.timeAgoMonths(months));
  }
  final years = (difference.inDays / 365).floor();
  return l10n.lastSessionAgo(l10n.timeAgoYears(years));
}
