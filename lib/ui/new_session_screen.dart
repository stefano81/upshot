import 'package:material_symbols_icons/material_symbols_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../db/repository.dart';
import '../domain/equipment.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/target_face.dart';
import 'equipment_icon.dart';
import 'equipment_screen.dart';
import 'session_controller.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('New session'),
        actions: [
          IconButton(
            key: const ValueKey('open-settings'),
            tooltip: 'Settings',
            icon: const Icon(Symbols.settings_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const SettingsScreen(),
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('open-stats'),
            tooltip: 'Stats',
            icon: const Icon(Symbols.insights_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => const StatsScreen(),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Equipment', style: theme.textTheme.titleMedium),
              ),
              IconButton(
                key: const ValueKey('manage-equipment'),
                tooltip: 'Manage equipment',
                icon: const Icon(Symbols.inventory_2_rounded),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const EquipmentScreen(),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('add-equipment'),
                tooltip: 'Add equipment',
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
              hint: const Text('None'),
              isDense: true,
              isExpanded: true,
              underline: const SizedBox.shrink(),
              items: [
                const DropdownMenuItem<EquipmentProfile?>(
                  value: null,
                  child: Text('None'),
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
          const SizedBox(height: 24),
          Text('Rounds', style: theme.textTheme.titleMedium),
          for (final round in standardRounds)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(round.name),
              subtitle: Text(
                '${round.arrowCount} arrows · '
                '${round.segments.single.distanceM.toInt()} m',
              ),
              onTap: () => showModalBottomSheet<void>(
                context: context,
                builder: (context) =>
                    _RoundSheet(round: round, equipment: _equipment),
              ),
            ),
          const SizedBox(height: 24),
          Text('Free practice', style: theme.textTheme.titleMedium),
          ListTile(
            key: const ValueKey('free-practice-tile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Symbols.adjust_rounded),
            title: const Text('Free practice'),
            subtitle: const Text('Ends of 3 or 6 arrows, any distance'),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              builder: (context) => _FreePracticeSheet(equipment: _equipment),
            ),
          ),
          const SizedBox(height: 24),
          Text('History', style: theme.textTheme.titleMedium),
          ..._historyTiles(context),
        ],
      ),
    );
  }

  List<Widget> _historyTiles(BuildContext context) {
    final theme = Theme.of(context);
    final summaries =
        ref.watch(sessionSummariesProvider).value ?? <SessionSummary>[];
    if (summaries.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'No sessions yet',
            style: theme.textTheme.bodySmall?.apply(
              color: theme.colorScheme.outline,
            ),
          ),
        ),
      ];
    }
    return [
      for (final summary in summaries)
        Dismissible(
          key: ValueKey('history-dismiss-${summary.id}'),
          direction: DismissDirection.endToStart,
          background: Container(
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 16),
            color: theme.colorScheme.errorContainer,
            child: Icon(
              Symbols.delete_rounded,
              color: theme.colorScheme.onErrorContainer,
            ),
          ),
          confirmDismiss: (_) => _confirmDelete(context, summary),
          onDismissed: (_) =>
              ref.read(sessionProvider.notifier).deleteSession(summary.id),
          child: ListTile(
            key: ValueKey('history-${summary.id}'),
            contentPadding: EdgeInsets.zero,
            title: Text(summary.title),
            subtitle: Text(
              '${_formatDate(summary.date)} · '
              '${summary.total} pts · X ${summary.xCount}',
            ),
            trailing: _historyStatus(context, summary),
            onTap: () =>
                ref.read(sessionProvider.notifier).openSession(summary.id),
          ),
        ),
    ];
  }

  /// Deleting is irreversible — there is no sync trash to restore
  /// from — so a swipe asks before it commits.
  Future<bool> _confirmDelete(
    BuildContext context,
    SessionSummary summary,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Delete session?'),
            content: Text(
              '"${summary.title}" will be removed for good, photos '
              'included.',
            ),
            actions: [
              TextButton(
                key: const ValueKey('delete-cancel'),
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const ValueKey('delete-confirm'),
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Delete'),
              ),
            ],
          ),
        ) ??
        false;
  }

  /// History status, three-way: complete rounds get the check,
  /// unfinished declared rounds show their scored-vs-declared
  /// progress (a round that never left practice says so), and free
  /// practice — which declares no arrow count — is never flagged as
  /// incomplete.
  Widget _historyStatus(BuildContext context, SessionSummary summary) {
    final theme = Theme.of(context);
    if (summary.isComplete) {
      return const Icon(Symbols.check_circle_rounded);
    }
    if (summary.roundArrowCount == null) {
      return Text(
        'resume',
        style: theme.textTheme.labelMedium?.apply(
          color: theme.colorScheme.primary,
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          summary.scoringStarted ? 'Incomplete' : 'Practice only',
          style: theme.textTheme.labelSmall?.apply(
            color: theme.colorScheme.outline,
          ),
        ),
        Text(
          '${summary.arrowCount}/${summary.roundArrowCount} arrows',
          style: theme.textTheme.labelMedium?.apply(
            color: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }

  static const List<String> _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _formatDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]} '
      '${date.hour.toString().padLeft(2, '0')}:'
      '${date.minute.toString().padLeft(2, '0')}';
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.round.name, style: theme.textTheme.titleLarge),
            Text(
              '${widget.round.arrowCount} arrows · '
              '${widget.round.segments.single.distanceM.toInt()} m',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Practice ends before scoring',
                style: theme.textTheme.labelLarge,
              ),
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('None')),
                ButtonSegment(value: 1, label: Text('1')),
                ButtonSegment(value: 2, label: Text('2')),
                ButtonSegment(value: 3, label: Text('3')),
              ],
              selected: {_practiceEnds},
              onSelectionChanged: (selection) =>
                  setState(() => _practiceEnds = selection.first),
            ),
            if (_practiceEnds > 0) ...[
              const SizedBox(height: 12),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 3,
                    label: Text('3 arrows / practice end'),
                  ),
                  ButtonSegment(
                    value: 6,
                    label: Text('6 arrows / practice end'),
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
              title: const Text('Line-breaker scoring'),
              subtitle: const Text(
                'WA rules: a shaft touching a line scores the higher '
                'value. Off scores strictly by arrow point.',
              ),
              value: _lineBreaker,
              onChanged: (value) => setState(() => _lineBreaker = value),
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
                    );
                Navigator.of(context).pop();
              },
              child: const Text('Start'),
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
  double _distanceM = 18;
  TargetFace _face = face40Triple;
  int _arrowsPerEnd = 3;
  bool _lineBreaker = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Free practice', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Row(
              children: [
                const Text('Distance'),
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
                const Text('Face'),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<TargetFace>(
                    value: _face,
                    isExpanded: true,
                    items: [
                      for (final face in _faces)
                        DropdownMenuItem(value: face, child: Text(face.name)),
                    ],
                    onChanged: (face) => setState(() => _face = face!),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 3, label: Text('3 arrows / end')),
                ButtonSegment(value: 6, label: Text('6 arrows / end')),
              ],
              selected: {_arrowsPerEnd},
              onSelectionChanged: (selection) =>
                  setState(() => _arrowsPerEnd = selection.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const ValueKey('line-breaker-switch'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Line-breaker scoring'),
              subtitle: const Text(
                'WA rules: a shaft touching a line scores the higher '
                'value. Off scores strictly by arrow point.',
              ),
              value: _lineBreaker,
              onChanged: (value) => setState(() => _lineBreaker = value),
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
                        arrowsPerEnd: _arrowsPerEnd,
                      ),
                      equipment: widget.equipment,
                      lineBreaker: _lineBreaker,
                    );
                Navigator.of(context).pop();
              },
              child: const Text('Start'),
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
    return AlertDialog(
      title: const Text('Add equipment'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const ValueKey('equipment-name'),
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<EquipmentType>(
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
            onChanged: (value) => setState(() => _type = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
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
          child: const Text('Save'),
        ),
      ],
    );
  }
}
