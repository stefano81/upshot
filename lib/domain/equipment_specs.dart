/// Structured equipment specs (#7 / #2 phase a): the bow and arrow
/// configuration a profile carries.
///
/// Storage is DECIDED (docs/DESIGN.md, "Decided" — equipment specs
/// storage): one nullable versioned-JSON column, not normalized
/// tables — a document per row matches the text-UUID sync design,
/// the migration is a cheap nullable column, and field evolution
/// happens in this codec instead of the schema. The codec therefore
/// tolerates unknown versions and unknown fields: an older build
/// reading a newer document keeps what it understands instead of
/// throwing — the future sync backend depends on that.
///
/// **Shape: bow-family sections.** What a bow "is" depends on its
/// bowstyle, so the document carries one optional section per bow
/// family — [RecurveSpecs] (shared by recurve *and* barebow: a
/// barebow is a recurve minus the accessories), [CompoundSpecs],
/// [TraditionalSpecs] (traditional, longbow, historical) — next to
/// a common [BowSpecs] core of facts every style shares. The
/// profile's [EquipmentType] decides which section its editor
/// shows and fills (#9); the codec itself stays family-agnostic
/// and simply persists whichever sections are present. Numbers are
/// stored in canonical imperial units (lb, inch, grains) — the
/// unit-system preference is a display concern.
library;

import 'dart:convert';

/// The document version this build writes. Bump when the field set
/// changes; [decodeEquipmentSpecs] keeps reading every older one.
const equipmentSpecsVersion = 1;

/// Bow facts every bowstyle shares. All optional; a style that has
/// no concept of a field (a compound has no brace height) leaves
/// it null.
class BowSpecs {
  const BowSpecs({
    this.drawWeightLb,
    this.drawLengthIn,
    this.stringMaterial,
    this.stringStrands,
    this.braceHeightIn,
  });

  /// Draw weight in pounds — how limbs and bows are marked.
  final double? drawWeightLb;

  /// Draw length in inches.
  final double? drawLengthIn;

  /// String material (e.g. Dacron, 8125, Fastflight).
  final String? stringMaterial;

  /// String strand count.
  final int? stringStrands;

  /// Brace height in inches (recurve-family and traditional bows).
  final double? braceHeightIn;

  bool get isEmpty =>
      drawWeightLb == null &&
      drawLengthIn == null &&
      stringMaterial == null &&
      stringStrands == null &&
      braceHeightIn == null;
}

/// Recurve-family extras (recurve and barebow): takedown bows with
/// separate riser and limbs. The accessory field set (sight,
/// stabilizers, clicker, plunger, rest — recurve-only hardware)
/// grows here in #9.
class RecurveSpecs {
  const RecurveSpecs({this.riser, this.limbs, this.tillerIn});

  /// Riser make/model.
  final String? riser;

  /// Limbs make/model.
  final String? limbs;

  /// Tiller in inches (top-minus-bottom limb measurement).
  final double? tillerIn;

  bool get isEmpty => riser == null && limbs == null && tillerIn == null;
}

/// Compound extras. The full field set (draw-length modules, peep,
/// release, rest type) grows here in #9.
class CompoundSpecs {
  const CompoundSpecs({this.make, this.camType, this.letOffPct});

  /// Bow make/model (a compound is bought whole).
  final String? make;

  /// Cam type or system (free text: e.g. "binary", "hybrid",
  /// "soft wall").
  final String? camType;

  /// Let-off percentage (typically 60–90).
  final double? letOffPct;

  bool get isEmpty => make == null && camType == null && letOffPct == null;
}

/// Traditional-family extras (traditional, longbow, historical):
/// usually one-piece or takedown wooden bows with no sights or
/// accessories. #9 grows the field set here.
class TraditionalSpecs {
  const TraditionalSpecs({this.make, this.construction, this.material});

  /// Bow make/model.
  final String? make;

  /// Construction (free text: one-piece, takedown, …).
  final String? construction;

  /// Bow material (wood type, laminate, …).
  final String? material;

  bool get isEmpty => make == null && construction == null && material == null;
}

/// Arrow-side setup — largely style-independent (the fletching and
/// nock field set grows in #9).
class ArrowSpecs {
  const ArrowSpecs({this.shaft, this.spine, this.pointWeightGr});

  /// Shaft make/model.
  final String? shaft;

  /// Shaft spine (e.g. 500).
  final double? spine;

  /// Point weight in grains.
  final double? pointWeightGr;

  bool get isEmpty => shaft == null && spine == null && pointWeightGr == null;
}

class EquipmentSpecs {
  const EquipmentSpecs({
    this.bow = const BowSpecs(),
    this.recurve,
    this.compound,
    this.traditional,
    this.arrow = const ArrowSpecs(),
    this.notes,
  });

  /// Facts every bowstyle shares.
  final BowSpecs bow;

  /// Present for recurve and barebow profiles.
  final RecurveSpecs? recurve;

  /// Present for compound profiles.
  final CompoundSpecs? compound;

  /// Present for traditional, longbow and historical profiles.
  final TraditionalSpecs? traditional;

