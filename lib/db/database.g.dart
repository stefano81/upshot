// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $EquipmentProfilesTable extends EquipmentProfiles
    with TableInfo<$EquipmentProfilesTable, EquipmentProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EquipmentProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<EquipmentType, String> type =
      GeneratedColumn<String>(
        'type',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<EquipmentType>($EquipmentProfilesTable.$convertertype);
  static const VerificationMeta _specsMeta = const VerificationMeta('specs');
  @override
  late final GeneratedColumn<String> specs = GeneratedColumn<String>(
    'specs',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modifiedAtMeta = const VerificationMeta(
    'modifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedAt = GeneratedColumn<DateTime>(
    'modified_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _archivedMeta = const VerificationMeta(
    'archived',
  );
  @override
  late final GeneratedColumn<bool> archived = GeneratedColumn<bool>(
    'archived',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("archived" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    type,
    specs,
    createdAt,
    modifiedAt,
    archived,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'equipment_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<EquipmentProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('specs')) {
      context.handle(
        _specsMeta,
        specs.isAcceptableOrUnknown(data['specs']!, _specsMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('modified_at')) {
      context.handle(
        _modifiedAtMeta,
        modifiedAt.isAcceptableOrUnknown(data['modified_at']!, _modifiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_modifiedAtMeta);
    }
    if (data.containsKey('archived')) {
      context.handle(
        _archivedMeta,
        archived.isAcceptableOrUnknown(data['archived']!, _archivedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EquipmentProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EquipmentProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      type: $EquipmentProfilesTable.$convertertype.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}type'],
        )!,
      ),
      specs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}specs'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      modifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_at'],
      )!,
      archived: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}archived'],
      )!,
    );
  }

  @override
  $EquipmentProfilesTable createAlias(String alias) {
    return $EquipmentProfilesTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<EquipmentType, String, String> $convertertype =
      const EquipmentTypeConverter();
}

class EquipmentProfileRow extends DataClass
    implements Insertable<EquipmentProfileRow> {
  final String id;
  final String name;
  final EquipmentType type;

  /// Structured setup specs: one versioned-JSON document (see
  /// domain/equipment_specs.dart — decided against normalized
  /// tables). Null = no specs recorded.
  final String? specs;
  final DateTime createdAt;
  final DateTime modifiedAt;
  final bool archived;
  const EquipmentProfileRow({
    required this.id,
    required this.name,
    required this.type,
    this.specs,
    required this.createdAt,
    required this.modifiedAt,
    required this.archived,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    {
      map['type'] = Variable<String>(
        $EquipmentProfilesTable.$convertertype.toSql(type),
      );
    }
    if (!nullToAbsent || specs != null) {
      map['specs'] = Variable<String>(specs);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['modified_at'] = Variable<DateTime>(modifiedAt);
    map['archived'] = Variable<bool>(archived);
    return map;
  }

  EquipmentProfilesCompanion toCompanion(bool nullToAbsent) {
    return EquipmentProfilesCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      specs: specs == null && nullToAbsent
          ? const Value.absent()
          : Value(specs),
      createdAt: Value(createdAt),
      modifiedAt: Value(modifiedAt),
      archived: Value(archived),
    );
  }

  factory EquipmentProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EquipmentProfileRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: $EquipmentProfilesTable.$convertertype.fromJson(
        serializer.fromJson<String>(json['type']),
      ),
      specs: serializer.fromJson<String?>(json['specs']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      modifiedAt: serializer.fromJson<DateTime>(json['modifiedAt']),
      archived: serializer.fromJson<bool>(json['archived']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(
        $EquipmentProfilesTable.$convertertype.toJson(type),
      ),
      'specs': serializer.toJson<String?>(specs),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'modifiedAt': serializer.toJson<DateTime>(modifiedAt),
      'archived': serializer.toJson<bool>(archived),
    };
  }

  EquipmentProfileRow copyWith({
    String? id,
    String? name,
    EquipmentType? type,
    Value<String?> specs = const Value.absent(),
    DateTime? createdAt,
    DateTime? modifiedAt,
    bool? archived,
  }) => EquipmentProfileRow(
    id: id ?? this.id,
    name: name ?? this.name,
    type: type ?? this.type,
    specs: specs.present ? specs.value : this.specs,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
    archived: archived ?? this.archived,
  );
  EquipmentProfileRow copyWithCompanion(EquipmentProfilesCompanion data) {
    return EquipmentProfileRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      specs: data.specs.present ? data.specs.value : this.specs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      modifiedAt: data.modifiedAt.present
          ? data.modifiedAt.value
          : this.modifiedAt,
      archived: data.archived.present ? data.archived.value : this.archived,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EquipmentProfileRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('specs: $specs, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('archived: $archived')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, type, specs, createdAt, modifiedAt, archived);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EquipmentProfileRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.specs == this.specs &&
          other.createdAt == this.createdAt &&
          other.modifiedAt == this.modifiedAt &&
          other.archived == this.archived);
}

class EquipmentProfilesCompanion extends UpdateCompanion<EquipmentProfileRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<EquipmentType> type;
  final Value<String?> specs;
  final Value<DateTime> createdAt;
  final Value<DateTime> modifiedAt;
  final Value<bool> archived;
  final Value<int> rowid;
  const EquipmentProfilesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.specs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.modifiedAt = const Value.absent(),
    this.archived = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EquipmentProfilesCompanion.insert({
    required String id,
    required String name,
    required EquipmentType type,
    this.specs = const Value.absent(),
    required DateTime createdAt,
    required DateTime modifiedAt,
    this.archived = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       type = Value(type),
       createdAt = Value(createdAt),
       modifiedAt = Value(modifiedAt);
  static Insertable<EquipmentProfileRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? specs,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? modifiedAt,
    Expression<bool>? archived,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (specs != null) 'specs': specs,
      if (createdAt != null) 'created_at': createdAt,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (archived != null) 'archived': archived,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EquipmentProfilesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<EquipmentType>? type,
    Value<String?>? specs,
    Value<DateTime>? createdAt,
    Value<DateTime>? modifiedAt,
    Value<bool>? archived,
    Value<int>? rowid,
  }) {
    return EquipmentProfilesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      specs: specs ?? this.specs,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      archived: archived ?? this.archived,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(
        $EquipmentProfilesTable.$convertertype.toSql(type.value),
      );
    }
    if (specs.present) {
      map['specs'] = Variable<String>(specs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (modifiedAt.present) {
      map['modified_at'] = Variable<DateTime>(modifiedAt.value);
    }
    if (archived.present) {
      map['archived'] = Variable<bool>(archived.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EquipmentProfilesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('specs: $specs, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('archived: $archived, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionsTable extends Sessions with TableInfo<$SessionsTable, Session> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _roundIdMeta = const VerificationMeta(
    'roundId',
  );
  @override
  late final GeneratedColumn<String> roundId = GeneratedColumn<String>(
    'round_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _distanceMMeta = const VerificationMeta(
    'distanceM',
  );
  @override
  late final GeneratedColumn<double> distanceM = GeneratedColumn<double>(
    'distance_m',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _faceIdMeta = const VerificationMeta('faceId');
  @override
  late final GeneratedColumn<String> faceId = GeneratedColumn<String>(
    'face_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _freeArrowsPerEndMeta = const VerificationMeta(
    'freeArrowsPerEnd',
  );
  @override
  late final GeneratedColumn<int> freeArrowsPerEnd = GeneratedColumn<int>(
    'free_arrows_per_end',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _practiceEndsTotalMeta = const VerificationMeta(
    'practiceEndsTotal',
  );
  @override
  late final GeneratedColumn<int> practiceEndsTotal = GeneratedColumn<int>(
    'practice_ends_total',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _practiceArrowsPerEndMeta =
      const VerificationMeta('practiceArrowsPerEnd');
  @override
  late final GeneratedColumn<int> practiceArrowsPerEnd = GeneratedColumn<int>(
    'practice_arrows_per_end',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3),
  );
  static const VerificationMeta _scoringStartedMeta = const VerificationMeta(
    'scoringStarted',
  );
  @override
  late final GeneratedColumn<bool> scoringStarted = GeneratedColumn<bool>(
    'scoring_started',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("scoring_started" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _faceChangedAfterPracticeMeta =
      const VerificationMeta('faceChangedAfterPractice');
  @override
  late final GeneratedColumn<bool> faceChangedAfterPractice =
      GeneratedColumn<bool>(
        'face_changed_after_practice',
        aliasedName,
        false,
        type: DriftSqlType.bool,
        requiredDuringInsert: false,
        defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("face_changed_after_practice" IN (0, 1))',
        ),
        defaultValue: const Constant(true),
      );
  static const VerificationMeta _newFaceFromEndMeta = const VerificationMeta(
    'newFaceFromEnd',
  );
  @override
  late final GeneratedColumn<int> newFaceFromEnd = GeneratedColumn<int>(
    'new_face_from_end',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lineBreakerMeta = const VerificationMeta(
    'lineBreaker',
  );
  @override
  late final GeneratedColumn<bool> lineBreaker = GeneratedColumn<bool>(
    'line_breaker',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("line_breaker" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _xRingMeta = const VerificationMeta('xRing');
  @override
  late final GeneratedColumn<bool> xRing = GeneratedColumn<bool>(
    'x_ring',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("x_ring" IN (0, 1))',
    ),
  );
  static const VerificationMeta _autoBeginScoringMeta = const VerificationMeta(
    'autoBeginScoring',
  );
  @override
  late final GeneratedColumn<bool> autoBeginScoring = GeneratedColumn<bool>(
    'auto_begin_scoring',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auto_begin_scoring" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _endedMeta = const VerificationMeta('ended');
  @override
  late final GeneratedColumn<bool> ended = GeneratedColumn<bool>(
    'ended',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ended" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _equipmentIdMeta = const VerificationMeta(
    'equipmentId',
  );
  @override
  late final GeneratedColumn<String> equipmentId = GeneratedColumn<String>(
    'equipment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
    'date',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modifiedAtMeta = const VerificationMeta(
    'modifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedAt = GeneratedColumn<DateTime>(
    'modified_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    roundId,
    distanceM,
    faceId,
    freeArrowsPerEnd,
    practiceEndsTotal,
    practiceArrowsPerEnd,
    scoringStarted,
    faceChangedAfterPractice,
    newFaceFromEnd,
    lineBreaker,
    xRing,
    autoBeginScoring,
    ended,
    equipmentId,
    date,
    createdAt,
    modifiedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<Session> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('round_id')) {
      context.handle(
        _roundIdMeta,
        roundId.isAcceptableOrUnknown(data['round_id']!, _roundIdMeta),
      );
    }
    if (data.containsKey('distance_m')) {
      context.handle(
        _distanceMMeta,
        distanceM.isAcceptableOrUnknown(data['distance_m']!, _distanceMMeta),
      );
    }
    if (data.containsKey('face_id')) {
      context.handle(
        _faceIdMeta,
        faceId.isAcceptableOrUnknown(data['face_id']!, _faceIdMeta),
      );
    }
    if (data.containsKey('free_arrows_per_end')) {
      context.handle(
        _freeArrowsPerEndMeta,
        freeArrowsPerEnd.isAcceptableOrUnknown(
          data['free_arrows_per_end']!,
          _freeArrowsPerEndMeta,
        ),
      );
    }
    if (data.containsKey('practice_ends_total')) {
      context.handle(
        _practiceEndsTotalMeta,
        practiceEndsTotal.isAcceptableOrUnknown(
          data['practice_ends_total']!,
          _practiceEndsTotalMeta,
        ),
      );
    }
    if (data.containsKey('practice_arrows_per_end')) {
      context.handle(
        _practiceArrowsPerEndMeta,
        practiceArrowsPerEnd.isAcceptableOrUnknown(
          data['practice_arrows_per_end']!,
          _practiceArrowsPerEndMeta,
        ),
      );
    }
    if (data.containsKey('scoring_started')) {
      context.handle(
        _scoringStartedMeta,
        scoringStarted.isAcceptableOrUnknown(
          data['scoring_started']!,
          _scoringStartedMeta,
        ),
      );
    }
    if (data.containsKey('face_changed_after_practice')) {
      context.handle(
        _faceChangedAfterPracticeMeta,
        faceChangedAfterPractice.isAcceptableOrUnknown(
          data['face_changed_after_practice']!,
          _faceChangedAfterPracticeMeta,
        ),
      );
    }
    if (data.containsKey('new_face_from_end')) {
      context.handle(
        _newFaceFromEndMeta,
        newFaceFromEnd.isAcceptableOrUnknown(
          data['new_face_from_end']!,
          _newFaceFromEndMeta,
        ),
      );
    }
    if (data.containsKey('line_breaker')) {
      context.handle(
        _lineBreakerMeta,
        lineBreaker.isAcceptableOrUnknown(
          data['line_breaker']!,
          _lineBreakerMeta,
        ),
      );
    }
    if (data.containsKey('x_ring')) {
      context.handle(
        _xRingMeta,
        xRing.isAcceptableOrUnknown(data['x_ring']!, _xRingMeta),
      );
    }
    if (data.containsKey('auto_begin_scoring')) {
      context.handle(
        _autoBeginScoringMeta,
        autoBeginScoring.isAcceptableOrUnknown(
          data['auto_begin_scoring']!,
          _autoBeginScoringMeta,
        ),
      );
    }
    if (data.containsKey('ended')) {
      context.handle(
        _endedMeta,
        ended.isAcceptableOrUnknown(data['ended']!, _endedMeta),
      );
    }
    if (data.containsKey('equipment_id')) {
      context.handle(
        _equipmentIdMeta,
        equipmentId.isAcceptableOrUnknown(
          data['equipment_id']!,
          _equipmentIdMeta,
        ),
      );
    }
    if (data.containsKey('date')) {
      context.handle(
        _dateMeta,
        date.isAcceptableOrUnknown(data['date']!, _dateMeta),
      );
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('modified_at')) {
      context.handle(
        _modifiedAtMeta,
        modifiedAt.isAcceptableOrUnknown(data['modified_at']!, _modifiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_modifiedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Session map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Session(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      roundId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}round_id'],
      ),
      distanceM: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}distance_m'],
      ),
      faceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}face_id'],
      ),
      freeArrowsPerEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}free_arrows_per_end'],
      ),
      practiceEndsTotal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}practice_ends_total'],
      )!,
      practiceArrowsPerEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}practice_arrows_per_end'],
      )!,
      scoringStarted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}scoring_started'],
      )!,
      faceChangedAfterPractice: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}face_changed_after_practice'],
      )!,
      newFaceFromEnd: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}new_face_from_end'],
      ),
      lineBreaker: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}line_breaker'],
      )!,
      xRing: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}x_ring'],
      ),
      autoBeginScoring: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auto_begin_scoring'],
      )!,
      ended: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ended'],
      )!,
      equipmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}equipment_id'],
      ),
      date: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      modifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_at'],
      )!,
    );
  }

  @override
  $SessionsTable createAlias(String alias) {
    return $SessionsTable(attachedDatabase, alias);
  }
}

