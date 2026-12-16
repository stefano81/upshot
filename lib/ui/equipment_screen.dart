import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../domain/equipment.dart';
import '../domain/equipment_specs.dart';
import 'equipment_icon.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'units.dart';

/// One editor field of a bow-family section: the controller key,
/// its label, and how its unit suffix is built (null = plain text).
typedef _FamilyField = ({
  String key,
  String label,
  String? Function(UnitSystem)? unit,
});

/// Every equipment profile, archived included — the manager's list.
final allEquipmentProvider = StreamProvider<List<EquipmentProfile>>(
  (ref) => ref.watch(repositoryProvider).watchAllEquipment(),
);

/// The equipment library (#8): every profile with create, edit,
/// duplicate and archive actions. Archived profiles leave the
/// session-creation dropdown but stay listed here — sessions must
/// keep resolving their equipment, so archiving is the only
/// removal there is. The editor writes the #7 specs model (family
/// sections); the deeper per-division field set and sight marks
/// are #9.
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

    return Scaffold(
      appBar: AppBar(title: const Text('Equipment')),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-equipment-fab'),
        onPressed: () => _openEditor(context),
        icon: const Icon(Symbols.add_rounded),
        label: const Text('Add equipment'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          FilterChip(
            key: const ValueKey('show-archived-filter'),
            label: const Text('Show archived'),
            selected: _showArchived,
            onSelected: (value) => setState(() => _showArchived = value),
          ),
          const SizedBox(height: 8),
          if (visible.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No equipment yet',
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
    final units =
        ref.watch(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;
    final summary = _specSummary(profile, units);
    return ListTile(
      key: ValueKey('equipment-${profile.id}'),
      contentPadding: EdgeInsets.zero,
      leading: Opacity(
        opacity: profile.archived ? 0.45 : 1,
        child: EquipmentTypeIcon(type: profile.type),
      ),
      title: Text(
        profile.archived ? '${profile.name} (archived)' : profile.name,
        style: profile.archived
            ? theme.textTheme.bodyLarge?.apply(color: theme.colorScheme.outline)
            : null,
      ),
      subtitle: summary == null
          ? Text(
              profile.type.name,
              style: theme.textTheme.bodySmall?.apply(
                color: theme.colorScheme.outline,
              ),
            )
          : Text(
              '${profile.type.name} · $summary',
              style: theme.textTheme.bodySmall?.apply(
                color: theme.colorScheme.outline,
              ),
            ),
      trailing: PopupMenuButton<String>(
        key: ValueKey('equipment-menu-${profile.id}'),
        onSelected: (value) => _onMenuSelected(context, value, profile),
        itemBuilder: (context) => [
          const PopupMenuItem(value: 'edit', child: Text('Edit')),
          const PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
          PopupMenuItem(
            value: 'archive',
            child: Text(profile.archived ? 'Unarchive' : 'Archive'),
          ),
        ],
      ),
    );
  }

  void _onMenuSelected(
    BuildContext context,
    String value,
    EquipmentProfile profile,
  ) {
    final repository = ref.read(repositoryProvider);
    switch (value) {
      case 'edit':
        _openEditor(context, profile: profile);
      case 'duplicate':
        repository.upsertEquipment(
          EquipmentProfile(
            id: const Uuid().v4(),
            name: '${profile.name} (copy)',
            type: profile.type,
            specs: profile.specs,
          ),
        );
      case 'archive':
        repository.setEquipmentArchived(profile.id, !profile.archived);
    }
  }

  void _openEditor(BuildContext context, {EquipmentProfile? profile}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => EquipmentEditorScreen(profile: profile),
      ),
    );
  }

  /// One line of the profile's setup, in the reader's units.
  static String? _specSummary(EquipmentProfile profile, UnitSystem units) {
    final specs = profile.specs;
    if (specs == null) return null;
    final parts = <String>[
      if (specs.bow.drawWeightLb != null)
        '${trimNum(displayWeight(specs.bow.drawWeightLb!, units))}'
            ' ${weightUnit(units)}',
      if (specs.bow.drawLengthIn != null)
        '${trimNum(displayLength(specs.bow.drawLengthIn!, units))}'
            ' ${lengthUnit(units)}',
      if (specs.recurve?.riser != null) specs.recurve!.riser!,
      if (specs.compound?.make != null) specs.compound!.make!,
      if (specs.traditional?.make != null) specs.traditional!.make!,
      if (specs.arrow.shaft != null) specs.arrow.shaft!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

/// Creates a profile ([profile] null) or edits an existing one.
/// The form shows the common bow facts, the family section matching
/// the selected type (the document shape from #7), and the arrow
/// setup — all optional. Numbers display in the reader's units and
/// store canonically imperial.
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
  late EquipmentType _type;

  @override
  void initState() {
    super.initState();
    final profile = widget.profile;
    _name.text = profile?.name ?? '';
    _type = profile?.type ?? EquipmentType.recurve;
    _loadFields();
  }

  @override
  void dispose() {
    _name.dispose();
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  /// The family section matching a type: what the editor shows (a
  /// barebow is a recurve minus accessories, so it shares the
  /// takedown section).
  static bool _isRecurveFamily(EquipmentType type) =>
      type == EquipmentType.recurve || type == EquipmentType.barebow;

  static bool _isTraditionalFamily(EquipmentType type) =>
      type == EquipmentType.traditional ||
      type == EquipmentType.longbow ||
      type == EquipmentType.historical;

  /// Field specs for the active family: key, label, and the unit
  /// suffix builder (null = a plain text field).
  List<_FamilyField> _familyFields() {
    if (_isRecurveFamily(_type)) {
      return [
        (key: 'riser', label: 'Riser', unit: null),
        (key: 'limbs', label: 'Limbs', unit: null),
        (key: 'tillerIn', label: 'Tiller', unit: _lengthUnit),
      ];
    }
    if (_type == EquipmentType.compound) {
      return [
        (key: 'make', label: 'Bow', unit: null),
        (key: 'camType', label: 'Cam type', unit: null),
        (key: 'letOffPct', label: 'Let-off', unit: _percentUnit),
      ];
    }
    if (_isTraditionalFamily(_type)) {
      return [
        (key: 'make', label: 'Bow', unit: null),
        (key: 'construction', label: 'Construction', unit: null),
        (key: 'material', label: 'Material', unit: null),
      ];
    }
    return const [];
  }

  static String? _lengthUnit(UnitSystem units) => lengthUnit(units);
  static String? _percentUnit(UnitSystem units) => '%';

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
      'braceHeightIn': length(specs?.bow.braceHeightIn) ?? '',
      'shaft': text(specs?.arrow.shaft) ?? '',
      'spine': text(specs?.arrow.spine) ?? '',
      'pointWeightGr': text(specs?.arrow.pointWeightGr) ?? '',
      'notes': text(specs?.notes) ?? '',
      // The family section of the loaded profile — only the one
      // matching the loaded type pre-fills.
      'riser': text(specs?.recurve?.riser) ?? '',
      'limbs': text(specs?.recurve?.limbs) ?? '',
      'tillerIn': length(specs?.recurve?.tillerIn) ?? '',
      'make': text(specs?.compound?.make ?? specs?.traditional?.make) ?? '',
      'camType': text(specs?.compound?.camType) ?? '',
      'letOffPct': text(specs?.compound?.letOffPct) ?? '',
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
    final theme = Theme.of(context);
    final units =
        ref.watch(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.profile == null ? 'Add equipment' : 'Edit equipment',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const ValueKey('equipment-editor-name'),
                controller: _name,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<EquipmentType>(
                key: const ValueKey('equipment-editor-type'),
                initialValue: _type,
                decoration: const InputDecoration(
                  labelText: 'Type',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final value in EquipmentType.values)
                    DropdownMenuItem(
                      value: value,
                      child: Row(
                        children: [
                          EquipmentTypeIcon(type: value),
                          const SizedBox(width: 8),
                          Text(value.name),
                        ],
                      ),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _type = value!;
                  _loadFields();
                }),
              ),
              const SizedBox(height: 16),
              Text('Bow', style: theme.textTheme.titleSmall),
              _numberField('drawWeightLb', 'Draw weight', weightUnit(units)),
              _numberField('drawLengthIn', 'Draw length', lengthUnit(units)),
              _textField('stringMaterial', 'String material'),
              _numberField('stringStrands', 'String strands', null),
              _numberField('braceHeightIn', 'Brace height', lengthUnit(units)),
              if (_familyFields().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_type.name, style: theme.textTheme.titleSmall),
                for (final field in _familyFields())
                  field.unit == null
                      ? _textField(field.key, field.label)
                      : _numberField(
                          field.key,
                          field.label,
                          field.unit!(units),
                        ),
              ],
              const SizedBox(height: 8),
              Text('Arrow', style: theme.textTheme.titleSmall),
              _textField('shaft', 'Shaft'),
              _numberField('spine', 'Spine', null),
              _numberField('pointWeightGr', 'Point weight', 'gr'),
              const SizedBox(height: 8),
              Text('Notes', style: theme.textTheme.titleSmall),
              _textField('notes', 'Tuning / setup notes'),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            key: const ValueKey('equipment-editor-save'),
            onPressed: _save,
            child: const Text('Save'),
          ),
        ),
      ),
    );
  }

  Widget _textField(String key, String label) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextField(
      key: ValueKey('equipment-editor-$key'),
      controller: _fields[key],
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    ),
  );

  Widget _numberField(String key, String label, String? unit) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: TextField(
      key: ValueKey('equipment-editor-$key'),
      controller: _fields[key],
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(
        labelText: unit == null ? label : '$label ($unit)',
        border: const OutlineInputBorder(),
      ),
    ),
  );

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final units =
        ref.read(settingsProvider).value?.unitSystem ?? UnitSystem.imperial;

    double? parse(String key) => double.tryParse(_fields[key]!.text.trim());
    double? lengthField(String key) {
      final value = parse(key);
      return value == null ? null : storedLength(value, units);
    }

    double? weightField(String key) {
      final value = parse(key);
      return value == null ? null : storedWeight(value, units);
    }

    int? storedInt(String key) {
      final value = parse(key);
      return value == null ? null : value.round();
    }

    final recurve = _isRecurveFamily(_type)
        ? RecurveSpecs(
            riser: _text('riser'),
            limbs: _text('limbs'),
            tillerIn: lengthField('tillerIn'),
          )
        : null;
    final compound = _type == EquipmentType.compound
        ? CompoundSpecs(
            make: _text('make'),
            camType: _text('camType'),
            letOffPct: parse('letOffPct'),
          )
        : null;
    final traditional = _isTraditionalFamily(_type)
        ? TraditionalSpecs(
            make: _text('make'),
            construction: _text('construction'),
            material: _text('material'),
          )
        : null;

    final specs = EquipmentSpecs(
      bow: BowSpecs(
        drawWeightLb: weightField('drawWeightLb'),
        drawLengthIn: lengthField('drawLengthIn'),
        stringMaterial: _text('stringMaterial'),
        stringStrands: storedInt('stringStrands'),
        braceHeightIn: lengthField('braceHeightIn'),
      ),
      recurve: recurve,
      compound: compound,
      traditional: traditional,
      arrow: ArrowSpecs(
        shaft: _text('shaft'),
        spine: parse('spine'),
        pointWeightGr: parse('pointWeightGr'),
      ),
      notes: _text('notes'),
    );

    ref
        .read(repositoryProvider)
        .upsertEquipment(
          EquipmentProfile(
            id: widget.profile?.id ?? const Uuid().v4(),
            name: name,
            type: _type,
            specs: specs,
          ),
        );
    Navigator.of(context).pop();
  }

  String? _text(String key) {
    final value = _fields[key]!.text.trim();
    return value.isEmpty ? null : value;
  }
}
