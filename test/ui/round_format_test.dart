/// #138: every standard round has a localized explanation and a
/// structural summary derived from its definition, so the copy
/// cannot drift from the seeded distances, end counts, or faces.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/l10n/app_localizations.dart';
import 'package:upshot/ui/round_format.dart';

void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));

  test('every standard round has an explanation and structure', () {
    for (final round in standardRounds) {
      final structure = roundStructureSummary(l10n, round);
      expect(structure, contains('×'), reason: round.id);
      expect(
        structure,
        contains('${round.arrowCount} arrows'),
        reason: round.id,
      );
      expect(
        structure,
        contains('${round.segments.first.distanceM.toInt()} m'),
        reason: round.id,
      );
      expect(
        structure,
        contains(round.segments.first.face.name),
        reason: round.id,
      );
      expect(roundScoringVariant(l10n, round), isNotEmpty, reason: round.id);
      expect(
        roundFormatExplanation(l10n, round),
        isNot(round.name),
        reason: round.id,
      );
    }
  });

  test('the structural summary matches the seeded definition', () {
    expect(
      roundStructureSummary(l10n, wa720Recurve),
      '12 × 6 = 72 arrows · 70 m · WA 122 cm (10-zone) · X ring',
    );
    expect(
      roundStructureSummary(l10n, wa720Compound),
      '24 × 3 = 72 arrows · 50 m · WA 80 cm 6-ring (compound) · 6-ring, X',
    );
    expect(
      roundStructureSummary(l10n, wa18mRecurve),
      '20 × 3 = 60 arrows · 18 m · WA 40 cm vertical 3-spot · 3-spot, 10–6',
    );
  });

  test('scoring variants match the round rulesets', () {
    expect(
      roundScoringVariant(l10n, wa18mCompound),
      'inner 10 = 10, outer gold 9',
    );
    expect(roundScoringVariant(l10n, koa30Recurve), 'X10-X10-10');
    expect(roundScoringVariant(l10n, koa30Barebow), 'X10-X10-10');
    expect(roundScoringVariant(l10n, koa30Compound), 'X10-10-9');
    expect(
      roundFormatExplanation(l10n, koa30Barebow),
      contains('recurve ruleset'),
    );
  });

  test('field faces read as 6–1 with no X', () {
    const fieldRound = RoundDefinition(
      id: 'field-test',
      name: 'Field test',
      segments: [
        RoundSegment(
          distanceM: 20,
          face: fieldFace20,
          ends: 1,
          arrowsPerEnd: 3,
        ),
      ],
    );
    expect(roundScoringVariant(l10n, fieldRound), '6–1, no X');
    expect(
      roundStructureSummary(l10n, fieldRound),
      '1 × 3 = 3 arrows · 20 m · WA field 20 cm · 6–1, no X',
    );
  });
}
