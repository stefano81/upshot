/// Structured equipment specs (#7 / #2 phase a, grown by #9): the
/// bow and arrow configuration a profile carries.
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
/// [TraditionalSpecs] (traditional, longbow, historical, horsebow)
/// — next to a common [BowSpecs] core of facts every style shares. The
/// profile's [EquipmentType] decides which section — and, within
/// the recurve section, which fields — its editor shows; the codec
/// itself stays family-agnostic and simply persists whichever
/// sections are present. Numbers are stored in canonical imperial
/// units (lb, inch, grains); the unit-system preference is a
/// display concern.
library;

import 'dart:convert';

/// The document version this build writes. Additive fields do not
/// bump it — decoders tolerate unknown fields by design — so a bump
/// only marks a *semantic* change to existing fields.
const equipmentSpecsVersion = 1;

/// Which hand draws the bow. Bows are built handed: a right-handed
/// bow has the sight window on the left, a left-handed one mirrors
/// it. Kept nullable on the specs — profiles created before the
/// toggle existed leave it unset.
enum BowHandedness { right, left }

/// Bow facts every bowstyle shares. All optional; a style that has
/// no concept of a field (a compound has no brace height) leaves
/// it null.
class BowSpecs {
  const BowSpecs({
    this.handedness,
    this.drawWeightLb,
    this.drawLengthIn,
    this.stringMaterial,
    this.stringStrands,
    this.nockingPoint,
    this.braceHeightIn,
  });

  /// Right- or left-handed bow; null when the archer has not set it.
  final BowHandedness? handedness;

  /// Draw weight in pounds — how limbs and bows are marked.
  final double? drawWeightLb;

  /// Draw length in inches.
  final double? drawLengthIn;

  /// String material (e.g. Dacron, 8125, Fastflight).
  final String? stringMaterial;

  /// String strand count.
  final int? stringStrands;

  /// Nocking point placement (free text: e.g. "4 mm high").
  final String? nockingPoint;

  /// Brace height in inches (recurve-family and traditional bows).
  final double? braceHeightIn;

  bool get isEmpty =>
      handedness == null &&
      drawWeightLb == null &&
      drawLengthIn == null &&
      stringMaterial == null &&
      stringStrands == null &&
      nockingPoint == null &&
      braceHeightIn == null;
}

/// Recurve-family extras (recurve and barebow): takedown bows with
/// separate riser and limbs. The sighted/accessoried field set is
/// recurve-only — a barebow editor shows just riser, limbs, tiller,
/// plunger and rest (WA barebow rules out sight, clicker and
/// stabilizers).
class RecurveSpecs {
  const RecurveSpecs({
    this.riser,
    this.limbs,
    this.tillerIn,
    this.sight,
    this.stabilizers,
    this.clicker,
    this.plunger,
    this.arrowRest,
  });

  /// Riser make/model.
  final String? riser;

  /// Limbs make/model.
  final String? limbs;

  /// Tiller in inches (top-minus-bottom limb measurement).
  final double? tillerIn;

  /// Sight make/model (recurve only).
  final String? sight;

  /// Stabilizer setup (free text: long rod, side rods, extender,
  /// damper, weights — recurve only).
  final String? stabilizers;

  /// Clicker make/model (recurve only).
  final String? clicker;

  /// Plunger/button make/model.
  final String? plunger;

  /// Arrow rest make/model.
  final String? arrowRest;

  bool get isEmpty =>
      riser == null &&
      limbs == null &&
      tillerIn == null &&
      sight == null &&
      stabilizers == null &&
      clicker == null &&
      plunger == null &&
      arrowRest == null;
}

/// Compound extras: the bow is bought whole, scoped, and released
/// mechanically.
class CompoundSpecs {
  const CompoundSpecs({
    this.make,
    this.camType,
    this.letOffPct,
    this.scope,
    this.peepSight,
    this.releaseAid,
    this.arrowRest,
  });

  /// Bow make/model (a compound is bought whole).
  final String? make;

  /// Cam type or system (free text: e.g. "binary", "hybrid",
  /// "soft wall").
  final String? camType;

  /// Let-off percentage (typically 60–90).
  final double? letOffPct;

  /// Scope make/model and magnification (the compound "sight").
  final String? scope;

  /// Peep sight make/size.
  final String? peepSight;

  /// Release aid type (wrist caliper, thumb, back tension, …).
  final String? releaseAid;

  /// Arrow rest type (drop-away, containment, …).
  final String? arrowRest;

  bool get isEmpty =>
      make == null &&
      camType == null &&
      letOffPct == null &&
      scope == null &&
      peepSight == null &&
      releaseAid == null &&
      arrowRest == null;
}

/// Traditional-family extras (traditional, longbow, historical):
/// usually one-piece or takedown wooden bows with no sights or
/// accessories.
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