class Session extends DataClass implements Insertable<Session> {
  final String id;

  /// Round definition id; null for free practice.
  final String? roundId;
  final double? distanceM;
  final String? faceId;
  final int? freeArrowsPerEnd;
  final int practiceEndsTotal;
  final int practiceArrowsPerEnd;
  final bool scoringStarted;
  final bool faceChangedAfterPractice;

  /// Fresh paper mounted from this scoring end on (hole tracking
  /// resets there); null when the only boundary is the
  /// practice→scoring transition.
  final int? newFaceFromEnd;

  /// The session's line-breaker scoring rule (WA shaft-touching-line
  /// vs strict point), fixed at creation (#12).
  final bool lineBreaker;

  /// The session's X-ring override: null follows the face's own ring
  /// (WA prints X only on 122/80 cm — #17); a concrete value is the
  /// shooter's ruleset (Vegas-style events count inner tens at 18 m).
  /// Fixed at creation, like [lineBreaker].
  final bool? xRing;

  /// Whether the faces-changed confirm fires by itself when the last
  /// configured practice end completes (#77). A flow preference, not
  /// a scoring rule — never rides the run record.
  final bool autoBeginScoring;

  /// Whether the shooter explicitly ended the session before its
  /// natural completion (#164). Defaults false: pre-#164 rows keep
  /// their existing park/resume behavior.
  final bool ended;
  final String? equipmentId;
  final DateTime date;
  final DateTime createdAt;
  final DateTime modifiedAt;
  const Session({
    required this.id,
    this.roundId,
    this.distanceM,
    this.faceId,
    this.freeArrowsPerEnd,
    required this.practiceEndsTotal,
    required this.practiceArrowsPerEnd,
    required this.scoringStarted,
    required this.faceChangedAfterPractice,
    this.newFaceFromEnd,
    required this.lineBreaker,
    this.xRing,
    required this.autoBeginScoring,
    required this.ended,
    this.equipmentId,
    required this.date,
    required this.createdAt,
    required this.modifiedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || roundId != null) {
      map['round_id'] = Variable<String>(roundId);
    }
    if (!nullToAbsent || distanceM != null) {
      map['distance_m'] = Variable<double>(distanceM);
    }
    if (!nullToAbsent || faceId != null) {
      map['face_id'] = Variable<String>(faceId);
    }
    if (!nullToAbsent || freeArrowsPerEnd != null) {
      map['free_arrows_per_end'] = Variable<int>(freeArrowsPerEnd);
    }
    map['practice_ends_total'] = Variable<int>(practiceEndsTotal);
    map['practice_arrows_per_end'] = Variable<int>(practiceArrowsPerEnd);
    map['scoring_started'] = Variable<bool>(scoringStarted);
    map['face_changed_after_practice'] = Variable<bool>(
      faceChangedAfterPractice,
    );
    if (!nullToAbsent || newFaceFromEnd != null) {
      map['new_face_from_end'] = Variable<int>(newFaceFromEnd);
    }
    map['line_breaker'] = Variable<bool>(lineBreaker);
    if (!nullToAbsent || xRing != null) {
      map['x_ring'] = Variable<bool>(xRing);
    }
    map['auto_begin_scoring'] = Variable<bool>(autoBeginScoring);
    map['ended'] = Variable<bool>(ended);
    if (!nullToAbsent || equipmentId != null) {
      map['equipment_id'] = Variable<String>(equipmentId);
    }
    map['date'] = Variable<DateTime>(date);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['modified_at'] = Variable<DateTime>(modifiedAt);
    return map;
  }

  SessionsCompanion toCompanion(bool nullToAbsent) {
    return SessionsCompanion(
      id: Value(id),
      roundId: roundId == null && nullToAbsent
          ? const Value.absent()
          : Value(roundId),
      distanceM: distanceM == null && nullToAbsent
          ? const Value.absent()
          : Value(distanceM),
      faceId: faceId == null && nullToAbsent
          ? const Value.absent()
          : Value(faceId),
      freeArrowsPerEnd: freeArrowsPerEnd == null && nullToAbsent
          ? const Value.absent()
          : Value(freeArrowsPerEnd),
      practiceEndsTotal: Value(practiceEndsTotal),
      practiceArrowsPerEnd: Value(practiceArrowsPerEnd),
      scoringStarted: Value(scoringStarted),
      faceChangedAfterPractice: Value(faceChangedAfterPractice),
      newFaceFromEnd: newFaceFromEnd == null && nullToAbsent
          ? const Value.absent()
          : Value(newFaceFromEnd),
      lineBreaker: Value(lineBreaker),
      xRing: xRing == null && nullToAbsent
          ? const Value.absent()
          : Value(xRing),
      autoBeginScoring: Value(autoBeginScoring),
      ended: Value(ended),
      equipmentId: equipmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(equipmentId),
      date: Value(date),
      createdAt: Value(createdAt),
      modifiedAt: Value(modifiedAt),
    );
  }

