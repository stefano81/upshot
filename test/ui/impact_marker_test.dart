import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/rounds.dart';
import 'package:upshot/ui/impact_marker.dart';

void main() {
  test(
    'the same shaft is relatively larger on a 40 cm face than a 122 cm face',
    () {
      // Large enough to stay above the legibility floor.
      final on40 = impactMarkerRadius(1000, face40Single, diameterMm: 6);
      final on122 = impactMarkerRadius(1000, metricFace122, diameterMm: 6);
      expect(on40 / on122, closeTo(122 / 40, 1e-9));
    },
  );

  test('multi-spot faces use the individual spot diameter', () {
    final single = impactMarkerRadius(1000, face40Single, diameterMm: 6);
    final spot = impactMarkerRadius(1000, face40Triple, diameterMm: 6);
    expect(spot, single * 2);
  });

  test('the legibility floor keeps small markers visible', () {
    expect(
      impactMarkerRadius(10, metricFace122, diameterMm: 4),
      minImpactMarkerRadiusPx,
    );
  });

  test(
    'equipment diameter wins; missing or invalid values use the fallback',
    () {
      expect(impactMarkerDiameterFor(const ArrowSpecs(diameterMm: 5.6)), 5.6);
      expect(impactMarkerDiameterFor(const ArrowSpecs(), fallback: 6.5), 6.5);
      expect(
        impactMarkerDiameterFor(const ArrowSpecs(diameterMm: 0), fallback: 6.5),
        6.5,
      );
      expect(
        impactMarkerDiameterFor(
          const ArrowSpecs(diameterMm: -2),
          fallback: 6.5,
        ),
        6.5,
      );
    },
  );
}
