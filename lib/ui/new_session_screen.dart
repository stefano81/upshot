import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../domain/equipment.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/target_face.dart';
import '../l10n/app_localizations.dart';
import 'equipment_icon.dart';
import 'equipment_screen.dart';
import 'equipment_type_label.dart';
import 'round_format.dart';
import 'session_controller.dart';
import 'settings_controller.dart';
import 'system_insets.dart';
import 'units.dart';

/// Common outdoor and indoor metric distances, in meters.
const List<double> _distances = [
  90,
  70,
  60,
  50,
  40,
  30,
  25,
  20,
  18,
  15,
  12,
  10,
  9,
];

const List<TargetFace> _faces = [
  metricFace122,
  metricFace80,
  metricFace60,
  face40Single,
  face40Triple,
  face40TripleTriangle,
  koaFace3SpotCompound,
  koaFace3SpotRecurve,
  koaFace40Single,
  fieldFace80,
  fieldFace60,
  fieldFace40,
  fieldFace20,
];

class NewSessionScreen extends ConsumerStatefulWidget {
  const NewSessionScreen({super.key});

  @override
  ConsumerState<NewSessionScreen> createState() => _NewSessionScreenState();
}

class _NewSessionScreenState extends ConsumerState<NewSessionScreen> {
  EquipmentProfile? _equipment;

  /// Minimal add-profile dialog; the full management screen comes with
  /// session history. The new profile is auto-selected on save.
  Future<void> _addEquipment() async {
    final profile = await showDialog<EquipmentProfile>(
      context: context,
      builder: (dialogContext) => const _AddEquipmentDialog(),
    );
    if (profile == null) return;
    await ref.read(repositoryProvider).upsertEquipment(profile);
    if (mounted) {
      setState(() => _equipment = profile);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profiles =
        ref.watch(equipmentProfilesProvider).value ?? <EquipmentProfile>[];
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.newSessionTitle)),
      body: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.equipmentTitle,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              IconButton(
                key: const ValueKey('manage-equipment'),
                tooltip: l10n.manageEquipment,
                icon: const Icon(Symbols.inventory_2_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const EquipmentScreen(),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('add-equipment'),
                tooltip: l10n.addEquipment,
                icon: const Icon(Symbols.add_rounded),
                onPressed: _addEquipment,
              ),
            ],
          ),
          const SizedBox(height: 4),
          InputDecorator(
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
            child: DropdownButton<EquipmentProfile?>(
              key: const ValueKey('equipment-dropdown'),
              value: _equipment,
              hint: Text(l10n.noneOption),
              isDense: true,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              items: [
                DropdownMenuItem<EquipmentProfile?>(
                  value: null,
                  child: Text(l10n.noneOption),
                ),
                for (final profile in profiles)
                  DropdownMenuItem(
                    value: profile,
                    child: Row(
                      children: [
                        EquipmentTypeIcon(type: profile.type),
                        const SizedBox(width: 8),
                        Text(profile.name),
                      ],
                    ),
                  ),
              ],
              onChanged: (profile) => setState(() => _equipment = profile),
            ),
          ),
          if (equipmentSummary(
                _equipment?.specs,
                ref.watch(settingsProvider).value?.unitSystem ??
                    UnitSystem.imperial,
              )
              case final setup?)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                setup,
                style: theme.textTheme.bodySmall?.apply(
                  color: theme.colorScheme.outline,
                ),
              ),
            ),
          const SizedBox(height: 16),
          // Free practice sits above the catalogue (#137): a casual
          // session must not require scrolling past every round.
          ListTile(
            key: const ValueKey('free-practice-tile'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.freePractice),
            subtitle: Text(l10n.freePracticeHint),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              // Let the sheet grow to its content (up to the safe
              // area) instead of the default 9/16 cap — the Start
              // button stays reachable without scrolling.
              isScrollControlled: true,
              useSafeArea: true,
              builder: (context) => _FreePracticeSheet(equipment: _equipment),
            ),
          ),
          // Blank bale (#193): tuning and form work — the same
          // free-practice engine under a face with no rings.
          ListTile(
            key: const ValueKey('blank-bale-tile'),
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.blankBale),
            subtitle: Text(l10n.blankBaleHint),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (context) => _BlankBaleSheet(equipment: _equipment),
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            header: true,
            child: Text(l10n.roundsTitle, style: theme.textTheme.titleLarge),
          ),
          // Grouped by venue — the flat list interleaved outdoor
          // and indoor rounds into one wall.
          ..._roundGroup(
            context,
            l10n.outdoorGroup,
            standardRounds.where(
              (round) => round.segments.first.distanceM > 25,
            ),
          ),
          ..._roundGroup(
            context,
            l10n.indoorGroup,
            standardRounds.where(
              (round) => round.segments.first.distanceM <= 25,
            ),
          ),
        ],
      ),
    );
  }

  /// One venue group under the Rounds header.
  List<Widget> _roundGroup(
    BuildContext context,
    String label,
    Iterable<RoundDefinition> rounds,
  ) {
    final theme = Theme.of(context);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
      ),
      for (final round in rounds)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(round.name),
          subtitle: Text(
            roundStructureSummary(AppLocalizations.of(context)!, round),
          ),
          onTap: () => showModalBottomSheet<void>(
            context: context,
            builder: (context) =>
                _RoundSheet(round: round, equipment: _equipment),
          ),
        ),
    ];
  }
}

