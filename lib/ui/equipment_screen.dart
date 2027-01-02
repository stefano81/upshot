import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../domain/equipment.dart';
import '../domain/equipment_specs.dart';
import '../domain/equipment_vocabulary.dart';
import '../l10n/app_localizations.dart';
import 'assisted_text_field.dart';
import 'equipment_icon.dart';
import 'equipment_type_label.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'system_insets.dart';
import 'units.dart';

/// Every equipment profile, archived included — the manager's list.
final allEquipmentProvider = StreamProvider<List<EquipmentProfile>>(
  (ref) => ref.watch(repositoryProvider).watchAllEquipment(),
);

/// The equipment library (#8): every profile with create, edit,
/// duplicate, archive and delete actions. Archived profiles leave
/// the session-creation dropdown but stay listed here; deleting
/// (#94) removes a profile for good, unlinking the sessions that
/// used it — their scores and dates stay.
class EquipmentScreen extends ConsumerStatefulWidget {
  const EquipmentScreen({super.key});

  @override
  ConsumerState<EquipmentScreen> createState() => _EquipmentScreenState();
}

class _EquipmentScreenState extends ConsumerState<EquipmentScreen> {
  bool _showArchived = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profiles =
        ref.watch(allEquipmentProvider).value ?? <EquipmentProfile>[];
    final visible = _showArchived
        ? profiles
        : profiles.where((profile) => !profile.archived).toList();

    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.equipmentTitle)),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-equipment-fab'),
        onPressed: () => _openEditor(context),
        icon: const Icon(Symbols.add_rounded),
        label: Text(l10n.addEquipment),
      ),
      body: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          FilterChip(
            key: const ValueKey('show-archived-filter'),
            label: Text(l10n.showArchived),
            selected: _showArchived,
            onSelected: (value) => setState(() => _showArchived = value),
          ),
          const SizedBox(height: 8),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                l10n.noEquipment,
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              ),
            )
          else
            for (final profile in visible) _profileTile(context, profile),
        ],
      ),
    );
  }

  Widget _profileTile(BuildContext context, EquipmentProfile profile) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final units =
        ref.watch(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;
    // The leading icon already says the bowstyle — the subtitle
    // carries the setup instead of repeating it.
    final summary = equipmentSummary(profile.specs, units);
    return ListTile(
      key: ValueKey('equipment-${profile.id}'),
      contentPadding: EdgeInsets.zero,
      leading: Opacity(
        opacity: profile.archived ? 0.45 : 1,
        child: EquipmentTypeIcon(type: profile.type),
      ),
      title: Text(
        profile.archived ? l10n.archivedName(profile.name) : profile.name,
        style: profile.archived
            ? theme.textTheme.bodyLarge?.apply(color: theme.colorScheme.outline)
            : null,
      ),
      subtitle: Text(
        summary ?? l10n.noSpecs,
        style: theme.textTheme.bodySmall?.apply(
          color: theme.colorScheme.outline,
        ),
      ),
      trailing: PopupMenuButton<String>(
        key: ValueKey('equipment-menu-${profile.id}'),
        onSelected: (value) => _onMenuSelected(context, value, profile),
        itemBuilder: (context) => [
          PopupMenuItem(value: 'edit', child: Text(l10n.edit)),
          PopupMenuItem(value: 'duplicate', child: Text(l10n.duplicate)),
          PopupMenuItem(
            value: 'archive',
            child: Text(profile.archived ? l10n.unarchive : l10n.archive),
          ),
          PopupMenuItem(value: 'delete', child: Text(l10n.delete)),
        ],
      ),
    );
  }

  Future<void> _onMenuSelected(
    BuildContext context,
    String value,
    EquipmentProfile profile,
  ) async {
    final repository = ref.read(repositoryProvider);
    switch (value) {
      case 'edit':
        _openEditor(context, profile: profile);
      case 'duplicate':
        await repository.upsertEquipment(
          EquipmentProfile(
            id: const Uuid().v4(),
            name: AppLocalizations.of(context)!.copyName(profile.name),
            type: profile.type,
            specs: profile.specs,
          ),
        );
      case 'archive':
        await repository.setEquipmentArchived(profile.id, !profile.archived);
      case 'delete':
        await _confirmDelete(profile);
    }
  }

  /// Deletion is irreversible — and takes the tag off every session
  /// that used the profile — so the menu asks before it commits
  /// (#94). Referencing sessions keep their scores and dates, shown
  /// without an equipment tag.
  Future<void> _confirmDelete(EquipmentProfile profile) async {
    final l10n = AppLocalizations.of(context)!;
    final usedBy = await ref
        .read(repositoryProvider)
        .sessionCountForEquipment(profile.id);
    if (!mounted) return;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(l10n.deleteEquipmentTitle),
            content: Text(
              usedBy == 0
                  ? l10n.deleteEquipmentBody(profile.name)
                  : l10n.deleteEquipmentReferencedBody(profile.name, usedBy),
            ),
            actions: [
              TextButton(
                key: const ValueKey('equipment-delete-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                key: const ValueKey('equipment-delete-confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(l10n.delete),
              ),
            ],
          ),
        ) ??
        false;
    if (!mounted || !confirmed) return;
    await ref.read(repositoryProvider).deleteEquipment(profile.id);
  }

  void _openEditor(BuildContext context, {EquipmentProfile? profile}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EquipmentEditorScreen(profile: profile),
      ),
    );
  }
}

