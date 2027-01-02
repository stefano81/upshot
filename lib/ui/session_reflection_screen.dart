/// Session reflection screen / form widget.
library;

import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../db/repository.dart';
import '../domain/session_reflection.dart';
import '../l10n/app_localizations.dart';
import 'session_controller.dart';
import 'system_insets.dart';

class SessionReflectionScreen extends StatefulWidget {
  const SessionReflectionScreen({
    super.key,
    required this.sessionId,
    required this.repository,
  });

  final String sessionId;
  final SessionRepository repository;

  @override
  State<SessionReflectionScreen> createState() =>
      _SessionReflectionScreenState();
}

class _SessionReflectionScreenState extends State<SessionReflectionScreen> {
  bool _loading = true;
  bool _loadFailed = false;
  bool _saving = false;
  ReflectionFeeling? _feeling;
  ReflectionFitness? _fitness;
  ReflectionFocus? _mainFocus;
  final _focusDetailsController = TextEditingController();
  ReflectionProgress? _progress;
  final _wentWellController = TextEditingController();
  final _improvedController = TextEditingController();
  final _notesController = TextEditingController();
  DateTime? _createdAt;

  @override
  void initState() {
    super.initState();
    unawaited(_loadReflection());
  }

  Future<void> _loadReflection() async {
    try {
      final existing = await widget.repository.loadSessionReflection(
        widget.sessionId,
      );
      if (!mounted) return;
      setState(() {
        if (existing != null) {
          _feeling = existing.feeling;
          _fitness = existing.fitness;
          _mainFocus = existing.mainFocus;
          _focusDetailsController.text = existing.focusDetails ?? '';
          _progress = existing.progress;
          _wentWellController.text = existing.whatWentWell ?? '';
          _improvedController.text = existing.whatCouldBeImproved ?? '';
          _notesController.text = existing.notes ?? '';
          _createdAt = existing.createdAt;
        }
        _loading = false;
        _loadFailed = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadFailed = true;
      });
    }
  }

  Future<void> _retryLoad() {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    return _loadReflection();
  }