/// Round setup: how many practice ends precede the scoring round.
class _RoundSheet extends ConsumerStatefulWidget {
  const _RoundSheet({required this.round, required this.equipment});

  final RoundDefinition round;
  final EquipmentProfile? equipment;

  @override
  ConsumerState<_RoundSheet> createState() => _RoundSheetState();
}

class _RoundSheetState extends ConsumerState<_RoundSheet> {
  int _practiceEnds = 2;
  int _practiceArrowsPerEnd = 3;
  bool _lineBreaker = true;

  // #77: the faces-changed confirm firing by itself once the
  // configured practice ends are shot. Off by default — the
  // explicit button is today's habit.
  bool _autoBegin = false;

  // The face's own ring is the default (WA prints X only on 122/80
  // cm — #17); Vegas-style rulesets flip it on for the short faces.
  late bool _xRing = widget.round.segments.first.face.hasXRing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      child: Padding(
        padding: withSystemBottomInset(
          context,
          const EdgeInsets.fromLTRB(16, 16, 16, 24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.round.name, style: theme.textTheme.titleLarge),
            Text(
              roundFormatExplanation(l10n, widget.round),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 4),
            Text(
              roundStructureSummary(l10n, widget.round),
              style: theme.textTheme.bodySmall?.apply(
                color: theme.colorScheme.outline,
              ),
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.practiceEndsLabel,
                style: theme.textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(l10n.noneOption)),
                const ButtonSegment(value: 1, label: Text('1')),
                const ButtonSegment(value: 2, label: Text('2')),
                const ButtonSegment(value: 3, label: Text('3')),
              ],
              selected: {_practiceEnds},
              onSelectionChanged: (selection) =>
                  setState(() => _practiceEnds = selection.first),
            ),
            if (_practiceEnds > 0) ...[
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 3,
                    label: Text(l10n.arrowsPerPracticeEnd(3)),
                  ),
                  ButtonSegment(
                    value: 6,
                    label: Text(l10n.arrowsPerPracticeEnd(6)),
                  ),
                ],
                selected: {_practiceArrowsPerEnd},
                onSelectionChanged: (selection) =>
                    setState(() => _practiceArrowsPerEnd = selection.first),
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('line-breaker-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.lineBreakerTitle),
              subtitle: Text(l10n.lineBreakerDescription),
              value: _lineBreaker,
              onChanged: (value) => setState(() => _lineBreaker = value),
            ),
            SwitchListTile(
              key: const ValueKey('x-ring-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.xRingTitle),
              subtitle: Text(l10n.xRingDescription),
              value: _xRing,
              onChanged: (value) => setState(() => _xRing = value),
            ),
            // Meaningless without practice ends — the session starts
            // in scoring anyway.
            if (_practiceEnds > 0)
              SwitchListTile(
                key: const ValueKey('auto-begin-switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.autoBeginTitle),
                subtitle: Text(l10n.autoBeginDescription),
                value: _autoBegin,
                onChanged: (value) => setState(() => _autoBegin = value),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                ref
                    .read(sessionProvider.notifier)
                    .startRound(
                      widget.round,
                      equipment: widget.equipment,
                      practiceEnds: _practiceEnds,
                      practiceArrowsPerEnd: _practiceArrowsPerEnd,
                      lineBreaker: _lineBreaker,
                      xRing: _xRing,
                      autoBeginScoring: _autoBegin,
                    );
                // Pop the sheet *and* this setup screen: the home
                // route underneath now shows the scoring screen.
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: Text(l10n.start),
            ),
          ],
        ),
      ),
    );
  }
}

class _FreePracticeSheet extends ConsumerStatefulWidget {
  const _FreePracticeSheet({required this.equipment});

  final EquipmentProfile? equipment;

  @override
  ConsumerState<_FreePracticeSheet> createState() => _FreePracticeSheetState();
}

class _FreePracticeSheetState extends ConsumerState<_FreePracticeSheet> {
  // The seeded default: 18 m, the triangular 3-spot, ends of 3.
  double _distanceM = 18;
  TargetFace _face = face40TripleTriangle;
  int _arrowsPerEnd = 3;
  bool _lineBreaker = true;