/// Creates a profile ([profile] null) or edits an existing one.
/// The form groups into cards that mirror the physical bow — bow,
/// accessories, sight marks, arrows, notes — rather than the specs
/// document's sections. All fields optional; numbers display in the
/// reader's units and store canonically imperial.
class EquipmentEditorScreen extends ConsumerStatefulWidget {
  const EquipmentEditorScreen({super.key, this.profile});

  final EquipmentProfile? profile;

  @override
  ConsumerState<EquipmentEditorScreen> createState() =>
      _EquipmentEditorScreenState();
}

class _EquipmentEditorScreenState extends ConsumerState<EquipmentEditorScreen> {
  final _name = TextEditingController();
  final _fields = <String, TextEditingController>{};
  final _sightMarks = <_SightMarkRow>[];
  final _formKey = GlobalKey<FormState>();
  late EquipmentType _type;
  late BowHandedness _handedness;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name.text = profile?.name ?? '';
    _type = profile?.type ?? EquipmentType.recurve;
    // Right-handed bows are the default manufacture; older profiles
    // that never set it open on the default too.
    _handedness = profile?.specs?.bow.handedness ?? BowHandedness.right;
    _loadFields();
    for (final mark in profile?.specs?.sightMarks ?? const <SightMark>[]) {
      final row = _SightMarkRow()
        ..distance.text = trimNum(mark.distanceM)
        ..elevation.text = trimNum(mark.elevation)
        ..windage.text = mark.windage == null ? '' : trimNum(mark.windage!)
        ..note.text = mark.note ?? '';
      _sightMarks.add(row);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    for (final row in _sightMarks) {
      row.dispose();
    }
    super.dispose();
  }

