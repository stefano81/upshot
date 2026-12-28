/// #185's contract derivations: what each face type's geometry,
/// appearance, scoring and policy views carry — pinned against the
/// repo's own face definitions, so a face type's data is what the
/// calibration path sees, not a scattering of stage-local
/// constants. The inner-ring candidates are the ranked lists the
/// geometry gate measured (#182/#183); the policy is the routing
/// the view-level characterization already pins.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:upshot/domain/rounds.dart';
import 'package:upshot/recognition/face_contracts.dart';
import 'package:upshot/recognition/wa_ink.dart';

void main() {
  test('geometry: equal-width faces derive boundaries from the zone count', () {
    final geometry = FaceGeometry.of(metricFace122);
    expect(geometry.ringRadii, hasLength(9));
    expect(geometry.ringRadii.first, closeTo(0.1, 1e-9));
    expect(geometry.ringRadii.last, closeTo(0.9, 1e-9));
    expect(geometry.spotCount, 1);
    expect(geometry.spotCentersCm.single, (0.0, 0.0));
  });

  test('geometry: explicit-radii faces read their pinned list', () {
    final geometry = FaceGeometry.of(fieldFace80);
    // Book 4: [4, 8, 16, 24, 32, 40] cm on a 40 cm radius.
    expect(geometry.ringRadii, [
      closeTo(0.1, 1e-9),
      closeTo(0.2, 1e-9),
      closeTo(0.4, 1e-9),
      closeTo(0.6, 1e-9),
      closeTo(0.8, 1e-9),
      closeTo(1.0, 1e-9),
    ]);
  });

  test('geometry: 3-spot sheets carry the printed layout', () {
    final geometry = FaceGeometry.of(face40Triple);
    expect(geometry.spotCount, 3);
    expect(geometry.spotCentersCm, hasLength(3));
    // The vertical column: centers at the printed spacing, reading
    // order top to bottom, around the sheet centroid.
    expect(geometry.spotCentersCm.first.$2, lessThan(0.0));
    expect(geometry.spotCentersCm.last.$2, greaterThan(0.0));
  });

  test('appearance: the ranked inner-ring candidates per family', () {
    // The lists the geometry gate measured: color-transition
    // boundaries, lever arm first. The 5-ring 3-spot's 0.6 is not
    // a printed boundary — the list must not contain it.
    expect(FaceAppearanceProfile.of(metricFace122).innerRingCandidates, [
      0.8,
      0.6,
      0.4,
      0.2,
    ]);
    expect(FaceAppearanceProfile.of(face40Triple).innerRingCandidates, [
      0.8,
      0.4,
    ]);
    // Compound 6-ring: thirds, transitions at 4/6 and 2/6.
    expect(FaceAppearanceProfile.of(compoundFace80).innerRingCandidates, [
      closeTo(4 / 6, 1e-9),
      closeTo(2 / 6, 1e-9),
    ]);
    // Field: explicit radii, descending, rim excluded — the 0.2
    // color transition ranks last by lever arm, measurement
    // decides.
    expect(FaceAppearanceProfile.of(fieldFace80).innerRingCandidates, [
      0.8,
      0.6,
      0.4,
      0.2,
      0.1,
    ]);
  });

  test('appearance: the ink run and the metric-family gate', () {
    final metric = FaceAppearanceProfile.of(metricFace122);
    expect(metric.inkRunEndRadius, closeTo(0.6, 1e-9));
    expect(metric.metricColorFamily, isTrue);
    final field = FaceAppearanceProfile.of(fieldFace80);
    expect(field.inkRunEndRadius, closeTo(0.2, 1e-9));
    expect(field.metricColorFamily, isFalse);
  });

  test('appearance: the palette is wa_ink\'s single source', () {
    final profile = FaceAppearanceProfile.of(metricFace122);
    expect(identical(profile.zonePalette, waZonePalette), isTrue);
    expect(profile.paletteOrder, waPaletteOrder);
    // The values the layout check classified against before the
    // extraction — the movement detector's complement.
    expect(profile.zonePalette['K'], (24, 24, 24));
    expect(profile.zonePalette['W'], (248, 248, 242));
    expect(profile.inkTolerance, 80.0);
  });

  test('scoring: the domain facts pass through read-only', () {
    final scoring = ScoringProfile.of(metricFace122);
    expect(scoring.maxValue, 10);
    expect(scoring.hasXRing, isTrue);
    expect(scoring.lineBreaker, isTrue);
    expect(scoring.shaftRadiusMm, 4.65);
    expect(ScoringProfile.of(fieldFace80).hasXRing, isFalse);
  });

  test('policy: the routing the characterization pins, as data', () {
    final single = CalibrationPolicy.of(metricFace122);
    expect(single.usesSheetFit, isFalse);
    expect(single.usesLearnedProposer, isTrue);
    final sheet = CalibrationPolicy.of(face40Triple);
    expect(sheet.usesSheetFit, isTrue);
    expect(sheet.usesLearnedProposer, isFalse);
  });

  test('the registry composes all four for a face', () {
    final contracts = FaceContracts.of(face40Triple);
    expect(contracts.geometry.spotCount, 3);
    expect(contracts.appearance.innerRingCandidates.first, 0.8);
    expect(contracts.scoring.maxValue, 10);
    expect(contracts.policy.usesSheetFit, isTrue);
  });
}
