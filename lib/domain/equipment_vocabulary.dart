/// Assisted-entry vocabulary (#149): the small known value sets for
/// component fields, plus extraction of values already used in the
/// user's other profiles. Curated lists are domain data (like the
/// seeded round definitions), not UI strings — they stay in the
/// sport's English terminology in every locale.
library;

import 'equipment.dart';

/// Curated suggestions per editor field key.
const equipmentVocabulary = <String, List<String>>{
  'camType': ['Single cam', 'Binary', 'Hybrid', 'Twin cam'],
  'stringMaterial': ['Dacron', 'FastFlight', 'BCY-X', '8125', 'D97', '452X'],
  'releaseAid': ['Wrist caliper', 'Thumb release', 'Back tension', 'Hinge'],
  'construction': ['One-piece', 'Takedown'],
  'material': ['Laminate', 'Yew', 'Bamboo', 'Maple', 'Fiberglass', 'Carbon'],
  'arrowMaterial': [
    'Carbon',
    'Aluminum',
    'Aluminum-carbon',
    'Wood',
    'Fiberglass',
  ],
  'pointType': ['Target', 'Field', 'Bullet', 'Blunt', 'Broadhead'],
  'nocks': ['Press-fit', 'Pin', 'Outsert'],
};

/// The fields the editor assists: the curated small sets plus the
/// short component fields whose values repeat across a user's
/// profiles. Long free text (notes, stabilizers, nocking point)
/// stays plain.
const assistedEquipmentFields = <String>{
  'camType',
  'stringMaterial',
  'releaseAid',
  'construction',
  'material',
  'arrowMaterial',
  'pointType',
  'nocks',
  'riser',
  'limbs',
  'sight',
  'clicker',
  'plunger',
  'recurveArrowRest',
  'compoundArrowRest',
  'scope',
  'peepSight',
  'shaft',
  'fletching',
  'compoundMake',
  'traditionalMake',
};

/// The value [profile] stores for editor field [key], if any.
String? equipmentFieldValue(EquipmentProfile profile, String key) {
  final specs = profile.specs;
  if (specs == null) return null;
  return switch (key) {
    'stringMaterial' => specs.bow.stringMaterial,
    'riser' => specs.recurve?.riser,
    'limbs' => specs.recurve?.limbs,
    'sight' => specs.recurve?.sight,
    'clicker' => specs.recurve?.clicker,
    'plunger' => specs.recurve?.plunger,
    'recurveArrowRest' => specs.recurve?.arrowRest,
    'compoundMake' => specs.compound?.make,
    'camType' => specs.compound?.camType,
    'scope' => specs.compound?.scope,
    'peepSight' => specs.compound?.peepSight,
    'releaseAid' => specs.compound?.releaseAid,
    'compoundArrowRest' => specs.compound?.arrowRest,
    'traditionalMake' => specs.traditional?.make,
    'construction' => specs.traditional?.construction,
    'material' => specs.traditional?.material,
    'shaft' => specs.arrow.shaft,
    'arrowMaterial' => specs.arrow.material,
    'pointType' => specs.arrow.pointType,
    'fletching' => specs.arrow.fletching,
    'nocks' => specs.arrow.nocks,
    _ => null,
  };
}

/// Suggestions for [key]: curated vocabulary first, then values
/// already used in [profiles], deduped case-insensitively.
List<String> equipmentSuggestions(String key, List<EquipmentProfile> profiles) {
  final seen = <String>{};
  final result = <String>[];
  void add(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return;
    if (seen.add(trimmed.toLowerCase())) result.add(trimmed);
  }

  for (final value in equipmentVocabulary[key] ?? const <String>[]) {
    add(value);
  }
  for (final profile in profiles) {
    final value = equipmentFieldValue(profile, key);
    if (value != null) add(value);
  }
  return result;
}