  @override
  void dispose() {
    _focusDetailsController.dispose();
    _wentWellController.dispose();
    _improvedController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final now = DateTime.now();
    final reflection = SessionReflection(
      sessionId: widget.sessionId,
      feeling: _feeling,
      fitness: _fitness,
      mainFocus: _mainFocus,
      focusDetails: _focusDetailsController.text.trim().isEmpty
          ? null
          : _focusDetailsController.text.trim(),
      progress: _progress,
      whatWentWell: _wentWellController.text.trim().isEmpty
          ? null
          : _wentWellController.text.trim(),
      whatCouldBeImproved: _improvedController.text.trim().isEmpty
          ? null
          : _improvedController.text.trim(),
      notes: _notesController.text.trim().isEmpty
          ? null
          : _notesController.text.trim(),
      createdAt: _createdAt ?? now,
      modifiedAt: now,
    );

    try {
      await widget.repository.saveSessionReflection(reflection);
      if (mounted) Navigator.of(context).pop(true);
    } on Object {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.sessionReflectionSaveFailed,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.sessionReflectionTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_loadFailed) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.sessionReflectionTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  l10n.sessionReflectionLoadFailed,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _retryLoad,
                  icon: const Icon(Icons.refresh),
                  label: Text(l10n.retry),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sessionReflectionTitle),
        actions: [
          TextButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l10n.saveReflection),
          ),
        ],
      ),
      body: ListView(
        padding: withSystemBottomInset(context, const EdgeInsets.all(16)),
        children: [
          Text(
            l10n.sessionReflectionOptionalNote,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),

          // 1. Feeling
          Text(
            l10n.reflectionFeelingTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _feelingChip(
                '😄 ${l10n.reflectionFeelingGreat}',
                ReflectionFeeling.great,
              ),
              _feelingChip(
                '🙂 ${l10n.reflectionFeelingGood}',
                ReflectionFeeling.good,
              ),
              _feelingChip(
                '😐 ${l10n.reflectionFeelingOkay}',
                ReflectionFeeling.okay,
              ),
              _feelingChip(
                '😞 ${l10n.reflectionFeelingBad}',
                ReflectionFeeling.bad,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 2. Fitness / Energy
          Text(
            l10n.reflectionFitnessTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _fitnessChip(
                '⚡ ${l10n.reflectionFitnessHigh}',
                ReflectionFitness.high,
              ),
              _fitnessChip(
                '💪 ${l10n.reflectionFitnessGood}',
                ReflectionFitness.good,
              ),
              _fitnessChip(
                '😓 ${l10n.reflectionFitnessLow}',
                ReflectionFitness.low,
              ),
              _fitnessChip(
                '🥱 ${l10n.reflectionFitnessExhausted}',
                ReflectionFitness.exhausted,
              ),
            ],
          ),
          const SizedBox(height: 24),

          // 3. Main Focus
          Text(
            l10n.reflectionFocusTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _focusChip(
                l10n.reflectionFocusTechnique,
                ReflectionFocus.technique,
              ),
              _focusChip(
                l10n.reflectionFocusConsistency,
                ReflectionFocus.consistency,
              ),
              _focusChip(
                l10n.reflectionFocusMental,
                ReflectionFocus.mentalFocus,
              ),
              _focusChip(
                l10n.reflectionFocusScoring,
                ReflectionFocus.scoringPerformance,
              ),
              _focusChip(
                l10n.reflectionFocusPhysical,
                ReflectionFocus.physicalTraining,
              ),
              _focusChip(l10n.reflectionFocusOther, ReflectionFocus.other),
            ],
          ),
          const SizedBox(height: 16),

          // Focus Details
          TextField(
            controller: _focusDetailsController,
            decoration: InputDecoration(
              labelText: l10n.reflectionFocusDetailsLabel,
              border: const OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
          const SizedBox(height: 24),

          // 4. Progress
          Text(
            l10n.reflectionProgressTitle,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _progressChip(l10n.reflectionProgressYes, ReflectionProgress.yes),
              _progressChip(
                l10n.reflectionProgressSome,
                ReflectionProgress.some,
              ),
              _progressChip(l10n.reflectionProgressNo, ReflectionProgress.no),
            ],
          ),
          const SizedBox(height: 24),

          // 5. What went well
          TextField(
            controller: _wentWellController,
            decoration: InputDecoration(
              labelText: l10n.reflectionWentWellTitle,
              border: const OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 20),

          // 6. What could be improved
          TextField(
            controller: _improvedController,
            decoration: InputDecoration(
              labelText: l10n.reflectionImprovedTitle,
              border: const OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 20),

          // 7. Notes
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: l10n.reflectionNotesTitle,
              border: const OutlineInputBorder(),
            ),
            maxLines: 3,
          ),
          const SizedBox(height: 32),

          ElevatedButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check),
            label: Text(l10n.saveReflection),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _feelingChip(String label, ReflectionFeeling feeling) {
    final selected = _feeling == feeling;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (val) {
        setState(() {
          _feeling = val ? feeling : null;
        });
      },
    );
  }

  Widget _fitnessChip(String label, ReflectionFitness fitness) {
    final selected = _fitness == fitness;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (val) {
        setState(() {
          _fitness = val ? fitness : null;
        });
      },
    );
  }

  Widget _focusChip(String label, ReflectionFocus focus) {
    final selected = _mainFocus == focus;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (val) {
        setState(() {
          _mainFocus = val ? focus : null;
        });
      },
    );
  }

  Widget _progressChip(String label, ReflectionProgress progress) {
    final selected = _progress == progress;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      onSelected: (val) {
        setState(() {
          _progress = val ? progress : null;
        });
      },
    );
  }
}

String? reflectionFeelingLabel(
  AppLocalizations l10n,
  ReflectionFeeling? feeling,
) {
  return switch (feeling) {
    ReflectionFeeling.great => '😄 ${l10n.reflectionFeelingGreat}',
    ReflectionFeeling.good => '🙂 ${l10n.reflectionFeelingGood}',
    ReflectionFeeling.okay => '😐 ${l10n.reflectionFeelingOkay}',
    ReflectionFeeling.bad => '😞 ${l10n.reflectionFeelingBad}',
    null => null,
  };
}

String? reflectionFitnessLabel(
  AppLocalizations l10n,
  ReflectionFitness? fitness,
) {
  return switch (fitness) {
    ReflectionFitness.high => '⚡ ${l10n.reflectionFitnessHigh}',
    ReflectionFitness.good => '💪 ${l10n.reflectionFitnessGood}',
    ReflectionFitness.low => '😓 ${l10n.reflectionFitnessLow}',
    ReflectionFitness.exhausted => '🥱 ${l10n.reflectionFitnessExhausted}',
    null => null,
  };
}

String? reflectionFocusLabel(AppLocalizations l10n, ReflectionFocus? focus) {
  return switch (focus) {
    ReflectionFocus.technique => l10n.reflectionFocusTechnique,
    ReflectionFocus.consistency => l10n.reflectionFocusConsistency,
    ReflectionFocus.mentalFocus => l10n.reflectionFocusMental,
    ReflectionFocus.scoringPerformance => l10n.reflectionFocusScoring,
    ReflectionFocus.physicalTraining => l10n.reflectionFocusPhysical,
    ReflectionFocus.other => l10n.reflectionFocusOther,
    null => null,
  };
}

