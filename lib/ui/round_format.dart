/// Localized round-format copy for the New Session picker and setup
/// sheets (#138). The structural summary is derived from the
/// language-neutral [RoundDefinition]; only the explanatory prose
/// and scoring-variant labels are localized. This keeps the copy
/// consistent with the seeded definitions by construction.
library;

import '../domain/rounds.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';

/// `12 × 6 = 72 arrows · 70 m · WA 122 cm (10-zone) · X ring`.
String roundStructureSummary(AppLocalizations l10n, RoundDefinition round) {
  final structure = [
    for (final segment in round.segments)
      l10n.roundStructureSegment(
        segment.ends,
        segment.arrowsPerEnd,
        segment.arrowCount,
        _distance(segment.distanceM),
        segment.face.name,
      ),
  ].join(' + ');
  return '$structure · ${roundScoringVariant(l10n, round)}';
}

/// The scoring-rules family, derived from the face definition.
String roundScoringVariant(AppLocalizations l10n, RoundDefinition round) {
  final variants = {
    for (final segment in round.segments) _scoringForFace(l10n, segment.face),
  };
  return variants.join(' / ');
}

String _scoringForFace(AppLocalizations l10n, TargetFace face) {
  if (face.id == 'koa-3spot-recurve') {
    return l10n.roundScoringKoaRecurve;
  }
  if (face.id == 'koa-3spot-compound') {
    return l10n.roundScoringKoaCompound;
  }
  if (face.id == 'wa-40-3spot-compound') {
    return l10n.roundScoringInnerTen;
  }
  if (face.id == 'wa-80-6ring') {
    return l10n.roundScoringSixRing;
  }
  if (face.id == 'wa-40-3spot' || face.id == 'wa-40-3spot-triangular') {
    return l10n.roundScoringThreeSpot;
  }
  if (face.id.startsWith('wa-field-')) {
    return l10n.roundScoringField;
  }
  if (face.hasXRing) return l10n.roundScoringX;
  return l10n.roundScoringTenZone;
}

/// A concise, localized explanation of what the format is. Stable
/// round IDs are the lookup key; an unknown future round falls back
/// to its own name rather than a wrong description.
String roundFormatExplanation(AppLocalizations l10n, RoundDefinition round) =>
    switch (round.id) {
      'wa-720-recurve' => l10n.roundFormatWa720Recurve,
      'wa-720-compound' => l10n.roundFormatWa720Compound,
      'wa-720-barebow' => l10n.roundFormatWa720Barebow,
      'wa-18m-recurve' => l10n.roundFormatWa18mRecurve,
      'wa-18m-compound' => l10n.roundFormatWa18mCompound,
      'koa-30-recurve' => l10n.roundFormatKoa30Recurve,
      'koa-30-barebow' => l10n.roundFormatKoa30Barebow,
      'koa-30-compound' => l10n.roundFormatKoa30Compound,
      _ => round.name,
    };

String _distance(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();
