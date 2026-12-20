/// World Archery countback for tied qualification scores (#19).
///
/// Book 3 §12.5.1 (2026-08-15 edition) — tied totals are ranked,
/// in order:
///
/// | Distance class | First criterion | Second | Then |
/// |---|---|---|---|
/// | Long (incl. 50 m compound & barebow) | greatest number of Xs | greatest number of 10s | equal |
/// | Short (18/25 m) | greatest number of 10s | greatest number of 9s | equal |
///
/// Two cautions from the 2026-12-17 rulebook pass: the
/// long-distance order is **Xs first** — the reverse of the classic
/// pre-2020s "10s then Xs" most secondary references carry — and
/// shoot-offs (single arrow, closest to centre) exist only for
/// elimination-entry ties at events, so comparison stops at
/// *equal*.
///
/// The distance class is keyed on the session's effective X ring
/// ([CountbackRule.forSession]): every seeded long-distance round
/// shoots a 122/80 cm face and every short-distance round a face
/// without one, and a face without an X ring cannot rank by Xs at
/// all. A session that overrides X on ([ScoringSession.xRing]) —
/// Vegas-style rulesets count inner tens at 18 m — counts them for
/// the countback too: Xs first, then 10s.
library;

import 'scoring_session.dart';
import 'target_face.dart';

/// Which countback criteria a comparison runs under.
enum CountbackRule {
  /// Long distances: Xs, then 10s — the faces that have an X ring.
  long,

  /// Short distances (18/25 m): 10s, then 9s — the faces without.
  short;

  /// The rule [face] shoots under — the primitive mapping. Every
  /// seeded round maps the rulebook's distance classes exactly this
  /// way (#17 made `hasXRing` honest per face).
  static CountbackRule forFace(TargetFace face) =>
      face.hasXRing ? CountbackRule.long : CountbackRule.short;

  /// The rule [session] shoots under: its X-ring override when set,
  /// otherwise its face's own ring — a Vegas-style session that
  /// counts inner tens at 18 m ranks by them too.
  static CountbackRule forSession(ScoringSession session) =>
      session.hasXRing ? CountbackRule.long : CountbackRule.short;
}

/// The criteria one completed round carries into a countback
/// comparison.
class CountbackRecord {
  const CountbackRecord({
    required this.total,
    required this.xCount,
    required this.tens,
    required this.nines,
  });

  final int total;

  /// Inner tens. Zero by construction on faces without an X ring.
  final int xCount;

  /// Arrows scoring 10, inner tens included — an X is a 10-value
  /// arrow (Book 3 §12.4), matching `SessionStats.countValue`.
  final int tens;

  /// Arrows scoring 9.
  final int nines;

  factory CountbackRecord.fromSession(ScoringSession session) {
    final stats = session.stats;
    return CountbackRecord(
      total: stats.total,
      xCount: stats.xCount,
      tens: stats.countValue(10),
      nines: stats.countValue(9),
    );
  }
}

/// Ranks [a] against [b] under [rule]: negative when [a] ranks
/// above (wins the tie), positive when below, 0 when the rounds are
/// *declared equal*. Totals rank first — the countback criteria
/// only order ties.
int compareCountback(
  CountbackRecord a,
  CountbackRecord b, {
  required CountbackRule rule,
}) {
  final byTotal = b.total.compareTo(a.total);
  if (byTotal != 0) return byTotal;
  switch (rule) {
    case CountbackRule.long:
      final byX = b.xCount.compareTo(a.xCount);
      if (byX != 0) return byX;
      return b.tens.compareTo(a.tens);
    case CountbackRule.short:
      final byTens = b.tens.compareTo(a.tens);
      if (byTens != 0) return byTens;
      return b.nines.compareTo(a.nines);
  }
}