String? reflectionProgressLabel(
  AppLocalizations l10n,
  ReflectionProgress? progress,
) {
  return switch (progress) {
    ReflectionProgress.yes => l10n.reflectionProgressYes,
    ReflectionProgress.some => l10n.reflectionProgressSome,
    ReflectionProgress.no => l10n.reflectionProgressNo,
    null => null,
  };
}

/// A low-profile card for a session's recorded reflection that shows a compact preview by default
/// and opens an expandable [DraggableScrollableSheet] summary when clicked or swiped up.
class SessionReflectionCard extends ConsumerWidget {
  const SessionReflectionCard({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final reflectionAsync = ref.watch(sessionReflectionProvider(sessionId));

    return reflectionAsync.when(
      data: (reflection) {
        if (reflection == null || !reflection.hasData) {
          return SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _openEditScreen(context, ref),
              icon: const Icon(Icons.rate_review_outlined),
              label: Text(l10n.sessionReflectionAddButton),
            ),
          );
        }

        final feeling = reflectionFeelingLabel(l10n, reflection.feeling);
        final focus = reflectionFocusLabel(l10n, reflection.mainFocus);
        final subtitlePreview = [?feeling, ?focus].join(' · ');

        final theme = Theme.of(context);

        return SizedBox(
          width: double.infinity,
          child: GestureDetector(
            onTap: () => _showSummarySheet(context, ref, reflection),
            onVerticalDragUpdate: (details) {
              if (details.delta.dy < -5) {
                _showSummarySheet(context, ref, reflection);
              }
            },
            child: Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: () => _showSummarySheet(context, ref, reflection),
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.rate_review,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              l10n.sessionReflectionTitle,
                              style: theme.textTheme.titleSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subtitlePreview.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                subtitlePreview,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.expand_less_rounded,
                        size: 20,
                        color: theme.colorScheme.outline,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => Row(
        children: [
          Expanded(child: Text(l10n.sessionReflectionLoadFailed)),
          TextButton(
            onPressed: () =>
                ref.invalidate(sessionReflectionProvider(sessionId)),
            child: Text(l10n.retry),
          ),
        ],
      ),
    );
  }

  void _openEditScreen(BuildContext context, WidgetRef ref) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => SessionReflectionScreen(
          sessionId: sessionId,
          repository: ref.read(repositoryProvider),
        ),
      ),
    );
  }

  void _showSummarySheet(
    BuildContext context,
    WidgetRef ref,
    SessionReflection reflection,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final outerContext = context;

    final feeling = reflectionFeelingLabel(l10n, reflection.feeling);
    final fitness = reflectionFitnessLabel(l10n, reflection.fitness);
    final focus = reflectionFocusLabel(l10n, reflection.mainFocus);
    final progress = reflectionProgressLabel(l10n, reflection.progress);

    final chips = <String>[
      ?feeling,
      ?fitness,
      ?focus,
      if (progress != null) l10n.reflectionProgressSummary(progress),
    ];

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.5,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: withSystemBottomInset(context, const EdgeInsets.all(20)),
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Icon(Icons.rate_review, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.sessionReflectionTitle,
                        style: theme.textTheme.titleLarge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        _openEditScreen(outerContext, ref);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: Text(l10n.sessionReflectionEditButton),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (chips.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final chip in chips)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            chip,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (reflection.focusDetails != null &&
                    reflection.focusDetails!.trim().isNotEmpty) ...[
                  Text(
                    reflection.focusDetails!.trim(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (reflection.whatWentWell != null &&
                    reflection.whatWentWell!.trim().isNotEmpty) ...[
                  _ReflectionTextSection(
                    title: l10n.reflectionWentWellTitle,
                    content: reflection.whatWentWell!.trim(),
                  ),
                  const SizedBox(height: 12),
                ],
                if (reflection.whatCouldBeImproved != null &&
                    reflection.whatCouldBeImproved!.trim().isNotEmpty) ...[
                  _ReflectionTextSection(
                    title: l10n.reflectionImprovedTitle,
                    content: reflection.whatCouldBeImproved!.trim(),
                  ),
                  const SizedBox(height: 12),
                ],
                if (reflection.notes != null &&
                    reflection.notes!.trim().isNotEmpty) ...[
                  _ReflectionTextSection(
                    title: l10n.reflectionNotesTitle,
                    content: reflection.notes!.trim(),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _ReflectionTextSection extends StatelessWidget {
  const _ReflectionTextSection({required this.title, required this.content});

  final String title;
  final String content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(content, style: theme.textTheme.bodyMedium),
      ],
    );
  }
}
