/// Drift table definitions — the persisted shape of the design doc's
/// data model (docs/DESIGN.md, "Data model").
///
/// Conventions:
/// - text UUIDs as keys (sync-friendly; composite ids for ends/arrows
///   are derived from their parent ids),
/// - `created_at` / `modified_at` on user-data rows,
/// - round/face *definitions* are seeded constants in code, referenced
///   by id — never copied into rows,
/// - schema version 1; migrations start mattering at version 2.
library;

import 'package:drift/drift.dart';

import '../domain/equipment.dart';
import '../domain/session.dart';
import '../domain/session_reflection.dart';
import 'enum_converters.dart';
import 'equipment_type_converter.dart';

// Re-exported for the generated `database.g.dart`, which references
// the converters and imports this file.
export 'enum_converters.dart';
export 'equipment_type_converter.dart';

/// Row data class is `EquipmentProfileRow` to avoid colliding with the
/// domain [EquipmentProfile].
@DataClassName('EquipmentProfileRow')
class EquipmentProfiles extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text().map(const EquipmentTypeConverter())();

  /// Structured setup specs: one versioned-JSON document (see
  /// domain/equipment_specs.dart — decided against normalized
  /// tables). Null = no specs recorded.
  TextColumn get specs => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get modifiedAt => dateTime()();
  BoolColumn get archived => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

class Sessions extends Table {
  TextColumn get id => text()();

  /// Round definition id; null for free practice.
  TextColumn get roundId => text().nullable()();

  // Free-practice configuration (null for rounds).
  RealColumn get distanceM => real().nullable()();
  TextColumn get faceId => text().nullable()();
  IntColumn get freeArrowsPerEnd => integer().nullable()();

  // Practice configuration.
  IntColumn get practiceEndsTotal => integer().withDefault(const Constant(0))();
  IntColumn get practiceArrowsPerEnd =>
      integer().withDefault(const Constant(3))();
  BoolColumn get scoringStarted =>
      boolean().withDefault(const Constant(false))();
  BoolColumn get faceChangedAfterPractice =>
      boolean().withDefault(const Constant(true))();

  /// Fresh paper mounted from this scoring end on (hole tracking
  /// resets there); null when the only boundary is the
  /// practice→scoring transition.
  IntColumn get newFaceFromEnd => integer().nullable()();

  /// The session's line-breaker scoring rule (WA shaft-touching-line
  /// vs strict point), fixed at creation (#12).
  BoolColumn get lineBreaker => boolean().withDefault(const Constant(true))();

  /// The session's X-ring override: null follows the face's own ring
  /// (WA prints X only on 122/80 cm — #17); a concrete value is the
  /// shooter's ruleset (Vegas-style events count inner tens at 18 m).
  /// Fixed at creation, like [lineBreaker].
  BoolColumn get xRing => boolean().nullable()();

  /// Whether the faces-changed confirm fires by itself when the last
  /// configured practice end completes (#77). A flow preference, not
  /// a scoring rule — never rides the run record.
  BoolColumn get autoBeginScoring =>
      boolean().withDefault(const Constant(false))();

  /// Whether the shooter explicitly ended the session before its
  /// natural completion (#164). Defaults false: pre-#164 rows keep
  /// their existing park/resume behavior.
  BoolColumn get ended => boolean().withDefault(const Constant(false))();

  TextColumn get equipmentId => text().nullable()();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get modifiedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'ends_session_id', columns: {#sessionId})
class Ends extends Table {
  /// Composite id: `<sessionId>:p<index>` (practice) or
  /// `<sessionId>:s<index>` (scoring).
  TextColumn get id => text()();
  TextColumn get sessionId => text()();
  IntColumn get index => integer()();
  BoolColumn get isPractice => boolean()();
  BoolColumn get isNewFace => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@TableIndex(name: 'arrows_end_id', columns: {#endId})
class Arrows extends Table {
  /// Composite id: `<endId>:a<position>`.
  TextColumn get id => text()();
  TextColumn get endId => text()();
  IntColumn get position => integer()();
  IntColumn get value => integer()();
  BoolColumn get isX => boolean()();
  IntColumn get spot => integer().withDefault(const Constant(0))();
  RealColumn get x => real().nullable()();
  RealColumn get y => real().nullable()();
  TextColumn get source => text().map(
    const TolerantEnumConverter<ArrowSource>(
      ArrowSource.values,
      // Conservative: an unknown future provenance must not be
      // counted as machine-recognized.
      ArrowSource.manual,
    ),
  )();

  /// Recognition engine id (`RecognitionEngineId.name`) for
  /// recognized/corrected arrows; null when manually scored.
  TextColumn get engine => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One photo per end (retaking replaces). The image bytes live in the
/// PhotoStore, content-addressed by [contentHash]; the row is the
/// reference.
@TableIndex(name: 'photos_end_id', columns: {#endId})
class Photos extends Table {
  /// Composite id: `<endId>:<contentHash>`.
  TextColumn get id => text()();
  TextColumn get endId => text()();
  TextColumn get contentHash => text()();
  DateTimeColumn get capturedAt => dateTime()();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Subjective reflection recorded for a completed shooting session.
@DataClassName('SessionReflectionRow')
class SessionReflections extends Table {
  TextColumn get sessionId => text()();
  TextColumn get feeling => text()
      .map(
        const NullableTolerantEnumConverter<ReflectionFeeling>(
          ReflectionFeeling.values,
        ),
      )
      .nullable()();
  TextColumn get fitness => text()
      .map(
        const NullableTolerantEnumConverter<ReflectionFitness>(
          ReflectionFitness.values,
        ),
      )
      .nullable()();
  TextColumn get mainFocus => text()
      .map(
        const NullableTolerantEnumConverter<ReflectionFocus>(
          ReflectionFocus.values,
        ),
      )
      .nullable()();
  TextColumn get focusDetails => text().nullable()();
  TextColumn get progress => text()
      .map(
        const NullableTolerantEnumConverter<ReflectionProgress>(
          ReflectionProgress.values,
        ),
      )
      .nullable()();
  TextColumn get whatWentWell => text().nullable()();
  TextColumn get whatCouldBeImproved => text().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get modifiedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {sessionId};
}