/// Arrow-side setup — largely style-independent.
class ArrowSpecs {
  const ArrowSpecs({
    this.shaft,
    this.material,
    this.spine,
    this.cutLengthIn,
    this.pointType,
    this.pointWeightGr,
    this.fletching,
    this.nocks,
    this.diameterMm,
  });

  /// Shaft make/model.
  final String? shaft;

  /// Shaft material (carbon, aluminum, wood, …).
  final String? material;

  /// Shaft spine (e.g. 500).
  final double? spine;

  /// Cut length in inches (nock groove to end of shaft).
  final double? cutLengthIn;

  /// Point type (field, target, blunt, …).
  final String? pointType;

  /// Point weight in grains.
  final double? pointWeightGr;

  /// Fletching setup (free text: vanes or feathers, size, offset
  /// or helical).
  final String? fletching;

  /// Nocks (pin, bushing, press-fit, …).
  final String? nocks;

  /// Equivalent arrow-shaft diameter in millimetres. Used for the
  /// impact-marker size; null falls back to the app's marker-size
  /// setting. Stored in mm regardless of the display unit system —
  /// shaft diameters are conventionally metric.
  final double? diameterMm;

  bool get isEmpty =>
      shaft == null &&
      material == null &&
      spine == null &&
      cutLengthIn == null &&
      pointType == null &&
      pointWeightGr == null &&
      fletching == null &&
      nocks == null &&
      diameterMm == null;
}

/// One sight mark: the elevation (and optional windage) that zeros
/// a known distance. Readings are the sight's own scale numbers —
/// scales differ per maker, so interpret them against the bow's
/// sight, not absolutely.
class SightMark {
  const SightMark({
    required this.distanceM,
    required this.elevation,
    this.windage,
    this.note,
  });

  /// The distance this mark zeros, in meters (18, 50, 70 …).
  final double distanceM;

  /// Elevation (vertical) scale reading at this distance.
  final double elevation;

  /// Windage (horizontal) scale reading; often zero and adjusted
  /// on the day.
  final double? windage;

  /// Optional context (arrow batch, session conditions).
  final String? note;

  Map<String, dynamic> toJson() {
    final note = this.note;
    return {
      'distanceM': distanceM,
      'elevation': elevation,
      if (windage != null) 'windage': windage,
      if (note != null && note.isNotEmpty) 'note': note,
    };
  }

  static SightMark? fromJson(Object? json) {
    if (json is! Map) return null;
    final distance = json['distanceM'];
    if (distance is! num) return null;
    // Pre-elevation documents stored a free-text `setting`; keep
    // reading it when it parses as a number.
    final elevation = json['elevation'] is num
        ? json['elevation'] as num
        : double.tryParse(json['setting'] as String? ?? '');
    if (elevation == null) return null;
    final windage = json['windage'];
    final note = json['note'];
    return SightMark(
      distanceM: distance.toDouble(),
      elevation: elevation.toDouble(),
      windage: windage is num ? windage.toDouble() : null,
      note: note is String ? note : null,
    );
  }
}

