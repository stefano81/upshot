import 'package:flutter_test/flutter_test.dart';
import 'package:upshot/domain/equipment.dart';
import 'package:upshot/domain/equipment_specs.dart';
import 'package:upshot/domain/equipment_vocabulary.dart';

void main() {
  test('every curated field is an assisted field', () {
    expect(
      equipmentVocabulary.keys.toSet().difference(assistedEquipmentFields),
      isEmpty,
    );
  });

  test('profile values are extracted per field key', () {
    const profile = EquipmentProfile(
      id: 'p',
      name: 'Bow',
      type: EquipmentType.compound,
      specs: EquipmentSpecs(
        bow: BowSpecs(stringMaterial: 'BCY-X'),
        recurve: RecurveSpecs(riser: 'Riser A', arrowRest: 'Rest A'),
        compound: CompoundSpecs(
          make: 'Bow B',
          camType: 'Binary',
          releaseAid: 'Hinge',
          arrowRest: 'Rest B',
        ),
        traditional: TraditionalSpecs(
          make: 'Bow C',
          construction: 'Takedown',
          material: 'Yew',
        ),
        arrow: ArrowSpecs(
          shaft: 'X10',
          material: 'Carbon',
          pointType: 'Target',
          fletching: 'Vanes',
          nocks: 'Pin',
        ),
      ),
    );
    expect(equipmentFieldValue(profile, 'stringMaterial'), 'BCY-X');
    expect(equipmentFieldValue(profile, 'riser'), 'Riser A');
    expect(equipmentFieldValue(profile, 'recurveArrowRest'), 'Rest A');
    expect(equipmentFieldValue(profile, 'compoundMake'), 'Bow B');
    expect(equipmentFieldValue(profile, 'camType'), 'Binary');
    expect(equipmentFieldValue(profile, 'releaseAid'), 'Hinge');
    expect(equipmentFieldValue(profile, 'compoundArrowRest'), 'Rest B');
    expect(equipmentFieldValue(profile, 'traditionalMake'), 'Bow C');
    expect(equipmentFieldValue(profile, 'construction'), 'Takedown');
    expect(equipmentFieldValue(profile, 'material'), 'Yew');
    expect(equipmentFieldValue(profile, 'shaft'), 'X10');
    expect(equipmentFieldValue(profile, 'arrowMaterial'), 'Carbon');
    expect(equipmentFieldValue(profile, 'pointType'), 'Target');
    expect(equipmentFieldValue(profile, 'fletching'), 'Vanes');
    expect(equipmentFieldValue(profile, 'nocks'), 'Pin');
    expect(equipmentFieldValue(profile, 'notes'), isNull);
  });

  test('suggestions merge curated and profile values, deduped', () {
    const profiles = [
      EquipmentProfile(
        id: 'p1',
        name: 'Bow one',
        type: EquipmentType.compound,
        specs: EquipmentSpecs(compound: CompoundSpecs(camType: 'Binary')),
      ),
      EquipmentProfile(
        id: 'p2',
        name: 'Bow two',
        type: EquipmentType.compound,
        specs: EquipmentSpecs(compound: CompoundSpecs(camType: 'Custom cam')),
      ),
    ];
    final suggestions = equipmentSuggestions('camType', profiles);
    expect(suggestions, containsAll(['Binary', 'Hybrid', 'Custom cam']));
    expect(
      suggestions.where((value) => value.toLowerCase() == 'binary'),
      hasLength(1),
    );
    expect(equipmentSuggestions('notes', profiles), isEmpty);
  });
}