  /// The face's own ring by default (#17); re-derived whenever the
  /// face changes — the toggle describes the selected face's
  /// ruleset, not a stale one.
  bool _xRing = face40TripleTriangle.hasXRing;

  @override
  void initState() {
    super.initState();
    // Pre-fill with the last setup actually shot; a first run (or a
    // stale face id) keeps the seeded default. Resolved against the
    // sheet's own face list — a remembered id the dropdown does not
    // offer would break its value contract.
    final settings = ref.read(settingsProvider).value;
    final rememberedFace = _faces
        .where((face) => face.id == settings?.lastFreeFaceId)
        .firstOrNull;
    if (rememberedFace != null) _face = rememberedFace;
    final rememberedDistance = settings?.lastFreeDistanceM;
    if (rememberedDistance != null && _distances.contains(rememberedDistance)) {
      _distanceM = rememberedDistance;
    }
    // 0 is the unlimited position (#106).
    final rememberedArrows = settings?.lastFreeArrowsPerEnd;
    if (rememberedArrows != null &&
        rememberedArrows >= 0 &&
        rememberedArrows <= 12) {
      _arrowsPerEnd = rememberedArrows;
    }
    _xRing = _face.hasXRing;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      child: Padding(
        padding: withSystemBottomInset(
          context,
          const EdgeInsets.fromLTRB(16, 16, 16, 24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.freePractice, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(l10n.distanceLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<double>(
                    value: _distanceM,
                    isExpanded: true,
                    items: [
                      for (final distance in _distances)
                        DropdownMenuItem(
                          value: distance,
                          child: Text('${distance.toInt()} m'),
                        ),
                    ],
                    onChanged: (distance) =>
                        setState(() => _distanceM = distance!),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Text(l10n.faceLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<TargetFace>(
                    value: _face,
                    isExpanded: true,
                    items: [
                      for (final face in _faces)
                        DropdownMenuItem(value: face, child: Text(face.name)),
                    ],
                    onChanged: (face) => setState(() {
                      _face = face!;
                      _xRing = face.hasXRing;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Ends of 1–12 arrows, or unlimited at the 0 position
            // (#106): training is not round-shaped — blank-bale
            // drills, walk-up ladders, stamina ends all want sizes
            // the 3-or-6 segments could not express, and sometimes
            // the end just ends when the archer says so.
            Row(
              children: [
                Text(l10n.arrowsPerEndLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: Slider(
                    key: const ValueKey('arrows-per-end-slider'),
                    min: 0,
                    max: 12,
                    divisions: 12,
                    label: _arrowsPerEnd == 0 ? '∞' : '$_arrowsPerEnd',
                    value: _arrowsPerEnd.toDouble(),
                    onChanged: (value) =>
                        setState(() => _arrowsPerEnd = value.round()),
                  ),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    _arrowsPerEnd == 0 ? '∞' : '$_arrowsPerEnd',
                    key: const ValueKey('arrows-per-end-value'),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('line-breaker-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.lineBreakerTitle),
              subtitle: Text(l10n.lineBreakerDescription),
              value: _lineBreaker,
              onChanged: (value) => setState(() => _lineBreaker = value),
            ),
            SwitchListTile(
              key: const ValueKey('x-ring-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.xRingTitle),
              subtitle: Text(l10n.xRingDescription),
              value: _xRing,
              onChanged: (value) => setState(() => _xRing = value),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                ref
                    .read(sessionProvider.notifier)
                    .startFreePractice(
                      FreePracticeSpec(
                        distanceM: _distanceM,
                        face: _face,
                        // The 0 position is the unlimited choice.
                        arrowsPerEnd: _arrowsPerEnd == 0 ? null : _arrowsPerEnd,
                      ),
                      equipment: widget.equipment,
                      lineBreaker: _lineBreaker,
                      xRing: _xRing,
                    );
                // Pop the sheet *and* this setup screen: the home
                // route underneath now shows the scoring screen.
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: Text(l10n.start),
            ),
          ],
        ),
      ),
    );
  }
}

/// Blank-bale setup (#193): distance, the bale's reference circle,
/// and the end discipline. Everything scoring-related is absent on
/// purpose — no face picker, no line-breaker, no X: the arrows
/// record where they land and the grouping statistics are the
/// readout. The session itself is free practice on a blank face,
/// so ends, undo, unlimited ends and history all behave exactly
/// like free practice.
class _BlankBaleSheet extends ConsumerStatefulWidget {
  const _BlankBaleSheet({required this.equipment});

  final EquipmentProfile? equipment;

  @override
  ConsumerState<_BlankBaleSheet> createState() => _BlankBaleSheetState();
}

class _BlankBaleSheetState extends ConsumerState<_BlankBaleSheet> {
  double _distanceM = 18;
  TargetFace _bale = blankBale122;
  int _arrowsPerEnd = 3;

  @override
  void initState() {
    super.initState();
    // Remembered setup rides the same preference slot as free
    // practice; each sheet resolves the face id against its own
    // list, so a remembered ringed face never leaks in here and a
    // remembered blank bale never leaks into free practice.
    final settings = ref.read(settingsProvider).value;
    final rememberedBale = blankBaleFaces
        .where((face) => face.id == settings?.lastFreeFaceId)
        .firstOrNull;
    if (rememberedBale != null) _bale = rememberedBale;
    final rememberedDistance = settings?.lastFreeDistanceM;
    if (rememberedDistance != null && _distances.contains(rememberedDistance)) {
      _distanceM = rememberedDistance;
    }
    // 0 is the unlimited position (#106).
    final rememberedArrows = settings?.lastFreeArrowsPerEnd;
    if (rememberedArrows != null &&
        rememberedArrows >= 0 &&
        rememberedArrows <= 12) {
      _arrowsPerEnd = rememberedArrows;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    return SingleChildScrollView(
      child: Padding(
        padding: withSystemBottomInset(
          context,
          const EdgeInsets.fromLTRB(16, 16, 16, 24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.blankBale, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(l10n.distanceLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<double>(
                    value: _distanceM,
                    isExpanded: true,
                    items: [
                      for (final distance in _distances)
                        DropdownMenuItem(
                          value: distance,
                          child: Text('${distance.toInt()} m'),
                        ),
                    ],
                    onChanged: (distance) =>
                        setState(() => _distanceM = distance!),
                  ),
                ),
              ],
            ),
            Row(
              children: [
                Text(l10n.baleDiameterLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<TargetFace>(
                    value: _bale,
                    isExpanded: true,
                    items: [
                      for (final bale in blankBaleFaces)
                        DropdownMenuItem(value: bale, child: Text(bale.name)),
                    ],
                    onChanged: (bale) => setState(() => _bale = bale!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // The same end discipline as free practice (#106): a
            // count or unlimited — tuning ends close when the
            // archer says so as often as they fill.
            Row(
              children: [
                Text(l10n.arrowsPerEndLabel),
                const SizedBox(width: 16),
                Expanded(
                  child: Slider(
                    key: const ValueKey('blank-arrows-per-end-slider'),
                    min: 0,
                    max: 12,
                    divisions: 12,
                    label: _arrowsPerEnd == 0 ? '∞' : '$_arrowsPerEnd',
                    value: _arrowsPerEnd.toDouble(),
                    onChanged: (value) =>
                        setState(() => _arrowsPerEnd = value.round()),
                  ),
                ),
                SizedBox(
                  width: 32,
                  child: Text(
                    _arrowsPerEnd == 0 ? '∞' : '$_arrowsPerEnd',
                    key: const ValueKey('blank-arrows-per-end-value'),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.end,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () {
                ref
                    .read(sessionProvider.notifier)
                    .startFreePractice(
                      FreePracticeSpec(
                        distanceM: _distanceM,
                        face: _bale,
                        // The 0 position is the unlimited choice.
                        arrowsPerEnd: _arrowsPerEnd == 0 ? null : _arrowsPerEnd,
                      ),
                      equipment: widget.equipment,
                    );
                // Pop the sheet *and* this setup screen: the home
                // route underneath now shows the scoring screen.
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
              child: Text(l10n.start),
            ),
          ],
        ),
      ),
    );
  }
}

/// Owns its text controller so disposal happens when the dialog route
/// is finally removed — after the exit animation — not when pop()
/// starts (the TextField still needs the controller during those
/// frames).
class _AddEquipmentDialog extends StatefulWidget {
  const _AddEquipmentDialog();

  @override
  State<_AddEquipmentDialog> createState() => _AddEquipmentDialogState();
}

class _AddEquipmentDialogState extends State<_AddEquipmentDialog> {
  final _nameController = TextEditingController();
  EquipmentType _type = EquipmentType.recurve;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.addEquipment),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('equipment-name'),
            controller: _nameController,
            autofocus: true,
            decoration: InputDecoration(
              labelText: l10n.fieldName,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<EquipmentType>(
            initialValue: _type,
            decoration: InputDecoration(
              labelText: l10n.fieldType,
              border: const OutlineInputBorder(),
            ),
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
            onChanged: (value) => setState(() => _type = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: const ValueKey('equipment-save'),
          onPressed: () {
            final name = _nameController.text.trim();
            if (name.isEmpty) return;
            Navigator.of(context).pop(
              EquipmentProfile(id: const Uuid().v4(), name: name, type: _type),
            );
          },
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
