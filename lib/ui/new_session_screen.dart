import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/equipment.dart';
import '../domain/rounds.dart';
import '../domain/scoring_session.dart';
import '../domain/target_face.dart';
import 'session_controller.dart';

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

  @override
  Widget build(BuildContext context) {
    final profiles = ref.watch(equipmentProfilesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('New session')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Equipment', style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          DropdownButtonFormField<EquipmentProfile?>(
            initialValue: _equipment,
            isExpanded: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: [
              const DropdownMenuItem<EquipmentProfile?>(
                value: null,
                child: Text('None'),
              ),
              for (final profile in profiles)
                DropdownMenuItem(value: profile, child: Text(profile.name)),
            ],
            onChanged: (profile) => setState(() => _equipment = profile),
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
            leading: const Icon(Icons.adjust),
            title: const Text('Free practice'),
            subtitle: const Text('Ends of 3 or 6 arrows, any distance'),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              builder: (context) => _FreePracticeSheet(equipment: _equipment),
            ),
          ),
        ],
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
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
                ButtonSegment(value: 3, label: Text('3 arrows / practice end')),
                ButtonSegment(value: 6, label: Text('6 arrows / practice end')),
              ],
              selected: {_practiceArrowsPerEnd},
              onSelectionChanged: (selection) =>
                  setState(() => _practiceArrowsPerEnd = selection.first),
            ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              ref
                  .read(sessionProvider.notifier)
                  .startRound(
                    widget.round,
                    equipment: widget.equipment,
                    practiceEnds: _practiceEnds,
                    practiceArrowsPerEnd: _practiceArrowsPerEnd,
                  );
              Navigator.of(context).pop();
            },
            child: const Text('Start'),
          ),
        ],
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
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
          const SizedBox(height: 16),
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
                  );
              Navigator.of(context).pop();
            },
            child: const Text('Start'),
          ),
        ],
      ),
    );
  }
}