class EquipmentSpecs {
  const EquipmentSpecs({
    this.bow = const BowSpecs(),
    this.recurve,
    this.compound,
    this.traditional,
    this.arrow = const ArrowSpecs(),
    this.sightMarks = const [],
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

  /// Sight marks by distance (sighted bows: recurve, compound).
  final List<SightMark> sightMarks;

  /// Free-form tuning/setup notes.
  final String? notes;

  bool get isEmpty =>
      bow.isEmpty &&
      (recurve?.isEmpty ?? true) &&
      (compound?.isEmpty ?? true) &&
      (traditional?.isEmpty ?? true) &&
      arrow.isEmpty &&
      sightMarks.isEmpty &&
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
      if (specs.bow.handedness != null)
        'handedness': specs.bow.handedness!.name,
      if (specs.bow.drawWeightLb != null)
        'drawWeightLb': specs.bow.drawWeightLb,
      if (specs.bow.drawLengthIn != null)
        'drawLengthIn': specs.bow.drawLengthIn,
      if (specs.bow.stringMaterial != null)
        'stringMaterial': specs.bow.stringMaterial,
      if (specs.bow.stringStrands != null)
        'stringStrands': specs.bow.stringStrands,
      if (specs.bow.nockingPoint != null)
        'nockingPoint': specs.bow.nockingPoint,
      if (specs.bow.braceHeightIn != null)
        'braceHeightIn': specs.bow.braceHeightIn,
    },
    if (specs.recurve != null && !specs.recurve!.isEmpty)
      'recurve': _stripNulls({
        'riser': specs.recurve!.riser,
        'limbs': specs.recurve!.limbs,
        'tillerIn': specs.recurve!.tillerIn,
        'sight': specs.recurve!.sight,
        'stabilizers': specs.recurve!.stabilizers,
        'clicker': specs.recurve!.clicker,
        'plunger': specs.recurve!.plunger,
        'arrowRest': specs.recurve!.arrowRest,
      }),
    if (specs.compound != null && !specs.compound!.isEmpty)
      'compound': _stripNulls({
        'make': specs.compound!.make,
        'camType': specs.compound!.camType,
        'letOffPct': specs.compound!.letOffPct,
        'scope': specs.compound!.scope,
        'peepSight': specs.compound!.peepSight,
        'releaseAid': specs.compound!.releaseAid,
        'arrowRest': specs.compound!.arrowRest,
      }),
    if (specs.traditional != null && !specs.traditional!.isEmpty)
      'traditional': _stripNulls({
        'make': specs.traditional!.make,
        'construction': specs.traditional!.construction,
        'material': specs.traditional!.material,
      }),
    'arrow': _stripNulls({
      'shaft': specs.arrow.shaft,
      'material': specs.arrow.material,
      'spine': specs.arrow.spine,
      'cutLengthIn': specs.arrow.cutLengthIn,
      'pointType': specs.arrow.pointType,
      'pointWeightGr': specs.arrow.pointWeightGr,
      'fletching': specs.arrow.fletching,
      'nocks': specs.arrow.nocks,
      'diameterMm': specs.arrow.diameterMm,
    }),
    if (specs.sightMarks.isNotEmpty)
      'sightMarks': [for (final mark in specs.sightMarks) mark.toJson()],
    if (notes != null && notes.isNotEmpty) 'notes': notes,
  });
}

/// Drops the null entries so documents stay compact.
Map<String, dynamic> _stripNulls(Map<String, dynamic> map) => {
  for (final entry in map.entries)
    if (entry.value != null) entry.key: entry.value,
};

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
  final sightMarksList = document['sightMarks'];
  return EquipmentSpecs(
    bow: bowMap is! Map
        ? const BowSpecs()
        : BowSpecs(
            handedness: _handedness(bowMap, 'handedness'),
            drawWeightLb: _number(bowMap, 'drawWeightLb'),
            drawLengthIn: _number(bowMap, 'drawLengthIn'),
            stringMaterial: _string(bowMap, 'stringMaterial'),
            stringStrands: _int(bowMap, 'stringStrands'),
            nockingPoint: _string(bowMap, 'nockingPoint'),
            braceHeightIn: _number(bowMap, 'braceHeightIn'),
          ),
    recurve: recurveMap is! Map
        ? null
        : RecurveSpecs(
            riser: _string(recurveMap, 'riser'),
            limbs: _string(recurveMap, 'limbs'),
            tillerIn: _number(recurveMap, 'tillerIn'),
            sight: _string(recurveMap, 'sight'),
            stabilizers: _string(recurveMap, 'stabilizers'),
            clicker: _string(recurveMap, 'clicker'),
            plunger: _string(recurveMap, 'plunger'),
            arrowRest: _string(recurveMap, 'arrowRest'),
          ),
    compound: compoundMap is! Map
        ? null
        : CompoundSpecs(
            make: _string(compoundMap, 'make'),
            camType: _string(compoundMap, 'camType'),
            letOffPct: _number(compoundMap, 'letOffPct'),
            scope: _string(compoundMap, 'scope'),
            peepSight: _string(compoundMap, 'peepSight'),
            releaseAid: _string(compoundMap, 'releaseAid'),
            arrowRest: _string(compoundMap, 'arrowRest'),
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
            material: _string(arrowMap, 'material'),
            spine: _number(arrowMap, 'spine'),
            cutLengthIn: _number(arrowMap, 'cutLengthIn'),
            pointType: _string(arrowMap, 'pointType'),
            pointWeightGr: _number(arrowMap, 'pointWeightGr'),
            fletching: _string(arrowMap, 'fletching'),
            nocks: _string(arrowMap, 'nocks'),
            diameterMm: _number(arrowMap, 'diameterMm'),
          ),
    sightMarks: sightMarksList is! List
        ? const []
        : [for (final mark in sightMarksList) ?SightMark.fromJson(mark)],
    notes: _string(document, 'notes'),
  );
}

String? _string(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is String ? value : null;
}

/// Unknown handedness values (a newer build's enum, say) read as
/// unset rather than failing the whole document.
BowHandedness? _handedness(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return switch (value) {
    'right' => BowHandedness.right,
    'left' => BowHandedness.left,
    _ => null,
  };
}

double? _number(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is num ? value.toDouble() : null;
}

int? _int(Map<dynamic, dynamic> map, String key) {
  final value = map[key];
  return value is num ? value.toInt() : null;
}