  factory Session.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Session(
      id: serializer.fromJson<String>(json['id']),
      roundId: serializer.fromJson<String?>(json['roundId']),
      distanceM: serializer.fromJson<double?>(json['distanceM']),
      faceId: serializer.fromJson<String?>(json['faceId']),
      freeArrowsPerEnd: serializer.fromJson<int?>(json['freeArrowsPerEnd']),
      practiceEndsTotal: serializer.fromJson<int>(json['practiceEndsTotal']),
      practiceArrowsPerEnd: serializer.fromJson<int>(
        json['practiceArrowsPerEnd'],
      ),
      scoringStarted: serializer.fromJson<bool>(json['scoringStarted']),
      faceChangedAfterPractice: serializer.fromJson<bool>(
        json['faceChangedAfterPractice'],
      ),
      newFaceFromEnd: serializer.fromJson<int?>(json['newFaceFromEnd']),
      lineBreaker: serializer.fromJson<bool>(json['lineBreaker']),
      xRing: serializer.fromJson<bool?>(json['xRing']),
      autoBeginScoring: serializer.fromJson<bool>(json['autoBeginScoring']),
      ended: serializer.fromJson<bool>(json['ended']),
      equipmentId: serializer.fromJson<String?>(json['equipmentId']),
      date: serializer.fromJson<DateTime>(json['date']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      modifiedAt: serializer.fromJson<DateTime>(json['modifiedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'roundId': serializer.toJson<String?>(roundId),
      'distanceM': serializer.toJson<double?>(distanceM),
      'faceId': serializer.toJson<String?>(faceId),
      'freeArrowsPerEnd': serializer.toJson<int?>(freeArrowsPerEnd),
      'practiceEndsTotal': serializer.toJson<int>(practiceEndsTotal),
      'practiceArrowsPerEnd': serializer.toJson<int>(practiceArrowsPerEnd),
      'scoringStarted': serializer.toJson<bool>(scoringStarted),
      'faceChangedAfterPractice': serializer.toJson<bool>(
        faceChangedAfterPractice,
      ),
      'newFaceFromEnd': serializer.toJson<int?>(newFaceFromEnd),
      'lineBreaker': serializer.toJson<bool>(lineBreaker),
      'xRing': serializer.toJson<bool?>(xRing),
      'autoBeginScoring': serializer.toJson<bool>(autoBeginScoring),
      'ended': serializer.toJson<bool>(ended),
      'equipmentId': serializer.toJson<String?>(equipmentId),
      'date': serializer.toJson<DateTime>(date),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'modifiedAt': serializer.toJson<DateTime>(modifiedAt),
    };
  }

  Session copyWith({
    String? id,
    Value<String?> roundId = const Value.absent(),
    Value<double?> distanceM = const Value.absent(),
    Value<String?> faceId = const Value.absent(),
    Value<int?> freeArrowsPerEnd = const Value.absent(),
    int? practiceEndsTotal,
    int? practiceArrowsPerEnd,
    bool? scoringStarted,
    bool? faceChangedAfterPractice,
    Value<int?> newFaceFromEnd = const Value.absent(),
    bool? lineBreaker,
    Value<bool?> xRing = const Value.absent(),
    bool? autoBeginScoring,
    bool? ended,
    Value<String?> equipmentId = const Value.absent(),
    DateTime? date,
    DateTime? createdAt,
    DateTime? modifiedAt,
  }) => Session(
    id: id ?? this.id,
    roundId: roundId.present ? roundId.value : this.roundId,
    distanceM: distanceM.present ? distanceM.value : this.distanceM,
    faceId: faceId.present ? faceId.value : this.faceId,
    freeArrowsPerEnd: freeArrowsPerEnd.present
        ? freeArrowsPerEnd.value
        : this.freeArrowsPerEnd,
    practiceEndsTotal: practiceEndsTotal ?? this.practiceEndsTotal,
    practiceArrowsPerEnd: practiceArrowsPerEnd ?? this.practiceArrowsPerEnd,
    scoringStarted: scoringStarted ?? this.scoringStarted,
    faceChangedAfterPractice:
        faceChangedAfterPractice ?? this.faceChangedAfterPractice,
    newFaceFromEnd: newFaceFromEnd.present
        ? newFaceFromEnd.value
        : this.newFaceFromEnd,
    lineBreaker: lineBreaker ?? this.lineBreaker,
    xRing: xRing.present ? xRing.value : this.xRing,
    autoBeginScoring: autoBeginScoring ?? this.autoBeginScoring,
    ended: ended ?? this.ended,
    equipmentId: equipmentId.present ? equipmentId.value : this.equipmentId,
    date: date ?? this.date,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
  );
  Session copyWithCompanion(SessionsCompanion data) {
    return Session(
      id: data.id.present ? data.id.value : this.id,
      roundId: data.roundId.present ? data.roundId.value : this.roundId,
      distanceM: data.distanceM.present ? data.distanceM.value : this.distanceM,
      faceId: data.faceId.present ? data.faceId.value : this.faceId,
      freeArrowsPerEnd: data.freeArrowsPerEnd.present
          ? data.freeArrowsPerEnd.value
          : this.freeArrowsPerEnd,
      practiceEndsTotal: data.practiceEndsTotal.present
          ? data.practiceEndsTotal.value
          : this.practiceEndsTotal,
      practiceArrowsPerEnd: data.practiceArrowsPerEnd.present
          ? data.practiceArrowsPerEnd.value
          : this.practiceArrowsPerEnd,
      scoringStarted: data.scoringStarted.present
          ? data.scoringStarted.value
          : this.scoringStarted,
      faceChangedAfterPractice: data.faceChangedAfterPractice.present
          ? data.faceChangedAfterPractice.value
          : this.faceChangedAfterPractice,
      newFaceFromEnd: data.newFaceFromEnd.present
          ? data.newFaceFromEnd.value
          : this.newFaceFromEnd,
      lineBreaker: data.lineBreaker.present
          ? data.lineBreaker.value
          : this.lineBreaker,
      xRing: data.xRing.present ? data.xRing.value : this.xRing,
      autoBeginScoring: data.autoBeginScoring.present
          ? data.autoBeginScoring.value
          : this.autoBeginScoring,
      ended: data.ended.present ? data.ended.value : this.ended,
      equipmentId: data.equipmentId.present
          ? data.equipmentId.value
          : this.equipmentId,
      date: data.date.present ? data.date.value : this.date,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      modifiedAt: data.modifiedAt.present
          ? data.modifiedAt.value
          : this.modifiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Session(')
          ..write('id: $id, ')
          ..write('roundId: $roundId, ')
          ..write('distanceM: $distanceM, ')
          ..write('faceId: $faceId, ')
          ..write('freeArrowsPerEnd: $freeArrowsPerEnd, ')
          ..write('practiceEndsTotal: $practiceEndsTotal, ')
          ..write('practiceArrowsPerEnd: $practiceArrowsPerEnd, ')
          ..write('scoringStarted: $scoringStarted, ')
          ..write('faceChangedAfterPractice: $faceChangedAfterPractice, ')
          ..write('newFaceFromEnd: $newFaceFromEnd, ')
          ..write('lineBreaker: $lineBreaker, ')
          ..write('xRing: $xRing, ')
          ..write('autoBeginScoring: $autoBeginScoring, ')
          ..write('ended: $ended, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('date: $date, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    roundId,
    distanceM,
    faceId,
    freeArrowsPerEnd,
    practiceEndsTotal,
    practiceArrowsPerEnd,
    scoringStarted,
    faceChangedAfterPractice,
    newFaceFromEnd,
    lineBreaker,
    xRing,
    autoBeginScoring,
    ended,
    equipmentId,
    date,
    createdAt,
    modifiedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Session &&
          other.id == this.id &&
          other.roundId == this.roundId &&
          other.distanceM == this.distanceM &&
          other.faceId == this.faceId &&
          other.freeArrowsPerEnd == this.freeArrowsPerEnd &&
          other.practiceEndsTotal == this.practiceEndsTotal &&
          other.practiceArrowsPerEnd == this.practiceArrowsPerEnd &&
          other.scoringStarted == this.scoringStarted &&
          other.faceChangedAfterPractice == this.faceChangedAfterPractice &&
          other.newFaceFromEnd == this.newFaceFromEnd &&
          other.lineBreaker == this.lineBreaker &&
          other.xRing == this.xRing &&
          other.autoBeginScoring == this.autoBeginScoring &&
          other.ended == this.ended &&
          other.equipmentId == this.equipmentId &&
          other.date == this.date &&
          other.createdAt == this.createdAt &&
          other.modifiedAt == this.modifiedAt);
}

class SessionsCompanion extends UpdateCompanion<Session> {
  final Value<String> id;
  final Value<String?> roundId;
  final Value<double?> distanceM;
  final Value<String?> faceId;
  final Value<int?> freeArrowsPerEnd;
  final Value<int> practiceEndsTotal;
  final Value<int> practiceArrowsPerEnd;
  final Value<bool> scoringStarted;
  final Value<bool> faceChangedAfterPractice;
  final Value<int?> newFaceFromEnd;
  final Value<bool> lineBreaker;
  final Value<bool?> xRing;
  final Value<bool> autoBeginScoring;
  final Value<bool> ended;
  final Value<String?> equipmentId;
  final Value<DateTime> date;
  final Value<DateTime> createdAt;
  final Value<DateTime> modifiedAt;
  final Value<int> rowid;
  const SessionsCompanion({
    this.id = const Value.absent(),
    this.roundId = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.faceId = const Value.absent(),
    this.freeArrowsPerEnd = const Value.absent(),
    this.practiceEndsTotal = const Value.absent(),
    this.practiceArrowsPerEnd = const Value.absent(),
    this.scoringStarted = const Value.absent(),
    this.faceChangedAfterPractice = const Value.absent(),
    this.newFaceFromEnd = const Value.absent(),
    this.lineBreaker = const Value.absent(),
    this.xRing = const Value.absent(),
    this.autoBeginScoring = const Value.absent(),
    this.ended = const Value.absent(),
    this.equipmentId = const Value.absent(),
    this.date = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.modifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionsCompanion.insert({
    required String id,
    this.roundId = const Value.absent(),
    this.distanceM = const Value.absent(),
    this.faceId = const Value.absent(),
    this.freeArrowsPerEnd = const Value.absent(),
    this.practiceEndsTotal = const Value.absent(),
    this.practiceArrowsPerEnd = const Value.absent(),
    this.scoringStarted = const Value.absent(),
    this.faceChangedAfterPractice = const Value.absent(),
    this.newFaceFromEnd = const Value.absent(),
    this.lineBreaker = const Value.absent(),
    this.xRing = const Value.absent(),
    this.autoBeginScoring = const Value.absent(),
    this.ended = const Value.absent(),
    this.equipmentId = const Value.absent(),
    required DateTime date,
    required DateTime createdAt,
    required DateTime modifiedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       date = Value(date),
       createdAt = Value(createdAt),
       modifiedAt = Value(modifiedAt);
  static Insertable<Session> custom({
    Expression<String>? id,
    Expression<String>? roundId,
    Expression<double>? distanceM,
    Expression<String>? faceId,
    Expression<int>? freeArrowsPerEnd,
    Expression<int>? practiceEndsTotal,
    Expression<int>? practiceArrowsPerEnd,
    Expression<bool>? scoringStarted,
    Expression<bool>? faceChangedAfterPractice,
    Expression<int>? newFaceFromEnd,
    Expression<bool>? lineBreaker,
    Expression<bool>? xRing,
    Expression<bool>? autoBeginScoring,
    Expression<bool>? ended,
    Expression<String>? equipmentId,
    Expression<DateTime>? date,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? modifiedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (roundId != null) 'round_id': roundId,
      if (distanceM != null) 'distance_m': distanceM,
      if (faceId != null) 'face_id': faceId,
      if (freeArrowsPerEnd != null) 'free_arrows_per_end': freeArrowsPerEnd,
      if (practiceEndsTotal != null) 'practice_ends_total': practiceEndsTotal,
      if (practiceArrowsPerEnd != null)
        'practice_arrows_per_end': practiceArrowsPerEnd,
      if (scoringStarted != null) 'scoring_started': scoringStarted,
      if (faceChangedAfterPractice != null)
        'face_changed_after_practice': faceChangedAfterPractice,
      if (newFaceFromEnd != null) 'new_face_from_end': newFaceFromEnd,
      if (lineBreaker != null) 'line_breaker': lineBreaker,
      if (xRing != null) 'x_ring': xRing,
      if (autoBeginScoring != null) 'auto_begin_scoring': autoBeginScoring,
      if (ended != null) 'ended': ended,
      if (equipmentId != null) 'equipment_id': equipmentId,
      if (date != null) 'date': date,
      if (createdAt != null) 'created_at': createdAt,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionsCompanion copyWith({
    Value<String>? id,
    Value<String?>? roundId,
    Value<double?>? distanceM,
    Value<String?>? faceId,
    Value<int?>? freeArrowsPerEnd,
    Value<int>? practiceEndsTotal,
    Value<int>? practiceArrowsPerEnd,
    Value<bool>? scoringStarted,
    Value<bool>? faceChangedAfterPractice,
    Value<int?>? newFaceFromEnd,
    Value<bool>? lineBreaker,
    Value<bool?>? xRing,
    Value<bool>? autoBeginScoring,
    Value<bool>? ended,
    Value<String?>? equipmentId,
    Value<DateTime>? date,
    Value<DateTime>? createdAt,
    Value<DateTime>? modifiedAt,
    Value<int>? rowid,
  }) {
    return SessionsCompanion(
      id: id ?? this.id,
      roundId: roundId ?? this.roundId,
      distanceM: distanceM ?? this.distanceM,
      faceId: faceId ?? this.faceId,
      freeArrowsPerEnd: freeArrowsPerEnd ?? this.freeArrowsPerEnd,
      practiceEndsTotal: practiceEndsTotal ?? this.practiceEndsTotal,
      practiceArrowsPerEnd: practiceArrowsPerEnd ?? this.practiceArrowsPerEnd,
      scoringStarted: scoringStarted ?? this.scoringStarted,
      faceChangedAfterPractice:
          faceChangedAfterPractice ?? this.faceChangedAfterPractice,
      newFaceFromEnd: newFaceFromEnd ?? this.newFaceFromEnd,
      lineBreaker: lineBreaker ?? this.lineBreaker,
      xRing: xRing ?? this.xRing,
      autoBeginScoring: autoBeginScoring ?? this.autoBeginScoring,
      ended: ended ?? this.ended,
      equipmentId: equipmentId ?? this.equipmentId,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (roundId.present) {
      map['round_id'] = Variable<String>(roundId.value);
    }
    if (distanceM.present) {
      map['distance_m'] = Variable<double>(distanceM.value);
    }
    if (faceId.present) {
      map['face_id'] = Variable<String>(faceId.value);
    }
    if (freeArrowsPerEnd.present) {
      map['free_arrows_per_end'] = Variable<int>(freeArrowsPerEnd.value);
    }
    if (practiceEndsTotal.present) {
      map['practice_ends_total'] = Variable<int>(practiceEndsTotal.value);
    }
    if (practiceArrowsPerEnd.present) {
      map['practice_arrows_per_end'] = Variable<int>(
        practiceArrowsPerEnd.value,
      );
    }
    if (scoringStarted.present) {
      map['scoring_started'] = Variable<bool>(scoringStarted.value);
    }
    if (faceChangedAfterPractice.present) {
      map['face_changed_after_practice'] = Variable<bool>(
        faceChangedAfterPractice.value,
      );
    }
    if (newFaceFromEnd.present) {
      map['new_face_from_end'] = Variable<int>(newFaceFromEnd.value);
    }
    if (lineBreaker.present) {
      map['line_breaker'] = Variable<bool>(lineBreaker.value);
    }
    if (xRing.present) {
      map['x_ring'] = Variable<bool>(xRing.value);
    }
    if (autoBeginScoring.present) {
      map['auto_begin_scoring'] = Variable<bool>(autoBeginScoring.value);
    }
    if (ended.present) {
      map['ended'] = Variable<bool>(ended.value);
    }
    if (equipmentId.present) {
      map['equipment_id'] = Variable<String>(equipmentId.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (modifiedAt.present) {
      map['modified_at'] = Variable<DateTime>(modifiedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionsCompanion(')
          ..write('id: $id, ')
          ..write('roundId: $roundId, ')
          ..write('distanceM: $distanceM, ')
          ..write('faceId: $faceId, ')
          ..write('freeArrowsPerEnd: $freeArrowsPerEnd, ')
          ..write('practiceEndsTotal: $practiceEndsTotal, ')
          ..write('practiceArrowsPerEnd: $practiceArrowsPerEnd, ')
          ..write('scoringStarted: $scoringStarted, ')
          ..write('faceChangedAfterPractice: $faceChangedAfterPractice, ')
          ..write('newFaceFromEnd: $newFaceFromEnd, ')
          ..write('lineBreaker: $lineBreaker, ')
          ..write('xRing: $xRing, ')
          ..write('autoBeginScoring: $autoBeginScoring, ')
          ..write('ended: $ended, ')
          ..write('equipmentId: $equipmentId, ')
          ..write('date: $date, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EndsTable extends Ends with TableInfo<$EndsTable, End> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EndsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
    'index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isPracticeMeta = const VerificationMeta(
    'isPractice',
  );
  @override
  late final GeneratedColumn<bool> isPractice = GeneratedColumn<bool>(
    'is_practice',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_practice" IN (0, 1))',
    ),
  );
  static const VerificationMeta _isNewFaceMeta = const VerificationMeta(
    'isNewFace',
  );
  @override
  late final GeneratedColumn<bool> isNewFace = GeneratedColumn<bool>(
    'is_new_face',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_new_face" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sessionId,
    index,
    isPractice,
    isNewFace,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ends';
  @override
  VerificationContext validateIntegrity(
    Insertable<End> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('index')) {
      context.handle(
        _indexMeta,
        index.isAcceptableOrUnknown(data['index']!, _indexMeta),
      );
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('is_practice')) {
      context.handle(
        _isPracticeMeta,
        isPractice.isAcceptableOrUnknown(data['is_practice']!, _isPracticeMeta),
      );
    } else if (isInserting) {
      context.missing(_isPracticeMeta);
    }
    if (data.containsKey('is_new_face')) {
      context.handle(
        _isNewFaceMeta,
        isNewFace.isAcceptableOrUnknown(data['is_new_face']!, _isNewFaceMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  End map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return End(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      index: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}index'],
      )!,
      isPractice: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_practice'],
      )!,
      isNewFace: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_new_face'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $EndsTable createAlias(String alias) {
    return $EndsTable(attachedDatabase, alias);
  }
}

class End extends DataClass implements Insertable<End> {
  /// Composite id: `<sessionId>:p<index>` (practice) or
  /// `<sessionId>:s<index>` (scoring).
  final String id;
  final String sessionId;
  final int index;
  final bool isPractice;
  final bool isNewFace;
  final DateTime createdAt;
  const End({
    required this.id,
    required this.sessionId,
    required this.index,
    required this.isPractice,
    required this.isNewFace,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['session_id'] = Variable<String>(sessionId);
    map['index'] = Variable<int>(index);
    map['is_practice'] = Variable<bool>(isPractice);
    map['is_new_face'] = Variable<bool>(isNewFace);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  EndsCompanion toCompanion(bool nullToAbsent) {
    return EndsCompanion(
      id: Value(id),
      sessionId: Value(sessionId),
      index: Value(index),
      isPractice: Value(isPractice),
      isNewFace: Value(isNewFace),
      createdAt: Value(createdAt),
    );
  }

  factory End.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return End(
      id: serializer.fromJson<String>(json['id']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      index: serializer.fromJson<int>(json['index']),
      isPractice: serializer.fromJson<bool>(json['isPractice']),
      isNewFace: serializer.fromJson<bool>(json['isNewFace']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sessionId': serializer.toJson<String>(sessionId),
      'index': serializer.toJson<int>(index),
      'isPractice': serializer.toJson<bool>(isPractice),
      'isNewFace': serializer.toJson<bool>(isNewFace),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  End copyWith({
    String? id,
    String? sessionId,
    int? index,
    bool? isPractice,
    bool? isNewFace,
    DateTime? createdAt,
  }) => End(
    id: id ?? this.id,
    sessionId: sessionId ?? this.sessionId,
    index: index ?? this.index,
    isPractice: isPractice ?? this.isPractice,
    isNewFace: isNewFace ?? this.isNewFace,
    createdAt: createdAt ?? this.createdAt,
  );
  End copyWithCompanion(EndsCompanion data) {
    return End(
      id: data.id.present ? data.id.value : this.id,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      index: data.index.present ? data.index.value : this.index,
      isPractice: data.isPractice.present
          ? data.isPractice.value
          : this.isPractice,
      isNewFace: data.isNewFace.present ? data.isNewFace.value : this.isNewFace,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('End(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('index: $index, ')
          ..write('isPractice: $isPractice, ')
          ..write('isNewFace: $isNewFace, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sessionId, index, isPractice, isNewFace, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is End &&
          other.id == this.id &&
          other.sessionId == this.sessionId &&
          other.index == this.index &&
          other.isPractice == this.isPractice &&
          other.isNewFace == this.isNewFace &&
          other.createdAt == this.createdAt);
}

class EndsCompanion extends UpdateCompanion<End> {
  final Value<String> id;
  final Value<String> sessionId;
  final Value<int> index;
  final Value<bool> isPractice;
  final Value<bool> isNewFace;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const EndsCompanion({
    this.id = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.index = const Value.absent(),
    this.isPractice = const Value.absent(),
    this.isNewFace = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EndsCompanion.insert({
    required String id,
    required String sessionId,
    required int index,
    required bool isPractice,
    this.isNewFace = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sessionId = Value(sessionId),
       index = Value(index),
       isPractice = Value(isPractice),
       createdAt = Value(createdAt);
  static Insertable<End> custom({
    Expression<String>? id,
    Expression<String>? sessionId,
    Expression<int>? index,
    Expression<bool>? isPractice,
    Expression<bool>? isNewFace,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sessionId != null) 'session_id': sessionId,
      if (index != null) 'index': index,
      if (isPractice != null) 'is_practice': isPractice,
      if (isNewFace != null) 'is_new_face': isNewFace,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EndsCompanion copyWith({
    Value<String>? id,
    Value<String>? sessionId,
    Value<int>? index,
    Value<bool>? isPractice,
    Value<bool>? isNewFace,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return EndsCompanion(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      index: index ?? this.index,
      isPractice: isPractice ?? this.isPractice,
      isNewFace: isNewFace ?? this.isNewFace,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (isPractice.present) {
      map['is_practice'] = Variable<bool>(isPractice.value);
    }
    if (isNewFace.present) {
      map['is_new_face'] = Variable<bool>(isNewFace.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EndsCompanion(')
          ..write('id: $id, ')
          ..write('sessionId: $sessionId, ')
          ..write('index: $index, ')
          ..write('isPractice: $isPractice, ')
          ..write('isNewFace: $isNewFace, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ArrowsTable extends Arrows with TableInfo<$ArrowsTable, Arrow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ArrowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endIdMeta = const VerificationMeta('endId');
  @override
  late final GeneratedColumn<String> endId = GeneratedColumn<String>(
    'end_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<int> value = GeneratedColumn<int>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isXMeta = const VerificationMeta('isX');
  @override
  late final GeneratedColumn<bool> isX = GeneratedColumn<bool>(
    'is_x',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_x" IN (0, 1))',
    ),
  );
  static const VerificationMeta _spotMeta = const VerificationMeta('spot');
  @override
  late final GeneratedColumn<int> spot = GeneratedColumn<int>(
    'spot',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _xMeta = const VerificationMeta('x');
  @override
  late final GeneratedColumn<double> x = GeneratedColumn<double>(
    'x',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yMeta = const VerificationMeta('y');
  @override
  late final GeneratedColumn<double> y = GeneratedColumn<double>(
    'y',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ArrowSource, String> source =
      GeneratedColumn<String>(
        'source',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<ArrowSource>($ArrowsTable.$convertersource);
  static const VerificationMeta _engineMeta = const VerificationMeta('engine');
  @override
  late final GeneratedColumn<String> engine = GeneratedColumn<String>(
    'engine',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    endId,
    position,
    value,
    isX,
    spot,
    x,
    y,
    source,
    engine,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'arrows';
  @override
  VerificationContext validateIntegrity(
    Insertable<Arrow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('end_id')) {
      context.handle(
        _endIdMeta,
        endId.isAcceptableOrUnknown(data['end_id']!, _endIdMeta),
      );
    } else if (isInserting) {
      context.missing(_endIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('is_x')) {
      context.handle(
        _isXMeta,
        isX.isAcceptableOrUnknown(data['is_x']!, _isXMeta),
      );
    } else if (isInserting) {
      context.missing(_isXMeta);
    }
    if (data.containsKey('spot')) {
      context.handle(
        _spotMeta,
        spot.isAcceptableOrUnknown(data['spot']!, _spotMeta),
      );
    }
    if (data.containsKey('x')) {
      context.handle(_xMeta, x.isAcceptableOrUnknown(data['x']!, _xMeta));
    }
    if (data.containsKey('y')) {
      context.handle(_yMeta, y.isAcceptableOrUnknown(data['y']!, _yMeta));
    }
    if (data.containsKey('engine')) {
      context.handle(
        _engineMeta,
        engine.isAcceptableOrUnknown(data['engine']!, _engineMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Arrow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Arrow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      endId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}value'],
      )!,
      isX: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_x'],
      )!,
      spot: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}spot'],
      )!,
      x: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}x'],
      ),
      y: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}y'],
      ),
      source: $ArrowsTable.$convertersource.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}source'],
        )!,
      ),
      engine: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}engine'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ArrowsTable createAlias(String alias) {
    return $ArrowsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ArrowSource, String, String> $convertersource =
      const EnumNameConverter<ArrowSource>(ArrowSource.values);
}

class Arrow extends DataClass implements Insertable<Arrow> {
  /// Composite id: `<endId>:a<position>`.
  final String id;
  final String endId;
  final int position;
  final int value;
  final bool isX;
  final int spot;
  final double? x;
  final double? y;
  final ArrowSource source;

  /// Recognition engine id (`RecognitionEngineId.name`) for
  /// recognized/corrected arrows; null when manually scored.
  final String? engine;
  final DateTime createdAt;
  const Arrow({
    required this.id,
    required this.endId,
    required this.position,
    required this.value,
    required this.isX,
    required this.spot,
    this.x,
    this.y,
    required this.source,
    this.engine,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['end_id'] = Variable<String>(endId);
    map['position'] = Variable<int>(position);
    map['value'] = Variable<int>(value);
    map['is_x'] = Variable<bool>(isX);
    map['spot'] = Variable<int>(spot);
    if (!nullToAbsent || x != null) {
      map['x'] = Variable<double>(x);
    }
    if (!nullToAbsent || y != null) {
      map['y'] = Variable<double>(y);
    }
    {
      map['source'] = Variable<String>(
        $ArrowsTable.$convertersource.toSql(source),
      );
    }
    if (!nullToAbsent || engine != null) {
      map['engine'] = Variable<String>(engine);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ArrowsCompanion toCompanion(bool nullToAbsent) {
    return ArrowsCompanion(
      id: Value(id),
      endId: Value(endId),
      position: Value(position),
      value: Value(value),
      isX: Value(isX),
      spot: Value(spot),
      x: x == null && nullToAbsent ? const Value.absent() : Value(x),
      y: y == null && nullToAbsent ? const Value.absent() : Value(y),
      source: Value(source),
      engine: engine == null && nullToAbsent
          ? const Value.absent()
          : Value(engine),
      createdAt: Value(createdAt),
    );
  }

  factory Arrow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Arrow(
      id: serializer.fromJson<String>(json['id']),
      endId: serializer.fromJson<String>(json['endId']),
      position: serializer.fromJson<int>(json['position']),
      value: serializer.fromJson<int>(json['value']),
      isX: serializer.fromJson<bool>(json['isX']),
      spot: serializer.fromJson<int>(json['spot']),
      x: serializer.fromJson<double?>(json['x']),
      y: serializer.fromJson<double?>(json['y']),
      source: $ArrowsTable.$convertersource.fromJson(
        serializer.fromJson<String>(json['source']),
      ),
      engine: serializer.fromJson<String?>(json['engine']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'endId': serializer.toJson<String>(endId),
      'position': serializer.toJson<int>(position),
      'value': serializer.toJson<int>(value),
      'isX': serializer.toJson<bool>(isX),
      'spot': serializer.toJson<int>(spot),
      'x': serializer.toJson<double?>(x),
      'y': serializer.toJson<double?>(y),
      'source': serializer.toJson<String>(
        $ArrowsTable.$convertersource.toJson(source),
      ),
      'engine': serializer.toJson<String?>(engine),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Arrow copyWith({
    String? id,
    String? endId,
    int? position,
    int? value,
    bool? isX,
    int? spot,
    Value<double?> x = const Value.absent(),
    Value<double?> y = const Value.absent(),
    ArrowSource? source,
    Value<String?> engine = const Value.absent(),
    DateTime? createdAt,
  }) => Arrow(
    id: id ?? this.id,
    endId: endId ?? this.endId,
    position: position ?? this.position,
    value: value ?? this.value,
    isX: isX ?? this.isX,
    spot: spot ?? this.spot,
    x: x.present ? x.value : this.x,
    y: y.present ? y.value : this.y,
    source: source ?? this.source,
    engine: engine.present ? engine.value : this.engine,
    createdAt: createdAt ?? this.createdAt,
  );
  Arrow copyWithCompanion(ArrowsCompanion data) {
    return Arrow(
      id: data.id.present ? data.id.value : this.id,
      endId: data.endId.present ? data.endId.value : this.endId,
      position: data.position.present ? data.position.value : this.position,
      value: data.value.present ? data.value.value : this.value,
      isX: data.isX.present ? data.isX.value : this.isX,
      spot: data.spot.present ? data.spot.value : this.spot,
      x: data.x.present ? data.x.value : this.x,
      y: data.y.present ? data.y.value : this.y,
      source: data.source.present ? data.source.value : this.source,
      engine: data.engine.present ? data.engine.value : this.engine,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Arrow(')
          ..write('id: $id, ')
          ..write('endId: $endId, ')
          ..write('position: $position, ')
          ..write('value: $value, ')
          ..write('isX: $isX, ')
          ..write('spot: $spot, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('source: $source, ')
          ..write('engine: $engine, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    endId,
    position,
    value,
    isX,
    spot,
    x,
    y,
    source,
    engine,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Arrow &&
          other.id == this.id &&
          other.endId == this.endId &&
          other.position == this.position &&
          other.value == this.value &&
          other.isX == this.isX &&
          other.spot == this.spot &&
          other.x == this.x &&
          other.y == this.y &&
          other.source == this.source &&
          other.engine == this.engine &&
          other.createdAt == this.createdAt);
}

class ArrowsCompanion extends UpdateCompanion<Arrow> {
  final Value<String> id;
  final Value<String> endId;
  final Value<int> position;
  final Value<int> value;
  final Value<bool> isX;
  final Value<int> spot;
  final Value<double?> x;
  final Value<double?> y;
  final Value<ArrowSource> source;
  final Value<String?> engine;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const ArrowsCompanion({
    this.id = const Value.absent(),
    this.endId = const Value.absent(),
    this.position = const Value.absent(),
    this.value = const Value.absent(),
    this.isX = const Value.absent(),
    this.spot = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    this.source = const Value.absent(),
    this.engine = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ArrowsCompanion.insert({
    required String id,
    required String endId,
    required int position,
    required int value,
    required bool isX,
    this.spot = const Value.absent(),
    this.x = const Value.absent(),
    this.y = const Value.absent(),
    required ArrowSource source,
    this.engine = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       endId = Value(endId),
       position = Value(position),
       value = Value(value),
       isX = Value(isX),
       source = Value(source),
       createdAt = Value(createdAt);
  static Insertable<Arrow> custom({
    Expression<String>? id,
    Expression<String>? endId,
    Expression<int>? position,
    Expression<int>? value,
    Expression<bool>? isX,
    Expression<int>? spot,
    Expression<double>? x,
    Expression<double>? y,
    Expression<String>? source,
    Expression<String>? engine,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (endId != null) 'end_id': endId,
      if (position != null) 'position': position,
      if (value != null) 'value': value,
      if (isX != null) 'is_x': isX,
      if (spot != null) 'spot': spot,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (source != null) 'source': source,
      if (engine != null) 'engine': engine,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ArrowsCompanion copyWith({
    Value<String>? id,
    Value<String>? endId,
    Value<int>? position,
    Value<int>? value,
    Value<bool>? isX,
    Value<int>? spot,
    Value<double?>? x,
    Value<double?>? y,
    Value<ArrowSource>? source,
    Value<String?>? engine,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return ArrowsCompanion(
      id: id ?? this.id,
      endId: endId ?? this.endId,
      position: position ?? this.position,
      value: value ?? this.value,
      isX: isX ?? this.isX,
      spot: spot ?? this.spot,
      x: x ?? this.x,
      y: y ?? this.y,
      source: source ?? this.source,
      engine: engine ?? this.engine,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (endId.present) {
      map['end_id'] = Variable<String>(endId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (value.present) {
      map['value'] = Variable<int>(value.value);
    }
    if (isX.present) {
      map['is_x'] = Variable<bool>(isX.value);
    }
    if (spot.present) {
      map['spot'] = Variable<int>(spot.value);
    }
    if (x.present) {
      map['x'] = Variable<double>(x.value);
    }
    if (y.present) {
      map['y'] = Variable<double>(y.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(
        $ArrowsTable.$convertersource.toSql(source.value),
      );
    }
    if (engine.present) {
      map['engine'] = Variable<String>(engine.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ArrowsCompanion(')
          ..write('id: $id, ')
          ..write('endId: $endId, ')
          ..write('position: $position, ')
          ..write('value: $value, ')
          ..write('isX: $isX, ')
          ..write('spot: $spot, ')
          ..write('x: $x, ')
          ..write('y: $y, ')
          ..write('source: $source, ')
          ..write('engine: $engine, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PhotosTable extends Photos with TableInfo<$PhotosTable, Photo> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PhotosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endIdMeta = const VerificationMeta('endId');
  @override
  late final GeneratedColumn<String> endId = GeneratedColumn<String>(
    'end_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentHashMeta = const VerificationMeta(
    'contentHash',
  );
  @override
  late final GeneratedColumn<String> contentHash = GeneratedColumn<String>(
    'content_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _capturedAtMeta = const VerificationMeta(
    'capturedAt',
  );
  @override
  late final GeneratedColumn<DateTime> capturedAt = GeneratedColumn<DateTime>(
    'captured_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    endId,
    contentHash,
    capturedAt,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<Photo> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('end_id')) {
      context.handle(
        _endIdMeta,
        endId.isAcceptableOrUnknown(data['end_id']!, _endIdMeta),
      );
    } else if (isInserting) {
      context.missing(_endIdMeta);
    }
    if (data.containsKey('content_hash')) {
      context.handle(
        _contentHashMeta,
        contentHash.isAcceptableOrUnknown(
          data['content_hash']!,
          _contentHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentHashMeta);
    }
    if (data.containsKey('captured_at')) {
      context.handle(
        _capturedAtMeta,
        capturedAt.isAcceptableOrUnknown(data['captured_at']!, _capturedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_capturedAtMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Photo map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Photo(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      endId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_id'],
      )!,
      contentHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_hash'],
      )!,
      capturedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}captured_at'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PhotosTable createAlias(String alias) {
    return $PhotosTable(attachedDatabase, alias);
  }
}

class Photo extends DataClass implements Insertable<Photo> {
  /// Composite id: `<endId>:<contentHash>`.
  final String id;
  final String endId;
  final String contentHash;
  final DateTime capturedAt;
  final DateTime createdAt;
  const Photo({
    required this.id,
    required this.endId,
    required this.contentHash,
    required this.capturedAt,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['end_id'] = Variable<String>(endId);
    map['content_hash'] = Variable<String>(contentHash);
    map['captured_at'] = Variable<DateTime>(capturedAt);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PhotosCompanion toCompanion(bool nullToAbsent) {
    return PhotosCompanion(
      id: Value(id),
      endId: Value(endId),
      contentHash: Value(contentHash),
      capturedAt: Value(capturedAt),
      createdAt: Value(createdAt),
    );
  }

  factory Photo.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Photo(
      id: serializer.fromJson<String>(json['id']),
      endId: serializer.fromJson<String>(json['endId']),
      contentHash: serializer.fromJson<String>(json['contentHash']),
      capturedAt: serializer.fromJson<DateTime>(json['capturedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'endId': serializer.toJson<String>(endId),
      'contentHash': serializer.toJson<String>(contentHash),
      'capturedAt': serializer.toJson<DateTime>(capturedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Photo copyWith({
    String? id,
    String? endId,
    String? contentHash,
    DateTime? capturedAt,
    DateTime? createdAt,
  }) => Photo(
    id: id ?? this.id,
    endId: endId ?? this.endId,
    contentHash: contentHash ?? this.contentHash,
    capturedAt: capturedAt ?? this.capturedAt,
    createdAt: createdAt ?? this.createdAt,
  );
  Photo copyWithCompanion(PhotosCompanion data) {
    return Photo(
      id: data.id.present ? data.id.value : this.id,
      endId: data.endId.present ? data.endId.value : this.endId,
      contentHash: data.contentHash.present
          ? data.contentHash.value
          : this.contentHash,
      capturedAt: data.capturedAt.present
          ? data.capturedAt.value
          : this.capturedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Photo(')
          ..write('id: $id, ')
          ..write('endId: $endId, ')
          ..write('contentHash: $contentHash, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, endId, contentHash, capturedAt, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Photo &&
          other.id == this.id &&
          other.endId == this.endId &&
          other.contentHash == this.contentHash &&
          other.capturedAt == this.capturedAt &&
          other.createdAt == this.createdAt);
}

class PhotosCompanion extends UpdateCompanion<Photo> {
  final Value<String> id;
  final Value<String> endId;
  final Value<String> contentHash;
  final Value<DateTime> capturedAt;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PhotosCompanion({
    this.id = const Value.absent(),
    this.endId = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.capturedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PhotosCompanion.insert({
    required String id,
    required String endId,
    required String contentHash,
    required DateTime capturedAt,
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       endId = Value(endId),
       contentHash = Value(contentHash),
       capturedAt = Value(capturedAt),
       createdAt = Value(createdAt);
  static Insertable<Photo> custom({
    Expression<String>? id,
    Expression<String>? endId,
    Expression<String>? contentHash,
    Expression<DateTime>? capturedAt,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (endId != null) 'end_id': endId,
      if (contentHash != null) 'content_hash': contentHash,
      if (capturedAt != null) 'captured_at': capturedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PhotosCompanion copyWith({
    Value<String>? id,
    Value<String>? endId,
    Value<String>? contentHash,
    Value<DateTime>? capturedAt,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PhotosCompanion(
      id: id ?? this.id,
      endId: endId ?? this.endId,
      contentHash: contentHash ?? this.contentHash,
      capturedAt: capturedAt ?? this.capturedAt,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (endId.present) {
      map['end_id'] = Variable<String>(endId.value);
    }
    if (contentHash.present) {
      map['content_hash'] = Variable<String>(contentHash.value);
    }
    if (capturedAt.present) {
      map['captured_at'] = Variable<DateTime>(capturedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PhotosCompanion(')
          ..write('id: $id, ')
          ..write('endId: $endId, ')
          ..write('contentHash: $contentHash, ')
          ..write('capturedAt: $capturedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionReflectionsTable extends SessionReflections
    with TableInfo<$SessionReflectionsTable, SessionReflectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionReflectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReflectionFeeling?, String>
  feeling =
      GeneratedColumn<String>(
        'feeling',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<ReflectionFeeling?>(
        $SessionReflectionsTable.$converterfeelingn,
      );
  @override
  late final GeneratedColumnWithTypeConverter<ReflectionFitness?, String>
  fitness =
      GeneratedColumn<String>(
        'fitness',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<ReflectionFitness?>(
        $SessionReflectionsTable.$converterfitnessn,
      );
  @override
  late final GeneratedColumnWithTypeConverter<ReflectionFocus?, String>
  mainFocus =
      GeneratedColumn<String>(
        'main_focus',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<ReflectionFocus?>(
        $SessionReflectionsTable.$convertermainFocusn,
      );
  static const VerificationMeta _focusDetailsMeta = const VerificationMeta(
    'focusDetails',
  );
  @override
  late final GeneratedColumn<String> focusDetails = GeneratedColumn<String>(
    'focus_details',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<ReflectionProgress?, String>
  progress =
      GeneratedColumn<String>(
        'progress',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<ReflectionProgress?>(
        $SessionReflectionsTable.$converterprogressn,
      );
  static const VerificationMeta _whatWentWellMeta = const VerificationMeta(
    'whatWentWell',
  );
  @override
  late final GeneratedColumn<String> whatWentWell = GeneratedColumn<String>(
    'what_went_well',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _whatCouldBeImprovedMeta =
      const VerificationMeta('whatCouldBeImproved');
  @override
  late final GeneratedColumn<String> whatCouldBeImproved =
      GeneratedColumn<String>(
        'what_could_be_improved',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _modifiedAtMeta = const VerificationMeta(
    'modifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedAt = GeneratedColumn<DateTime>(
    'modified_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sessionId,
    feeling,
    fitness,
    mainFocus,
    focusDetails,
    progress,
    whatWentWell,
    whatCouldBeImproved,
    notes,
    createdAt,
    modifiedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_reflections';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionReflectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('focus_details')) {
      context.handle(
        _focusDetailsMeta,
        focusDetails.isAcceptableOrUnknown(
          data['focus_details']!,
          _focusDetailsMeta,
        ),
      );
    }
    if (data.containsKey('what_went_well')) {
      context.handle(
        _whatWentWellMeta,
        whatWentWell.isAcceptableOrUnknown(
          data['what_went_well']!,
          _whatWentWellMeta,
        ),
      );
    }
    if (data.containsKey('what_could_be_improved')) {
      context.handle(
        _whatCouldBeImprovedMeta,
        whatCouldBeImproved.isAcceptableOrUnknown(
          data['what_could_be_improved']!,
          _whatCouldBeImprovedMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('modified_at')) {
      context.handle(
        _modifiedAtMeta,
        modifiedAt.isAcceptableOrUnknown(data['modified_at']!, _modifiedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_modifiedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sessionId};
  @override
  SessionReflectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionReflectionRow(
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      feeling: $SessionReflectionsTable.$converterfeelingn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}feeling'],
        ),
      ),
      fitness: $SessionReflectionsTable.$converterfitnessn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}fitness'],
        ),
      ),
      mainFocus: $SessionReflectionsTable.$convertermainFocusn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}main_focus'],
        ),
      ),
      focusDetails: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}focus_details'],
      ),
      progress: $SessionReflectionsTable.$converterprogressn.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}progress'],
        ),
      ),
      whatWentWell: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}what_went_well'],
      ),
      whatCouldBeImproved: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}what_could_be_improved'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      modifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_at'],
      )!,
    );
  }

  @override
  $SessionReflectionsTable createAlias(String alias) {
    return $SessionReflectionsTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<ReflectionFeeling, String, String>
  $converterfeeling = const EnumNameConverter<ReflectionFeeling>(
    ReflectionFeeling.values,
  );
  static JsonTypeConverter2<ReflectionFeeling?, String?, String?>
  $converterfeelingn = JsonTypeConverter2.asNullable($converterfeeling);
  static JsonTypeConverter2<ReflectionFitness, String, String>
  $converterfitness = const EnumNameConverter<ReflectionFitness>(
    ReflectionFitness.values,
  );
  static JsonTypeConverter2<ReflectionFitness?, String?, String?>
  $converterfitnessn = JsonTypeConverter2.asNullable($converterfitness);
  static JsonTypeConverter2<ReflectionFocus, String, String>
  $convertermainFocus = const EnumNameConverter<ReflectionFocus>(
    ReflectionFocus.values,
  );
  static JsonTypeConverter2<ReflectionFocus?, String?, String?>
  $convertermainFocusn = JsonTypeConverter2.asNullable($convertermainFocus);
  static JsonTypeConverter2<ReflectionProgress, String, String>
  $converterprogress = const EnumNameConverter<ReflectionProgress>(
    ReflectionProgress.values,
  );
  static JsonTypeConverter2<ReflectionProgress?, String?, String?>
  $converterprogressn = JsonTypeConverter2.asNullable($converterprogress);
}

class SessionReflectionRow extends DataClass
    implements Insertable<SessionReflectionRow> {
  final String sessionId;
  final ReflectionFeeling? feeling;
  final ReflectionFitness? fitness;
  final ReflectionFocus? mainFocus;
  final String? focusDetails;
  final ReflectionProgress? progress;
  final String? whatWentWell;
  final String? whatCouldBeImproved;
  final String? notes;
  final DateTime createdAt;
  final DateTime modifiedAt;
  const SessionReflectionRow({
    required this.sessionId,
    this.feeling,
    this.fitness,
    this.mainFocus,
    this.focusDetails,
    this.progress,
    this.whatWentWell,
    this.whatCouldBeImproved,
    this.notes,
    required this.createdAt,
    required this.modifiedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['session_id'] = Variable<String>(sessionId);
    if (!nullToAbsent || feeling != null) {
      map['feeling'] = Variable<String>(
        $SessionReflectionsTable.$converterfeelingn.toSql(feeling),
      );
    }
    if (!nullToAbsent || fitness != null) {
      map['fitness'] = Variable<String>(
        $SessionReflectionsTable.$converterfitnessn.toSql(fitness),
      );
    }
    if (!nullToAbsent || mainFocus != null) {
      map['main_focus'] = Variable<String>(
        $SessionReflectionsTable.$convertermainFocusn.toSql(mainFocus),
      );
    }
    if (!nullToAbsent || focusDetails != null) {
      map['focus_details'] = Variable<String>(focusDetails);
    }
    if (!nullToAbsent || progress != null) {
      map['progress'] = Variable<String>(
        $SessionReflectionsTable.$converterprogressn.toSql(progress),
      );
    }
    if (!nullToAbsent || whatWentWell != null) {
      map['what_went_well'] = Variable<String>(whatWentWell);
    }
    if (!nullToAbsent || whatCouldBeImproved != null) {
      map['what_could_be_improved'] = Variable<String>(whatCouldBeImproved);
    }
    if (!nullToAbsent || notes != null) {
      map['notes'] = Variable<String>(notes);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['modified_at'] = Variable<DateTime>(modifiedAt);
    return map;
  }

  SessionReflectionsCompanion toCompanion(bool nullToAbsent) {
    return SessionReflectionsCompanion(
      sessionId: Value(sessionId),
      feeling: feeling == null && nullToAbsent
          ? const Value.absent()
          : Value(feeling),
      fitness: fitness == null && nullToAbsent
          ? const Value.absent()
          : Value(fitness),
      mainFocus: mainFocus == null && nullToAbsent
          ? const Value.absent()
          : Value(mainFocus),
      focusDetails: focusDetails == null && nullToAbsent
          ? const Value.absent()
          : Value(focusDetails),
      progress: progress == null && nullToAbsent
          ? const Value.absent()
          : Value(progress),
      whatWentWell: whatWentWell == null && nullToAbsent
          ? const Value.absent()
          : Value(whatWentWell),
      whatCouldBeImproved: whatCouldBeImproved == null && nullToAbsent
          ? const Value.absent()
          : Value(whatCouldBeImproved),
      notes: notes == null && nullToAbsent
          ? const Value.absent()
          : Value(notes),
      createdAt: Value(createdAt),
      modifiedAt: Value(modifiedAt),
    );
  }

  factory SessionReflectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionReflectionRow(
      sessionId: serializer.fromJson<String>(json['sessionId']),
      feeling: $SessionReflectionsTable.$converterfeelingn.fromJson(
        serializer.fromJson<String?>(json['feeling']),
      ),
      fitness: $SessionReflectionsTable.$converterfitnessn.fromJson(
        serializer.fromJson<String?>(json['fitness']),
      ),
      mainFocus: $SessionReflectionsTable.$convertermainFocusn.fromJson(
        serializer.fromJson<String?>(json['mainFocus']),
      ),
      focusDetails: serializer.fromJson<String?>(json['focusDetails']),
      progress: $SessionReflectionsTable.$converterprogressn.fromJson(
        serializer.fromJson<String?>(json['progress']),
      ),
      whatWentWell: serializer.fromJson<String?>(json['whatWentWell']),
      whatCouldBeImproved: serializer.fromJson<String?>(
        json['whatCouldBeImproved'],
      ),
      notes: serializer.fromJson<String?>(json['notes']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      modifiedAt: serializer.fromJson<DateTime>(json['modifiedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sessionId': serializer.toJson<String>(sessionId),
      'feeling': serializer.toJson<String?>(
        $SessionReflectionsTable.$converterfeelingn.toJson(feeling),
      ),
      'fitness': serializer.toJson<String?>(
        $SessionReflectionsTable.$converterfitnessn.toJson(fitness),
      ),
      'mainFocus': serializer.toJson<String?>(
        $SessionReflectionsTable.$convertermainFocusn.toJson(mainFocus),
      ),
      'focusDetails': serializer.toJson<String?>(focusDetails),
      'progress': serializer.toJson<String?>(
        $SessionReflectionsTable.$converterprogressn.toJson(progress),
      ),
      'whatWentWell': serializer.toJson<String?>(whatWentWell),
      'whatCouldBeImproved': serializer.toJson<String?>(whatCouldBeImproved),
      'notes': serializer.toJson<String?>(notes),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'modifiedAt': serializer.toJson<DateTime>(modifiedAt),
    };
  }

  SessionReflectionRow copyWith({
    String? sessionId,
    Value<ReflectionFeeling?> feeling = const Value.absent(),
    Value<ReflectionFitness?> fitness = const Value.absent(),
    Value<ReflectionFocus?> mainFocus = const Value.absent(),
    Value<String?> focusDetails = const Value.absent(),
    Value<ReflectionProgress?> progress = const Value.absent(),
    Value<String?> whatWentWell = const Value.absent(),
    Value<String?> whatCouldBeImproved = const Value.absent(),
    Value<String?> notes = const Value.absent(),
    DateTime? createdAt,
    DateTime? modifiedAt,
  }) => SessionReflectionRow(
    sessionId: sessionId ?? this.sessionId,
    feeling: feeling.present ? feeling.value : this.feeling,
    fitness: fitness.present ? fitness.value : this.fitness,
    mainFocus: mainFocus.present ? mainFocus.value : this.mainFocus,
    focusDetails: focusDetails.present ? focusDetails.value : this.focusDetails,
    progress: progress.present ? progress.value : this.progress,
    whatWentWell: whatWentWell.present ? whatWentWell.value : this.whatWentWell,
    whatCouldBeImproved: whatCouldBeImproved.present
        ? whatCouldBeImproved.value
        : this.whatCouldBeImproved,
    notes: notes.present ? notes.value : this.notes,
    createdAt: createdAt ?? this.createdAt,
    modifiedAt: modifiedAt ?? this.modifiedAt,
  );
  SessionReflectionRow copyWithCompanion(SessionReflectionsCompanion data) {
    return SessionReflectionRow(
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      feeling: data.feeling.present ? data.feeling.value : this.feeling,
      fitness: data.fitness.present ? data.fitness.value : this.fitness,
      mainFocus: data.mainFocus.present ? data.mainFocus.value : this.mainFocus,
      focusDetails: data.focusDetails.present
          ? data.focusDetails.value
          : this.focusDetails,
      progress: data.progress.present ? data.progress.value : this.progress,
      whatWentWell: data.whatWentWell.present
          ? data.whatWentWell.value
          : this.whatWentWell,
      whatCouldBeImproved: data.whatCouldBeImproved.present
          ? data.whatCouldBeImproved.value
          : this.whatCouldBeImproved,
      notes: data.notes.present ? data.notes.value : this.notes,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      modifiedAt: data.modifiedAt.present
          ? data.modifiedAt.value
          : this.modifiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionReflectionRow(')
          ..write('sessionId: $sessionId, ')
          ..write('feeling: $feeling, ')
          ..write('fitness: $fitness, ')
          ..write('mainFocus: $mainFocus, ')
          ..write('focusDetails: $focusDetails, ')
          ..write('progress: $progress, ')
          ..write('whatWentWell: $whatWentWell, ')
          ..write('whatCouldBeImproved: $whatCouldBeImproved, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sessionId,
    feeling,
    fitness,
    mainFocus,
    focusDetails,
    progress,
    whatWentWell,
    whatCouldBeImproved,
    notes,
    createdAt,
    modifiedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionReflectionRow &&
          other.sessionId == this.sessionId &&
          other.feeling == this.feeling &&
          other.fitness == this.fitness &&
          other.mainFocus == this.mainFocus &&
          other.focusDetails == this.focusDetails &&
          other.progress == this.progress &&
          other.whatWentWell == this.whatWentWell &&
          other.whatCouldBeImproved == this.whatCouldBeImproved &&
          other.notes == this.notes &&
          other.createdAt == this.createdAt &&
          other.modifiedAt == this.modifiedAt);
}

class SessionReflectionsCompanion
    extends UpdateCompanion<SessionReflectionRow> {
  final Value<String> sessionId;
  final Value<ReflectionFeeling?> feeling;
  final Value<ReflectionFitness?> fitness;
  final Value<ReflectionFocus?> mainFocus;
  final Value<String?> focusDetails;
  final Value<ReflectionProgress?> progress;
  final Value<String?> whatWentWell;
  final Value<String?> whatCouldBeImproved;
  final Value<String?> notes;
  final Value<DateTime> createdAt;
  final Value<DateTime> modifiedAt;
  final Value<int> rowid;
  const SessionReflectionsCompanion({
    this.sessionId = const Value.absent(),
    this.feeling = const Value.absent(),
    this.fitness = const Value.absent(),
    this.mainFocus = const Value.absent(),
    this.focusDetails = const Value.absent(),
    this.progress = const Value.absent(),
    this.whatWentWell = const Value.absent(),
    this.whatCouldBeImproved = const Value.absent(),
    this.notes = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.modifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionReflectionsCompanion.insert({
    required String sessionId,
    this.feeling = const Value.absent(),
    this.fitness = const Value.absent(),
    this.mainFocus = const Value.absent(),
    this.focusDetails = const Value.absent(),
    this.progress = const Value.absent(),
    this.whatWentWell = const Value.absent(),
    this.whatCouldBeImproved = const Value.absent(),
    this.notes = const Value.absent(),
    required DateTime createdAt,
    required DateTime modifiedAt,
    this.rowid = const Value.absent(),
  }) : sessionId = Value(sessionId),
       createdAt = Value(createdAt),
       modifiedAt = Value(modifiedAt);
  static Insertable<SessionReflectionRow> custom({
    Expression<String>? sessionId,
    Expression<String>? feeling,
    Expression<String>? fitness,
    Expression<String>? mainFocus,
    Expression<String>? focusDetails,
    Expression<String>? progress,
    Expression<String>? whatWentWell,
    Expression<String>? whatCouldBeImproved,
    Expression<String>? notes,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? modifiedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sessionId != null) 'session_id': sessionId,
      if (feeling != null) 'feeling': feeling,
      if (fitness != null) 'fitness': fitness,
      if (mainFocus != null) 'main_focus': mainFocus,
      if (focusDetails != null) 'focus_details': focusDetails,
      if (progress != null) 'progress': progress,
      if (whatWentWell != null) 'what_went_well': whatWentWell,
      if (whatCouldBeImproved != null)
        'what_could_be_improved': whatCouldBeImproved,
      if (notes != null) 'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
      if (modifiedAt != null) 'modified_at': modifiedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionReflectionsCompanion copyWith({
    Value<String>? sessionId,
    Value<ReflectionFeeling?>? feeling,
    Value<ReflectionFitness?>? fitness,
    Value<ReflectionFocus?>? mainFocus,
    Value<String?>? focusDetails,
    Value<ReflectionProgress?>? progress,
    Value<String?>? whatWentWell,
    Value<String?>? whatCouldBeImproved,
    Value<String?>? notes,
    Value<DateTime>? createdAt,
    Value<DateTime>? modifiedAt,
    Value<int>? rowid,
  }) {
    return SessionReflectionsCompanion(
      sessionId: sessionId ?? this.sessionId,
      feeling: feeling ?? this.feeling,
      fitness: fitness ?? this.fitness,
      mainFocus: mainFocus ?? this.mainFocus,
      focusDetails: focusDetails ?? this.focusDetails,
      progress: progress ?? this.progress,
      whatWentWell: whatWentWell ?? this.whatWentWell,
      whatCouldBeImproved: whatCouldBeImproved ?? this.whatCouldBeImproved,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      modifiedAt: modifiedAt ?? this.modifiedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (feeling.present) {
      map['feeling'] = Variable<String>(
        $SessionReflectionsTable.$converterfeelingn.toSql(feeling.value),
      );
    }
    if (fitness.present) {
      map['fitness'] = Variable<String>(
        $SessionReflectionsTable.$converterfitnessn.toSql(fitness.value),
      );
    }
    if (mainFocus.present) {
      map['main_focus'] = Variable<String>(
        $SessionReflectionsTable.$convertermainFocusn.toSql(mainFocus.value),
      );
    }
    if (focusDetails.present) {
      map['focus_details'] = Variable<String>(focusDetails.value);
    }
    if (progress.present) {
      map['progress'] = Variable<String>(
        $SessionReflectionsTable.$converterprogressn.toSql(progress.value),
      );
    }
    if (whatWentWell.present) {
      map['what_went_well'] = Variable<String>(whatWentWell.value);
    }
    if (whatCouldBeImproved.present) {
      map['what_could_be_improved'] = Variable<String>(
        whatCouldBeImproved.value,
      );
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (modifiedAt.present) {
      map['modified_at'] = Variable<DateTime>(modifiedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionReflectionsCompanion(')
          ..write('sessionId: $sessionId, ')
          ..write('feeling: $feeling, ')
          ..write('fitness: $fitness, ')
          ..write('mainFocus: $mainFocus, ')
          ..write('focusDetails: $focusDetails, ')
          ..write('progress: $progress, ')
          ..write('whatWentWell: $whatWentWell, ')
          ..write('whatCouldBeImproved: $whatCouldBeImproved, ')
          ..write('notes: $notes, ')
          ..write('createdAt: $createdAt, ')
          ..write('modifiedAt: $modifiedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $EquipmentProfilesTable equipmentProfiles =
      $EquipmentProfilesTable(this);
  late final $SessionsTable sessions = $SessionsTable(this);
  late final $EndsTable ends = $EndsTable(this);
  late final $ArrowsTable arrows = $ArrowsTable(this);
  late final $PhotosTable photos = $PhotosTable(this);
  late final $SessionReflectionsTable sessionReflections =
      $SessionReflectionsTable(this);
  late final Index endsSessionId = Index(
    'ends_session_id',
    'CREATE INDEX ends_session_id ON ends (session_id)',
  );
  late final Index arrowsEndId = Index(
    'arrows_end_id',
    'CREATE INDEX arrows_end_id ON arrows (end_id)',
  );
  late final Index photosEndId = Index(
    'photos_end_id',
    'CREATE INDEX photos_end_id ON photos (end_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    equipmentProfiles,
    sessions,
    ends,
    arrows,
    photos,
    sessionReflections,
    endsSessionId,
    arrowsEndId,
    photosEndId,
  ];
}

typedef $$EquipmentProfilesTableCreateCompanionBuilder =
    EquipmentProfilesCompanion Function({
      required String id,
      required String name,
      required EquipmentType type,
      Value<String?> specs,
      required DateTime createdAt,
      required DateTime modifiedAt,
      Value<bool> archived,
      Value<int> rowid,
    });
typedef $$EquipmentProfilesTableUpdateCompanionBuilder =
    EquipmentProfilesCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<EquipmentType> type,
      Value<String?> specs,
      Value<DateTime> createdAt,
      Value<DateTime> modifiedAt,
      Value<bool> archived,
      Value<int> rowid,
    });

class $$EquipmentProfilesTableFilterComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<EquipmentType, EquipmentType, String>
  get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get specs => $composableBuilder(
    column: $table.specs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EquipmentProfilesTableOrderingComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get specs => $composableBuilder(
    column: $table.specs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get archived => $composableBuilder(
    column: $table.archived,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EquipmentProfilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EquipmentProfilesTable> {
  $$EquipmentProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumnWithTypeConverter<EquipmentType, String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get specs =>
      $composableBuilder(column: $table.specs, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get archived =>
      $composableBuilder(column: $table.archived, builder: (column) => column);
}

class $$EquipmentProfilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EquipmentProfilesTable,
          EquipmentProfileRow,
          $$EquipmentProfilesTableFilterComposer,
          $$EquipmentProfilesTableOrderingComposer,
          $$EquipmentProfilesTableAnnotationComposer,
          $$EquipmentProfilesTableCreateCompanionBuilder,
          $$EquipmentProfilesTableUpdateCompanionBuilder,
          (
            EquipmentProfileRow,
            BaseReferences<
              _$AppDatabase,
              $EquipmentProfilesTable,
              EquipmentProfileRow
            >,
          ),
          EquipmentProfileRow,
          PrefetchHooks Function()
        > {
  $$EquipmentProfilesTableTableManager(
    _$AppDatabase db,
    $EquipmentProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EquipmentProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EquipmentProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EquipmentProfilesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<EquipmentType> type = const Value.absent(),
                Value<String?> specs = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> modifiedAt = const Value.absent(),
                Value<bool> archived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EquipmentProfilesCompanion(
                id: id,
                name: name,
                type: type,
                specs: specs,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                archived: archived,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required EquipmentType type,
                Value<String?> specs = const Value.absent(),
                required DateTime createdAt,
                required DateTime modifiedAt,
                Value<bool> archived = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EquipmentProfilesCompanion.insert(
                id: id,
                name: name,
                type: type,
                specs: specs,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                archived: archived,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EquipmentProfilesTable, EquipmentProfileRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $EquipmentProfilesTable,
                    EquipmentProfileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EquipmentProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EquipmentProfilesTable,
      EquipmentProfileRow,
      $$EquipmentProfilesTableFilterComposer,
      $$EquipmentProfilesTableOrderingComposer,
      $$EquipmentProfilesTableAnnotationComposer,
      $$EquipmentProfilesTableCreateCompanionBuilder,
      $$EquipmentProfilesTableUpdateCompanionBuilder,
      (
        EquipmentProfileRow,
        BaseReferences<
          _$AppDatabase,
          $EquipmentProfilesTable,
          EquipmentProfileRow
        >,
      ),
      EquipmentProfileRow,
      PrefetchHooks Function()
    >;
typedef $$SessionsTableCreateCompanionBuilder = SessionsCompanion Function({
  required String id,
  Value<String?> roundId,
  Value<double?> distanceM,
  Value<String?> faceId,
  Value<int?> freeArrowsPerEnd,
  Value<int> practiceEndsTotal,
  Value<int> practiceArrowsPerEnd,
  Value<bool> scoringStarted,
  Value<bool> faceChangedAfterPractice,
  Value<int?> newFaceFromEnd,
  Value<bool> lineBreaker,
  Value<bool?> xRing,
  Value<bool> autoBeginScoring,
  Value<bool> ended,
  Value<String?> equipmentId,
  required DateTime date,
  required DateTime createdAt,
  required DateTime modifiedAt,
  Value<int> rowid,
});
typedef $$SessionsTableUpdateCompanionBuilder = SessionsCompanion Function({
  Value<String> id,
  Value<String?> roundId,
  Value<double?> distanceM,
  Value<String?> faceId,
  Value<int?> freeArrowsPerEnd,
  Value<int> practiceEndsTotal,
  Value<int> practiceArrowsPerEnd,
  Value<bool> scoringStarted,
  Value<bool> faceChangedAfterPractice,
  Value<int?> newFaceFromEnd,
  Value<bool> lineBreaker,
  Value<bool?> xRing,
  Value<bool> autoBeginScoring,
  Value<bool> ended,
  Value<String?> equipmentId,
  Value<DateTime> date,
  Value<DateTime> createdAt,
  Value<DateTime> modifiedAt,
  Value<int> rowid,
});

class $$SessionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get roundId => $composableBuilder(
    column: $table.roundId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get faceId => $composableBuilder(
    column: $table.faceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get freeArrowsPerEnd => $composableBuilder(
    column: $table.freeArrowsPerEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get practiceEndsTotal => $composableBuilder(
    column: $table.practiceEndsTotal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get practiceArrowsPerEnd => $composableBuilder(
    column: $table.practiceArrowsPerEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get scoringStarted => $composableBuilder(
    column: $table.scoringStarted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get faceChangedAfterPractice => $composableBuilder(
    column: $table.faceChangedAfterPractice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get newFaceFromEnd => $composableBuilder(
    column: $table.newFaceFromEnd,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get lineBreaker => $composableBuilder(
    column: $table.lineBreaker,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get xRing => $composableBuilder(
    column: $table.xRing,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get autoBeginScoring => $composableBuilder(
    column: $table.autoBeginScoring,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ended => $composableBuilder(
    column: $table.ended,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get equipmentId => $composableBuilder(
    column: $table.equipmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get roundId => $composableBuilder(
    column: $table.roundId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get distanceM => $composableBuilder(
    column: $table.distanceM,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get faceId => $composableBuilder(
    column: $table.faceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get freeArrowsPerEnd => $composableBuilder(
    column: $table.freeArrowsPerEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get practiceEndsTotal => $composableBuilder(
    column: $table.practiceEndsTotal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get practiceArrowsPerEnd => $composableBuilder(
    column: $table.practiceArrowsPerEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get scoringStarted => $composableBuilder(
    column: $table.scoringStarted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get faceChangedAfterPractice => $composableBuilder(
    column: $table.faceChangedAfterPractice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get newFaceFromEnd => $composableBuilder(
    column: $table.newFaceFromEnd,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get lineBreaker => $composableBuilder(
    column: $table.lineBreaker,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get xRing => $composableBuilder(
    column: $table.xRing,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get autoBeginScoring => $composableBuilder(
    column: $table.autoBeginScoring,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ended => $composableBuilder(
    column: $table.ended,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get equipmentId => $composableBuilder(
    column: $table.equipmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get date => $composableBuilder(
    column: $table.date,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionsTable> {
  $$SessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get roundId =>
      $composableBuilder(column: $table.roundId, builder: (column) => column);

  GeneratedColumn<double> get distanceM =>
      $composableBuilder(column: $table.distanceM, builder: (column) => column);

  GeneratedColumn<String> get faceId =>
      $composableBuilder(column: $table.faceId, builder: (column) => column);

  GeneratedColumn<int> get freeArrowsPerEnd => $composableBuilder(
    column: $table.freeArrowsPerEnd,
    builder: (column) => column,
  );

  GeneratedColumn<int> get practiceEndsTotal => $composableBuilder(
    column: $table.practiceEndsTotal,
    builder: (column) => column,
  );

  GeneratedColumn<int> get practiceArrowsPerEnd => $composableBuilder(
    column: $table.practiceArrowsPerEnd,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get scoringStarted => $composableBuilder(
    column: $table.scoringStarted,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get faceChangedAfterPractice => $composableBuilder(
    column: $table.faceChangedAfterPractice,
    builder: (column) => column,
  );

  GeneratedColumn<int> get newFaceFromEnd => $composableBuilder(
    column: $table.newFaceFromEnd,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get lineBreaker => $composableBuilder(
    column: $table.lineBreaker,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get xRing =>
      $composableBuilder(column: $table.xRing, builder: (column) => column);

  GeneratedColumn<bool> get autoBeginScoring => $composableBuilder(
    column: $table.autoBeginScoring,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get ended =>
      $composableBuilder(column: $table.ended, builder: (column) => column);

  GeneratedColumn<String> get equipmentId => $composableBuilder(
    column: $table.equipmentId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => column,
  );
}

class $$SessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionsTable,
          Session,
          $$SessionsTableFilterComposer,
          $$SessionsTableOrderingComposer,
          $$SessionsTableAnnotationComposer,
          $$SessionsTableCreateCompanionBuilder,
          $$SessionsTableUpdateCompanionBuilder,
          (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
          Session,
          PrefetchHooks Function()
        > {
  $$SessionsTableTableManager(_$AppDatabase db, $SessionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> roundId = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<String?> faceId = const Value.absent(),
                Value<int?> freeArrowsPerEnd = const Value.absent(),
                Value<int> practiceEndsTotal = const Value.absent(),
                Value<int> practiceArrowsPerEnd = const Value.absent(),
                Value<bool> scoringStarted = const Value.absent(),
                Value<bool> faceChangedAfterPractice = const Value.absent(),
                Value<int?> newFaceFromEnd = const Value.absent(),
                Value<bool> lineBreaker = const Value.absent(),
                Value<bool?> xRing = const Value.absent(),
                Value<bool> autoBeginScoring = const Value.absent(),
                Value<bool> ended = const Value.absent(),
                Value<String?> equipmentId = const Value.absent(),
                Value<DateTime> date = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> modifiedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion(
                id: id,
                roundId: roundId,
                distanceM: distanceM,
                faceId: faceId,
                freeArrowsPerEnd: freeArrowsPerEnd,
                practiceEndsTotal: practiceEndsTotal,
                practiceArrowsPerEnd: practiceArrowsPerEnd,
                scoringStarted: scoringStarted,
                faceChangedAfterPractice: faceChangedAfterPractice,
                newFaceFromEnd: newFaceFromEnd,
                lineBreaker: lineBreaker,
                xRing: xRing,
                autoBeginScoring: autoBeginScoring,
                ended: ended,
                equipmentId: equipmentId,
                date: date,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> roundId = const Value.absent(),
                Value<double?> distanceM = const Value.absent(),
                Value<String?> faceId = const Value.absent(),
                Value<int?> freeArrowsPerEnd = const Value.absent(),
                Value<int> practiceEndsTotal = const Value.absent(),
                Value<int> practiceArrowsPerEnd = const Value.absent(),
                Value<bool> scoringStarted = const Value.absent(),
                Value<bool> faceChangedAfterPractice = const Value.absent(),
                Value<int?> newFaceFromEnd = const Value.absent(),
                Value<bool> lineBreaker = const Value.absent(),
                Value<bool?> xRing = const Value.absent(),
                Value<bool> autoBeginScoring = const Value.absent(),
                Value<bool> ended = const Value.absent(),
                Value<String?> equipmentId = const Value.absent(),
                required DateTime date,
                required DateTime createdAt,
                required DateTime modifiedAt,
                Value<int> rowid = const Value.absent(),
              }) => SessionsCompanion.insert(
                id: id,
                roundId: roundId,
                distanceM: distanceM,
                faceId: faceId,
                freeArrowsPerEnd: freeArrowsPerEnd,
                practiceEndsTotal: practiceEndsTotal,
                practiceArrowsPerEnd: practiceArrowsPerEnd,
                scoringStarted: scoringStarted,
                faceChangedAfterPractice: faceChangedAfterPractice,
                newFaceFromEnd: newFaceFromEnd,
                lineBreaker: lineBreaker,
                xRing: xRing,
                autoBeginScoring: autoBeginScoring,
                ended: ended,
                equipmentId: equipmentId,
                date: date,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionsTable, Session>(table),
                  BaseReferences<_$AppDatabase, $SessionsTable, Session>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionsTable,
      Session,
      $$SessionsTableFilterComposer,
      $$SessionsTableOrderingComposer,
      $$SessionsTableAnnotationComposer,
      $$SessionsTableCreateCompanionBuilder,
      $$SessionsTableUpdateCompanionBuilder,
      (Session, BaseReferences<_$AppDatabase, $SessionsTable, Session>),
      Session,
      PrefetchHooks Function()
    >;
typedef $$EndsTableCreateCompanionBuilder = EndsCompanion Function({
  required String id,
  required String sessionId,
  required int index,
  required bool isPractice,
  Value<bool> isNewFace,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$EndsTableUpdateCompanionBuilder = EndsCompanion Function({
  Value<String> id,
  Value<String> sessionId,
  Value<int> index,
  Value<bool> isPractice,
  Value<bool> isNewFace,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$EndsTableFilterComposer extends Composer<_$AppDatabase, $EndsTable> {
  $$EndsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPractice => $composableBuilder(
    column: $table.isPractice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isNewFace => $composableBuilder(
    column: $table.isNewFace,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EndsTableOrderingComposer extends Composer<_$AppDatabase, $EndsTable> {
  $$EndsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPractice => $composableBuilder(
    column: $table.isPractice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isNewFace => $composableBuilder(
    column: $table.isNewFace,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EndsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EndsTable> {
  $$EndsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<bool> get isPractice => $composableBuilder(
    column: $table.isPractice,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isNewFace =>
      $composableBuilder(column: $table.isNewFace, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$EndsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EndsTable,
          End,
          $$EndsTableFilterComposer,
          $$EndsTableOrderingComposer,
          $$EndsTableAnnotationComposer,
          $$EndsTableCreateCompanionBuilder,
          $$EndsTableUpdateCompanionBuilder,
          (End, BaseReferences<_$AppDatabase, $EndsTable, End>),
          End,
          PrefetchHooks Function()
        > {
  $$EndsTableTableManager(_$AppDatabase db, $EndsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EndsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EndsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EndsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<int> index = const Value.absent(),
                Value<bool> isPractice = const Value.absent(),
                Value<bool> isNewFace = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EndsCompanion(
                id: id,
                sessionId: sessionId,
                index: index,
                isPractice: isPractice,
                isNewFace: isNewFace,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sessionId,
                required int index,
                required bool isPractice,
                Value<bool> isNewFace = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => EndsCompanion.insert(
                id: id,
                sessionId: sessionId,
                index: index,
                isPractice: isPractice,
                isNewFace: isNewFace,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EndsTable, End>(table),
                  BaseReferences<_$AppDatabase, $EndsTable, End>(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EndsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EndsTable,
      End,
      $$EndsTableFilterComposer,
      $$EndsTableOrderingComposer,
      $$EndsTableAnnotationComposer,
      $$EndsTableCreateCompanionBuilder,
      $$EndsTableUpdateCompanionBuilder,
      (End, BaseReferences<_$AppDatabase, $EndsTable, End>),
      End,
      PrefetchHooks Function()
    >;
typedef $$ArrowsTableCreateCompanionBuilder = ArrowsCompanion Function({
  required String id,
  required String endId,
  required int position,
  required int value,
  required bool isX,
  Value<int> spot,
  Value<double?> x,
  Value<double?> y,
  required ArrowSource source,
  Value<String?> engine,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$ArrowsTableUpdateCompanionBuilder = ArrowsCompanion Function({
  Value<String> id,
  Value<String> endId,
  Value<int> position,
  Value<int> value,
  Value<bool> isX,
  Value<int> spot,
  Value<double?> x,
  Value<double?> y,
  Value<ArrowSource> source,
  Value<String?> engine,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$ArrowsTableFilterComposer
    extends Composer<_$AppDatabase, $ArrowsTable> {
  $$ArrowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endId => $composableBuilder(
    column: $table.endId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isX => $composableBuilder(
    column: $table.isX,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get spot => $composableBuilder(
    column: $table.spot,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ArrowSource, ArrowSource, String> get source =>
      $composableBuilder(
        column: $table.source,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get engine => $composableBuilder(
    column: $table.engine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ArrowsTableOrderingComposer
    extends Composer<_$AppDatabase, $ArrowsTable> {
  $$ArrowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endId => $composableBuilder(
    column: $table.endId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isX => $composableBuilder(
    column: $table.isX,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get spot => $composableBuilder(
    column: $table.spot,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get x => $composableBuilder(
    column: $table.x,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get y => $composableBuilder(
    column: $table.y,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get engine => $composableBuilder(
    column: $table.engine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ArrowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ArrowsTable> {
  $$ArrowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get endId =>
      $composableBuilder(column: $table.endId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<bool> get isX =>
      $composableBuilder(column: $table.isX, builder: (column) => column);

  GeneratedColumn<int> get spot =>
      $composableBuilder(column: $table.spot, builder: (column) => column);

  GeneratedColumn<double> get x =>
      $composableBuilder(column: $table.x, builder: (column) => column);

  GeneratedColumn<double> get y =>
      $composableBuilder(column: $table.y, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ArrowSource, String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get engine =>
      $composableBuilder(column: $table.engine, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ArrowsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ArrowsTable,
          Arrow,
          $$ArrowsTableFilterComposer,
          $$ArrowsTableOrderingComposer,
          $$ArrowsTableAnnotationComposer,
          $$ArrowsTableCreateCompanionBuilder,
          $$ArrowsTableUpdateCompanionBuilder,
          (Arrow, BaseReferences<_$AppDatabase, $ArrowsTable, Arrow>),
          Arrow,
          PrefetchHooks Function()
        > {
  $$ArrowsTableTableManager(_$AppDatabase db, $ArrowsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ArrowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ArrowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ArrowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> endId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> value = const Value.absent(),
                Value<bool> isX = const Value.absent(),
                Value<int> spot = const Value.absent(),
                Value<double?> x = const Value.absent(),
                Value<double?> y = const Value.absent(),
                Value<ArrowSource> source = const Value.absent(),
                Value<String?> engine = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArrowsCompanion(
                id: id,
                endId: endId,
                position: position,
                value: value,
                isX: isX,
                spot: spot,
                x: x,
                y: y,
                source: source,
                engine: engine,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String endId,
                required int position,
                required int value,
                required bool isX,
                Value<int> spot = const Value.absent(),
                Value<double?> x = const Value.absent(),
                Value<double?> y = const Value.absent(),
                required ArrowSource source,
                Value<String?> engine = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ArrowsCompanion.insert(
                id: id,
                endId: endId,
                position: position,
                value: value,
                isX: isX,
                spot: spot,
                x: x,
                y: y,
                source: source,
                engine: engine,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ArrowsTable, Arrow>(table),
                  BaseReferences<_$AppDatabase, $ArrowsTable, Arrow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ArrowsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ArrowsTable,
      Arrow,
      $$ArrowsTableFilterComposer,
      $$ArrowsTableOrderingComposer,
      $$ArrowsTableAnnotationComposer,
      $$ArrowsTableCreateCompanionBuilder,
      $$ArrowsTableUpdateCompanionBuilder,
      (Arrow, BaseReferences<_$AppDatabase, $ArrowsTable, Arrow>),
      Arrow,
      PrefetchHooks Function()
    >;
typedef $$PhotosTableCreateCompanionBuilder = PhotosCompanion Function({
  required String id,
  required String endId,
  required String contentHash,
  required DateTime capturedAt,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$PhotosTableUpdateCompanionBuilder = PhotosCompanion Function({
  Value<String> id,
  Value<String> endId,
  Value<String> contentHash,
  Value<DateTime> capturedAt,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$PhotosTableFilterComposer
    extends Composer<_$AppDatabase, $PhotosTable> {
  $$PhotosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endId => $composableBuilder(
    column: $table.endId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PhotosTableOrderingComposer
    extends Composer<_$AppDatabase, $PhotosTable> {
  $$PhotosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endId => $composableBuilder(
    column: $table.endId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PhotosTableAnnotationComposer
    extends Composer<_$AppDatabase, $PhotosTable> {
  $$PhotosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get endId =>
      $composableBuilder(column: $table.endId, builder: (column) => column);

  GeneratedColumn<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get capturedAt => $composableBuilder(
    column: $table.capturedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PhotosTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PhotosTable,
          Photo,
          $$PhotosTableFilterComposer,
          $$PhotosTableOrderingComposer,
          $$PhotosTableAnnotationComposer,
          $$PhotosTableCreateCompanionBuilder,
          $$PhotosTableUpdateCompanionBuilder,
          (Photo, BaseReferences<_$AppDatabase, $PhotosTable, Photo>),
          Photo,
          PrefetchHooks Function()
        > {
  $$PhotosTableTableManager(_$AppDatabase db, $PhotosTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PhotosTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> endId = const Value.absent(),
                Value<String> contentHash = const Value.absent(),
                Value<DateTime> capturedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PhotosCompanion(
                id: id,
                endId: endId,
                contentHash: contentHash,
                capturedAt: capturedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String endId,
                required String contentHash,
                required DateTime capturedAt,
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PhotosCompanion.insert(
                id: id,
                endId: endId,
                contentHash: contentHash,
                capturedAt: capturedAt,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PhotosTable, Photo>(table),
                  BaseReferences<_$AppDatabase, $PhotosTable, Photo>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PhotosTable,
      Photo,
      $$PhotosTableFilterComposer,
      $$PhotosTableOrderingComposer,
      $$PhotosTableAnnotationComposer,
      $$PhotosTableCreateCompanionBuilder,
      $$PhotosTableUpdateCompanionBuilder,
      (Photo, BaseReferences<_$AppDatabase, $PhotosTable, Photo>),
      Photo,
      PrefetchHooks Function()
    >;
typedef $$SessionReflectionsTableCreateCompanionBuilder =
    SessionReflectionsCompanion Function({
      required String sessionId,
      Value<ReflectionFeeling?> feeling,
      Value<ReflectionFitness?> fitness,
      Value<ReflectionFocus?> mainFocus,
      Value<String?> focusDetails,
      Value<ReflectionProgress?> progress,
      Value<String?> whatWentWell,
      Value<String?> whatCouldBeImproved,
      Value<String?> notes,
      required DateTime createdAt,
      required DateTime modifiedAt,
      Value<int> rowid,
    });
typedef $$SessionReflectionsTableUpdateCompanionBuilder =
    SessionReflectionsCompanion Function({
      Value<String> sessionId,
      Value<ReflectionFeeling?> feeling,
      Value<ReflectionFitness?> fitness,
      Value<ReflectionFocus?> mainFocus,
      Value<String?> focusDetails,
      Value<ReflectionProgress?> progress,
      Value<String?> whatWentWell,
      Value<String?> whatCouldBeImproved,
      Value<String?> notes,
      Value<DateTime> createdAt,
      Value<DateTime> modifiedAt,
      Value<int> rowid,
    });

class $$SessionReflectionsTableFilterComposer
    extends Composer<_$AppDatabase, $SessionReflectionsTable> {
  $$SessionReflectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<ReflectionFeeling?, ReflectionFeeling, String>
  get feeling => $composableBuilder(
    column: $table.feeling,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<ReflectionFitness?, ReflectionFitness, String>
  get fitness => $composableBuilder(
    column: $table.fitness,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnWithTypeConverterFilters<ReflectionFocus?, ReflectionFocus, String>
  get mainFocus => $composableBuilder(
    column: $table.mainFocus,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get focusDetails => $composableBuilder(
    column: $table.focusDetails,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<
    ReflectionProgress?,
    ReflectionProgress,
    String
  >
  get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<String> get whatWentWell => $composableBuilder(
    column: $table.whatWentWell,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get whatCouldBeImproved => $composableBuilder(
    column: $table.whatCouldBeImproved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionReflectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionReflectionsTable> {
  $$SessionReflectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get feeling => $composableBuilder(
    column: $table.feeling,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fitness => $composableBuilder(
    column: $table.fitness,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mainFocus => $composableBuilder(
    column: $table.mainFocus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get focusDetails => $composableBuilder(
    column: $table.focusDetails,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get progress => $composableBuilder(
    column: $table.progress,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get whatWentWell => $composableBuilder(
    column: $table.whatWentWell,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get whatCouldBeImproved => $composableBuilder(
    column: $table.whatCouldBeImproved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionReflectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionReflectionsTable> {
  $$SessionReflectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ReflectionFeeling?, String> get feeling =>
      $composableBuilder(column: $table.feeling, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ReflectionFitness?, String> get fitness =>
      $composableBuilder(column: $table.fitness, builder: (column) => column);

  GeneratedColumnWithTypeConverter<ReflectionFocus?, String> get mainFocus =>
      $composableBuilder(column: $table.mainFocus, builder: (column) => column);

  GeneratedColumn<String> get focusDetails => $composableBuilder(
    column: $table.focusDetails,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<ReflectionProgress?, String> get progress =>
      $composableBuilder(column: $table.progress, builder: (column) => column);

  GeneratedColumn<String> get whatWentWell => $composableBuilder(
    column: $table.whatWentWell,
    builder: (column) => column,
  );

  GeneratedColumn<String> get whatCouldBeImproved => $composableBuilder(
    column: $table.whatCouldBeImproved,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedAt => $composableBuilder(
    column: $table.modifiedAt,
    builder: (column) => column,
  );
}

class $$SessionReflectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionReflectionsTable,
          SessionReflectionRow,
          $$SessionReflectionsTableFilterComposer,
          $$SessionReflectionsTableOrderingComposer,
          $$SessionReflectionsTableAnnotationComposer,
          $$SessionReflectionsTableCreateCompanionBuilder,
          $$SessionReflectionsTableUpdateCompanionBuilder,
          (
            SessionReflectionRow,
            BaseReferences<
              _$AppDatabase,
              $SessionReflectionsTable,
              SessionReflectionRow
            >,
          ),
          SessionReflectionRow,
          PrefetchHooks Function()
        > {
  $$SessionReflectionsTableTableManager(
    _$AppDatabase db,
    $SessionReflectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionReflectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionReflectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionReflectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sessionId = const Value.absent(),
                Value<ReflectionFeeling?> feeling = const Value.absent(),
                Value<ReflectionFitness?> fitness = const Value.absent(),
                Value<ReflectionFocus?> mainFocus = const Value.absent(),
                Value<String?> focusDetails = const Value.absent(),
                Value<ReflectionProgress?> progress = const Value.absent(),
                Value<String?> whatWentWell = const Value.absent(),
                Value<String?> whatCouldBeImproved = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> modifiedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionReflectionsCompanion(
                sessionId: sessionId,
                feeling: feeling,
                fitness: fitness,
                mainFocus: mainFocus,
                focusDetails: focusDetails,
                progress: progress,
                whatWentWell: whatWentWell,
                whatCouldBeImproved: whatCouldBeImproved,
                notes: notes,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sessionId,
                Value<ReflectionFeeling?> feeling = const Value.absent(),
                Value<ReflectionFitness?> fitness = const Value.absent(),
                Value<ReflectionFocus?> mainFocus = const Value.absent(),
                Value<String?> focusDetails = const Value.absent(),
                Value<ReflectionProgress?> progress = const Value.absent(),
                Value<String?> whatWentWell = const Value.absent(),
                Value<String?> whatCouldBeImproved = const Value.absent(),
                Value<String?> notes = const Value.absent(),
                required DateTime createdAt,
                required DateTime modifiedAt,
                Value<int> rowid = const Value.absent(),
              }) => SessionReflectionsCompanion.insert(
                sessionId: sessionId,
                feeling: feeling,
                fitness: fitness,
                mainFocus: mainFocus,
                focusDetails: focusDetails,
                progress: progress,
                whatWentWell: whatWentWell,
                whatCouldBeImproved: whatCouldBeImproved,
                notes: notes,
                createdAt: createdAt,
                modifiedAt: modifiedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SessionReflectionsTable, SessionReflectionRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $SessionReflectionsTable,
                    SessionReflectionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionReflectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionReflectionsTable,
      SessionReflectionRow,
      $$SessionReflectionsTableFilterComposer,
      $$SessionReflectionsTableOrderingComposer,
      $$SessionReflectionsTableAnnotationComposer,
      $$SessionReflectionsTableCreateCompanionBuilder,
      $$SessionReflectionsTableUpdateCompanionBuilder,
      (
        SessionReflectionRow,
        BaseReferences<
          _$AppDatabase,
          $SessionReflectionsTable,
          SessionReflectionRow
        >,
      ),
      SessionReflectionRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$EquipmentProfilesTableTableManager get equipmentProfiles =>
      $$EquipmentProfilesTableTableManager(_db, _db.equipmentProfiles);
  $$SessionsTableTableManager get sessions =>
      $$SessionsTableTableManager(_db, _db.sessions);
  $$EndsTableTableManager get ends => $$EndsTableTableManager(_db, _db.ends);
  $$ArrowsTableTableManager get arrows =>
      $$ArrowsTableTableManager(_db, _db.arrows);
  $$PhotosTableTableManager get photos =>
      $$PhotosTableTableManager(_db, _db.photos);
  $$SessionReflectionsTableTableManager get sessionReflections =>
      $$SessionReflectionsTableTableManager(_db, _db.sessionReflections);
}