  /// Fills the controllers from the loaded profile (or empties
  /// them), pre-converting canonical units for display.
  void _loadFields() {
    final specs = widget.profile?.specs;
    final units =
        ref.read(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;

    String? text(Object? value) => value == null ? '' : value.toString();
    String? length(double? inches) =>
        inches == null ? '' : trimNum(displayLength(inches, units));
    String? weight(double? lb) =>
        lb == null ? '' : trimNum(displayWeight(lb, units));

    final values = <String, String>{
      'drawWeightLb': weight(specs?.bow.drawWeightLb) ?? '',
      'drawLengthIn': length(specs?.bow.drawLengthIn) ?? '',
      'stringMaterial': text(specs?.bow.stringMaterial) ?? '',
      'stringStrands': text(specs?.bow.stringStrands) ?? '',
      'nockingPoint': text(specs?.bow.nockingPoint) ?? '',
      'braceHeightIn': length(specs?.bow.braceHeightIn) ?? '',
      'shaft': text(specs?.arrow.shaft) ?? '',
      'arrowMaterial': text(specs?.arrow.material) ?? '',
      'spine': text(specs?.arrow.spine) ?? '',
      'cutLengthIn': length(specs?.arrow.cutLengthIn) ?? '',
      'pointType': text(specs?.arrow.pointType) ?? '',
      'pointWeightGr': text(specs?.arrow.pointWeightGr) ?? '',
      'fletching': text(specs?.arrow.fletching) ?? '',
      'nocks': text(specs?.arrow.nocks) ?? '',
      'arrowDiameterMm': text(specs?.arrow.diameterMm) ?? '',
      'notes': text(specs?.notes) ?? '',
      // Every family section pre-fills its own controllers, whatever
      // the loaded type: the codec keeps whichever sections are
      // present, so switching type must round-trip all of them (#148).
      'riser': text(specs?.recurve?.riser) ?? '',
      'limbs': text(specs?.recurve?.limbs) ?? '',
      'tillerIn': length(specs?.recurve?.tillerIn) ?? '',
      'sight': text(specs?.recurve?.sight) ?? '',
      'stabilizers': text(specs?.recurve?.stabilizers) ?? '',
      'clicker': text(specs?.recurve?.clicker) ?? '',
      'plunger': text(specs?.recurve?.plunger) ?? '',
      'recurveArrowRest': text(specs?.recurve?.arrowRest) ?? '',
      'compoundMake': text(specs?.compound?.make) ?? '',
      'camType': text(specs?.compound?.camType) ?? '',
      'letOffPct': text(specs?.compound?.letOffPct) ?? '',
      'scope': text(specs?.compound?.scope) ?? '',
      'peepSight': text(specs?.compound?.peepSight) ?? '',
      'releaseAid': text(specs?.compound?.releaseAid) ?? '',
      'compoundArrowRest': text(specs?.compound?.arrowRest) ?? '',
      'traditionalMake': text(specs?.traditional?.make) ?? '',
      'construction': text(specs?.traditional?.construction) ?? '',
      'material': text(specs?.traditional?.material) ?? '',
    };
    _fields
      ..clear()
      ..addAll({
        for (final key in values.keys)
          key: TextEditingController(text: values[key]),
      });
  }

  @override
  Widget build(BuildContext context) {
    final units =
        ref.watch(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.profile == null ? l10n.addEquipment : l10n.editEquipment,
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextFormField(
                    key: const ValueKey('equipment-editor-name'),
                    controller: _name,
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? l10n.equipmentNameRequired
                        : null,
                    decoration: _decor(l10n.fieldName),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: DropdownButtonFormField<EquipmentType>(
                    key: const ValueKey('equipment-editor-type'),
                    initialValue: _type,
                    decoration: _decor(l10n.fieldType),
                    items: [
                      for (final value in EquipmentType.values)
                        DropdownMenuItem(
                          value: value,
                          child: Row(
                            children: [
                              EquipmentTypeIcon(type: value),
                              const SizedBox(width: 8),
                              Text(equipmentTypeLabel(l10n, value)),
                            ],
                          ),
                        ),
                    ],
                    // Switching type only changes which fields are
                    // visible — entered values are kept.
                    onChanged: (value) => setState(() => _type = value!),
                  ),
                ),
                ..._bowSection(context, units),
                ..._accessorySection(context),
                if (_type.isSighted) ..._sightMarksSection(context),
                ..._arrowSection(context, units),
                ..._section(context, l10n.sectionNotes, [
                  _textField('notes', l10n.fieldNotes),
                ]),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const ValueKey('equipment-editor-save'),
            onPressed: _save,
            child: Text(AppLocalizations.of(context)!.save),
          ),
        ),
      ),
    );
  }

  // -- Section layout -------------------------------------------------------
  //
  // The cards mirror the physical bow (identity, core facts,
  // accessories, arrows, notes), not the specs document's family
  // sections — the UI does not have to map the storage 1:1. All
  // controller keys are unchanged from the first editor, so
  // loading and saving are untouched.

  /// A titled card group: the form's visual structure.
  List<Widget> _section(
    BuildContext context,
    String title,
    List<Widget> fields,
  ) {
    return [
      const SizedBox(height: 12),
      Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              ...fields,
            ],
          ),
        ),
      ),
    ];
  }

  /// The bow itself: the bowstyle's identity fields merged with
  /// the shared core facts — one card per bow.
  List<Widget> _bowSection(BuildContext context, UnitSystem units) {
    final l10n = AppLocalizations.of(context)!;
    final identity = switch (_type) {
      EquipmentType.recurve || EquipmentType.barebow => [
        _textField('riser', l10n.fieldRiser, assisted: true),
        _textField('limbs', l10n.fieldLimbs, assisted: true),
      ],
      EquipmentType.compound => [
        _textField('compoundMake', l10n.fieldBow, assisted: true),
        _row(
          _textField('camType', l10n.fieldCamType, assisted: true),
          _numberField('letOffPct', l10n.fieldLetOff, '%', percentage: true),
        ),
      ],
      EquipmentType.traditional ||
      EquipmentType.longbow ||
      EquipmentType.historical ||
      EquipmentType.horsebow => [
        _textField('traditionalMake', l10n.fieldBow, assisted: true),
        _row(
          _textField('construction', l10n.fieldConstruction, assisted: true),
          _textField('material', l10n.fieldMaterial, assisted: true),
        ),
      ],
      EquipmentType.other => const <Widget>[],
    };
    return _section(context, l10n.sectionBow, [
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Align(
          alignment: Alignment.centerLeft,
          child: SegmentedButton<BowHandedness>(
            key: const ValueKey('equipment-editor-handedness'),
            segments: [
              ButtonSegment(
                value: BowHandedness.right,
                label: Text(l10n.handednessRight),
              ),
              ButtonSegment(
                value: BowHandedness.left,
                label: Text(l10n.handednessLeft),
              ),
            ],
            selected: {_handedness},
            showSelectedIcon: false,
            onSelectionChanged: (selection) =>
                setState(() => _handedness = selection.first),
          ),
        ),
      ),
      ...identity,
      _row(
        _numberField(
          'drawWeightLb',
          l10n.fieldDrawWeight,
          weightUnit(units),
          positive: true,
        ),
        _numberField(
          'drawLengthIn',
          l10n.fieldDrawLength,
          lengthUnit(units),
          positive: true,
        ),
      ),
      if (_type.family == EquipmentFamily.recurve)
        _row(
          _numberField(
            'braceHeightIn',
            l10n.fieldBraceHeight,
            lengthUnit(units),
            positive: true,
          ),
          _numberField('tillerIn', l10n.fieldTiller, lengthUnit(units)),
        )
      else
        _numberField(
          'braceHeightIn',
          l10n.fieldBraceHeight,
          lengthUnit(units),
          positive: true,
        ),
      _row(
        _textField('stringMaterial', l10n.fieldStringMaterial, assisted: true),
        _numberField(
          'stringStrands',
          l10n.fieldStringStrands,
          null,
          integer: true,
          positive: true,
        ),
      ),
      _textField('nockingPoint', l10n.fieldNockingPoint),
    ]);
  }

  /// The sighted/accessoried gear per bowstyle; an empty list
  /// hides the card entirely.
  List<Widget> _accessorySection(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final accessories = switch (_type) {
      EquipmentType.recurve => [
        _textField('sight', l10n.fieldSight, assisted: true),
        _textField('stabilizers', l10n.fieldStabilizers),
        _textField('clicker', l10n.fieldClicker, assisted: true),
        _row(
          _textField('plunger', l10n.fieldPlunger, assisted: true),
          _textField('recurveArrowRest', l10n.fieldArrowRest, assisted: true),
        ),
      ],
      EquipmentType.barebow => [
        _row(
          _textField('plunger', l10n.fieldPlunger, assisted: true),
          _textField('recurveArrowRest', l10n.fieldArrowRest, assisted: true),
        ),
      ],
      EquipmentType.compound => [
        _textField('scope', l10n.fieldScope, assisted: true),
        _row(
          _textField('peepSight', l10n.fieldPeepSight, assisted: true),
          _textField('releaseAid', l10n.fieldReleaseAid, assisted: true),
        ),
        _textField('compoundArrowRest', l10n.fieldArrowRest, assisted: true),
      ],
      _ => const <Widget>[],
    };
    if (accessories.isEmpty) return const [];
    return _section(context, l10n.sectionAccessories, accessories);
  }

  /// One mark per row: distance, elevation and windage side by
  /// side, the note below.
  List<Widget> _sightMarksSection(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _section(context, l10n.sectionSightMarks, [
      for (final (index, row) in _sightMarks.indexed) ...[
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('sight-mark-$index-distance'),
                  controller: row.distance,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _sightMarkNumber(
                    row,
                    value,
                    missingMessage: l10n.validationSightMarkDistance,
                    positive: true,
                  ),
                  decoration: _decor(l10n.fieldDistanceM),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: ValueKey('sight-mark-$index-elevation'),
                  controller: row.elevation,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  validator: (value) => _sightMarkNumber(
                    row,
                    value,
                    missingMessage: l10n.validationSightMarkElevation,
                  ),
                  decoration: _decor(
                    l10n.fieldElevation,
                    hint: l10n.sightMarkScaleHint,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: ValueKey('sight-mark-$index-windage'),
                  controller: row.windage,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  validator: (value) => _sightMarkNumber(row, value),
                  decoration: _decor(
                    l10n.fieldWindage,
                    hint: l10n.sightMarkScaleHint,
                  ),
                ),
              ),
              IconButton(
                key: ValueKey('sight-mark-$index-remove'),
                tooltip: l10n.removeSightMark,
                icon: const Icon(Symbols.close_rounded),
                onPressed: () => setState(() {
                  _sightMarks[index].dispose();
                  _sightMarks.removeAt(index);
                }),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextField(
            key: ValueKey('sight-mark-$index-note'),
            controller: row.note,
            decoration: _decor(l10n.fieldNote),
          ),
        ),
      ],
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('sight-mark-add'),
            onPressed: () => setState(() => _sightMarks.add(_SightMarkRow())),
            icon: const Icon(Symbols.add_rounded),
            label: Text(l10n.addSightMark),
          ),
        ),
      ),
    ]);
  }

  List<Widget> _arrowSection(BuildContext context, UnitSystem units) {
    final l10n = AppLocalizations.of(context)!;
    return _section(context, l10n.sectionArrows, [
      _row(
        _textField('shaft', l10n.fieldShaft, assisted: true),
        _textField('arrowMaterial', l10n.fieldMaterial, assisted: true),
      ),
      _row(
        _numberField('spine', l10n.fieldSpine, null, positive: true),
        _numberField(
          'cutLengthIn',
          l10n.fieldCutLength,
          lengthUnit(units),
          positive: true,
        ),
      ),
      _row(
        _numberField(
          'arrowDiameterMm',
          l10n.fieldArrowDiameter,
          'mm',
          positive: true,
        ),
        _numberField(
          'pointWeightGr',
          l10n.fieldPointWeight,
          'gr',
          positive: true,
        ),
      ),
      _row(
        _textField('pointType', l10n.fieldPointType, assisted: true),
        _textField('fletching', l10n.fieldFletching, assisted: true),
      ),
      _textField('nocks', l10n.fieldNocks, assisted: true),
    ]);
  }

  Widget _textField(String key, String label, {bool assisted = false}) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: assisted
            ? AssistedTextField(
                key: ValueKey('equipment-editor-$key'),
                controller: _fields[key]!,
                suggestions: _suggestionsFor(key),
                decoration: _decor(label),
              )
            : TextField(
                key: ValueKey('equipment-editor-$key'),
                controller: _fields[key],
                decoration: _decor(label),
              ),
      );

  /// Curated vocabulary plus values already used in the user's other
  /// profiles (#149).
  List<String> _suggestionsFor(String key) => equipmentSuggestions(
    key,
    ref.watch(allEquipmentProvider).value ?? const <EquipmentProfile>[],
  );

  Widget _numberField(
    String key,
    String label,
    String? unit, {
    bool integer = false,
    bool positive = false,
    bool percentage = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextFormField(
      key: ValueKey('equipment-editor-$key'),
      controller: _fields[key],
      keyboardType: TextInputType.numberWithOptions(
        decimal: !integer,
        signed: !integer,
      ),
      validator: (value) => _validateNumber(
        value,
        integer: integer,
        positive: positive,
        percentage: percentage,
      ),
      decoration: _decor(label, unit: unit),
    ),
  );

  String? _validateNumber(
    String? value, {
    bool integer = false,
    bool positive = false,
    bool percentage = false,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final l10n = AppLocalizations.of(context)!;
    final parsed = integer ? int.tryParse(text) : double.tryParse(text);
    if (parsed == null || (parsed is double && !parsed.isFinite)) {
      return integer ? l10n.validationWholeNumber : l10n.validationNumber;
    }
    if (percentage && (parsed < 0 || parsed > 100)) {
      return l10n.validationLetOffRange;
    }
    if (positive && parsed <= 0) return l10n.validationPositive;
    return null;
  }

  String? _sightMarkNumber(
    _SightMarkRow row,
    String? value, {
    String? missingMessage,
    bool positive = false,
  }) {
    if (row.isEmpty) return null;
    final text = value?.trim() ?? '';
    if (text.isEmpty) return missingMessage;
    final l10n = AppLocalizations.of(context)!;
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) return l10n.validationNumber;
    if (positive && parsed <= 0) return l10n.validationPositive;
    return null;
  }

  /// Two short fields side by side — the form's rhythm breaker.
  Widget _row(Widget a, Widget b) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(child: a),
      const SizedBox(width: 8),
      Expanded(child: b),
    ],
  );

  /// The field look: filled, dense, softly rounded — no outline
  /// boxes stacked to the horizon.
  static InputDecoration _decor(String label, {String? unit, String? hint}) =>
      InputDecoration(
        labelText: unit == null ? label : '$label ($unit)',
        hintText: hint,
        filled: true,
        isDense: true,
        border: const OutlineInputBorder(
          borderSide: BorderSide.none,
          borderRadius: BorderRadius.all(Radius.circular(12)),
        ),
      );

  /// The invalid field nearest the top of the form, for Save's
  /// scroll-to-error behavior. `validateGranularly` returns every invalid
  /// field; registration order can differ from visual order after the
  /// type-dependent sections rebuild, so compare their geometry instead.
  FormFieldState<Object?> _firstInvalidField(
    FormFieldState<Object?> a,
    FormFieldState<Object?> b,
  ) {
    final aBox = a.context.findRenderObject();
    final bBox = b.context.findRenderObject();
    if (aBox is! RenderBox || bBox is! RenderBox) return a;
    final aOrigin = aBox.localToGlobal(Offset.zero);
    final bOrigin = bBox.localToGlobal(Offset.zero);
    if (aOrigin.dy != bOrigin.dy) return aOrigin.dy < bOrigin.dy ? a : b;
    return aOrigin.dx <= bOrigin.dx ? a : b;
  }

  void _save() {
    final form = _formKey.currentState;
    if (form == null) return;
    final invalidFields = form.validateGranularly();
    if (invalidFields.isNotEmpty) {
      final firstInvalid = invalidFields.reduce(_firstInvalidField);
      unawaited(
        Scrollable.ensureVisible(
          firstInvalid.context,
          alignment: 0.1,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
        ),
      );
      return;
    }
    final name = _name.text.trim();
    final units =
        ref.read(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;

    double? parse(String key) {
      final value = double.tryParse(_fields[key]!.text.trim());
      return value != null && value.isFinite ? value : null;
    }

    double? lengthField(String key) {
      final value = parse(key);
      return value == null ? null : storedLength(value, units);
    }

    double? weightField(String key) {
      final value = parse(key);
      return value == null ? null : storedWeight(value, units);
    }

    int? storedInt(String key) => int.tryParse(_fields[key]!.text.trim());

    // Every family section is rebuilt from its own controllers on
    // every save, whatever the type: the codec persists whichever
    // sections are present, so switching type must not drop the
    // others — and in-session edits in a hidden family survive (#148).
    // Empty sections are stripped by the codec.
    final recurve = RecurveSpecs(
      riser: _text('riser'),
      limbs: _text('limbs'),
      tillerIn: lengthField('tillerIn'),
      sight: _text('sight'),
      stabilizers: _text('stabilizers'),
      clicker: _text('clicker'),
      plunger: _text('plunger'),
      arrowRest: _text('recurveArrowRest'),
    );
    final compound = CompoundSpecs(
      make: _text('compoundMake'),
      camType: _text('camType'),
      letOffPct: parse('letOffPct'),
      scope: _text('scope'),
      peepSight: _text('peepSight'),
      releaseAid: _text('releaseAid'),
      arrowRest: _text('compoundArrowRest'),
    );
    final traditional = TraditionalSpecs(
      make: _text('traditionalMake'),
      construction: _text('construction'),
      material: _text('material'),
    );

    // A sight mark needs a distance and an elevation; incomplete
    // rows are dropped.
    final sightMarks = <SightMark>[];
    for (final row in _sightMarks) {
      final distance = double.tryParse(row.distance.text.trim());
      final elevation = double.tryParse(row.elevation.text.trim());
      if (distance == null ||
          elevation == null ||
          !distance.isFinite ||
          !elevation.isFinite) {
        continue;
      }
      final parsedWindage = double.tryParse(row.windage.text.trim());
      final windage = parsedWindage != null && parsedWindage.isFinite
          ? parsedWindage
          : null;
      final note = row.note.text.trim();
      sightMarks.add(
        SightMark(
          distanceM: distance,
          elevation: elevation,
          windage: windage,
          note: note.isEmpty ? null : note,
        ),
      );
    }

    final specs = EquipmentSpecs(
      bow: BowSpecs(
        handedness: _handedness,
        drawWeightLb: weightField('drawWeightLb'),
        drawLengthIn: lengthField('drawLengthIn'),
        stringMaterial: _text('stringMaterial'),
        stringStrands: storedInt('stringStrands'),
        nockingPoint: _text('nockingPoint'),
        braceHeightIn: lengthField('braceHeightIn'),
      ),
      recurve: recurve,
      compound: compound,
      traditional: traditional,
      arrow: ArrowSpecs(
        shaft: _text('shaft'),
        material: _text('arrowMaterial'),
        spine: parse('spine'),
        cutLengthIn: lengthField('cutLengthIn'),
        pointType: _text('pointType'),
        pointWeightGr: parse('pointWeightGr'),
        fletching: _text('fletching'),
        nocks: _text('nocks'),
        diameterMm: parse('arrowDiameterMm'),
      ),
      sightMarks: sightMarks,
      notes: _text('notes'),
    );

    unawaited(
      ref
          .read(repositoryProvider)
          .upsertEquipment(
            EquipmentProfile(
              id: widget.profile?.id ?? const Uuid().v4(),
              name: name,
              type: _type,
              specs: specs,
            ),
          ),
    );
    Navigator.of(context).pop();
  }

  String? _text(String key) {
    final value = _fields[key]!.text.trim();
    return value.isEmpty ? null : value;
  }
}

/// The controllers of one sight-mark editor row.
class _SightMarkRow {
  final distance = TextEditingController();
  final elevation = TextEditingController();
  final windage = TextEditingController();
  final note = TextEditingController();

  /// A row the user never touched; validation skips it and save
  /// drops it. Any content makes the row real and required.
  bool get isEmpty =>
      distance.text.trim().isEmpty &&
      elevation.text.trim().isEmpty &&
      windage.text.trim().isEmpty &&
      note.text.trim().isEmpty;

  void dispose() {
    distance.dispose();
    elevation.dispose();
    windage.dispose();
    note.dispose();
  }
}
