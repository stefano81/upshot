/// Plain-language help for the two photo-scoring stages (#139),
/// shared by Settings and the photo-calibration flow. The concepts
/// come first; the algorithm names live in a collapsed technical
/// section for readers who want them.
library;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

Future<void> showPhotoScoringHelp(BuildContext context) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.photoHelpTitle),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.photoHelpIntro),
              const SizedBox(height: 16),
              Text(
                l10n.photoHelpAlignmentTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(l10n.photoHelpAlignmentBody),
              const SizedBox(height: 16),
              Text(
                l10n.photoHelpImpactTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(l10n.photoHelpImpactBody),
              const SizedBox(height: 16),
              Text(
                l10n.photoHelpManualTitle,
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              Text(l10n.photoHelpManualBody),
              const SizedBox(height: 8),
              ExpansionTile(
                key: const ValueKey('photo-help-technical'),
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text(l10n.photoHelpTechnicalTitle),
                children: [
                  Text(
                    l10n.engineDescription,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.engineAiDescription,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.calibrationDescription,
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.calibrationNeuralNote,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(l10n.close),
        ),
      ],
    ),
  );
}