  final ArrowSpecs arrow;

  /// Free-form tuning/setup notes.
  final String? notes;

  bool get isEmpty =>
      bow.isEmpty &&
      (recurve?.isEmpty ?? true) &&
      (compound?.isEmpty ?? true) &&
      (traditional?.isEmpty ?? true) &&
      arrow.isEmpty &&
      (notes?.isEmpty ?? true);
}

/// Encodes specs for the `specs` column; null when nothing is set
/// (an all-empty document is stored as no document at all).
String? encodeEquipmentSpecs(EquipmentSpecs? specs) {
  if (specs == null || specs.isEmpty) return null;
  final notes = specs.notes;
  return jsonEncode({
    'v': equipmentSpecsVersion,
    'bow': {
      if (specs.bow.drawWeightLb != null)
        'drawWeightLb': specs.bow.drawWeightLb,
      if (specs.bow.drawLengthIn != null)
        'drawLengthIn': specs.bow.drawLengthIn,
      if (specs.bow.stringMaterial != null)
        'stringMaterial': specs.bow.stringMaterial,
      if (specs.bow.stringStrands != null)
        'stringStrands': specs.bow.stringStrands,
      if (specs.bow.braceHeightIn != null)
        'braceHeightIn': specs.bow.braceHeightIn,
    },
    if (specs.recurve != null && !specs.recurve!.isEmpty)
      'recurve': {
        if (specs.recurve!.riser != null) 'riser': specs.recurve!.riser,
        if (specs.recurve!.limbs != null) 'limbs': specs.recurve!.limbs,
        if (specs.recurve!.tillerIn != null)
          'tillerIn': specs.recurve!.tillerIn,
      },
    if (specs.compound != null && !specs.compound!.isEmpty)
      'compound': {
        if (specs.compound!.make != null) 'make': specs.compound!.make,
        if (specs.compound!.camType != null) 'camType': specs.compound!.camType,
        if (specs.compound!.letOffPct != null)
          'letOffPct': specs.compound!.letOffPct,
      },
    if (specs.traditional != null && !specs.traditional!.isEmpty)
      'traditional': {
        if (specs.traditional!.make != null) 'make': specs.traditional!.make,
        if (specs.traditional!.construction != null)
          'construction': specs.traditional!.construction,
        if (specs.traditional!.material != null)
          'material': specs.traditional!.material,
      },
    'arrow': {
      if (specs.arrow.shaft != null) 'shaft': specs.arrow.shaft,
      if (specs.arrow.spine != null) 'spine': specs.arrow.spine,
      if (specs.arrow.pointWeightGr != null)
        'pointWeightGr': specs.arrow.pointWeightGr,
    },
    if (notes != null && notes.isNotEmpty) 'notes': notes,
  });
}

/// Decodes the `specs` column: null (or unreadable) documents read
/// as "no specs". Unknown versions and unknown fields are skipped,
/// never fatal.
EquipmentSpecs? decodeEquipmentSpecs(String? encoded) {
  if (encoded == null) return null;
  Object? document;
  try {
    document = jsonDecode(encoded);
  } on FormatException {
    return null;
  }
  if (document is! Map) return null;

  final bowMap = document['bow'];
  final recurveMap = document['recurve'];
  final compoundMap = document['compound'];
  final traditionalMap = document['traditional'];
  final arrowMap = document['arrow'];
  return EquipmentSpecs(
    bow: bowMap is! Map
        ? const BowSpecs()
        : BowSpecs(
            drawWeightLb: _number(bowMap, 'drawWeightLb'),
            drawLengthIn: _number(bowMap, 'drawLengthIn'),
            stringMaterial: _string(bowMap, 'stringMaterial'),
            stringStrands: _int(bowMap, 'stringStrands'),
            braceHeightIn: _number(bowMap, 'braceHeightIn'),
          ),
    recurve: recurveMap is! Map
        ? null
        : RecurveSpecs(
            riser: _string(recurveMap, 'riser'),
            limbs: _string(recurveMap, 'limbs'),
            tillerIn: _number(recurveMap, 'tillerIn'),
          ),
    compound: compoundMap is! Map
        ? null
        : CompoundSpecs(
            make: _string(compoundMap, 'make'),
            camType: _string(compoundMap, 'camType'),
            letOffPct: _number(compoundMap, 'letOffPct'),
          ),
    traditional: traditionalMap is! Map
        ? null
        : TraditionalSpecs(
            make: _string(traditionalMap, 'make'),
            construction: _string(traditionalMap, 'construction'),
            material: _string(traditionalMap, 'material'),
          ),
    arrow: arrowMap is! Map
        ? const ArrowSpecs()
        : ArrowSpecs(
            shaft: _string(arrowMap, 'shaft'),
            spine: _number(arrowMap, 'spine'),
            pointWeightGr: _number(arrowMap, 'pointWeightGr'),
          ),
    notes: _string(document, 'notes'),
  );
}

String? _string(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is String ? value : null;
}

double? _number(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is num ? value.toDouble() : null;
}

int? _int(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is num ? value.toInt() : null;
}
