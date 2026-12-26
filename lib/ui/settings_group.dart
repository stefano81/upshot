/// A Material 3 settings group: a small section label above a
/// filled, rounded card holding related controls, thin dividers
/// between tiles. Shared by the settings panel (#46) and the admin
/// screen (#48) so the two surfaces stay in step.
///
/// House rules: tiles keep ListTile's default content padding —
/// its start inset is exactly what [SettingsDivider] aligns to, so
/// do NOT zero it (the flat list's `EdgeInsets.zero` rule died with
/// the flat list); every interactive widget keeps its stable
/// `ValueKey`; non-tile controls (segmented buttons, sliders) sit
/// in [blockPadding] blocks with dividers separating them from
/// neighboring tiles.
library;

import 'package:material_ui/material_ui.dart';

class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    this.label,
    this.onHelp,
    this.helpKey,
    this.helpTooltip,
    required this.children,
  });

  /// The label above the card; null for a bare group (the label is
  /// the app bar's job, e.g. About).
  final String? label;

  /// Optional help action shown beside the label (#139).
  final VoidCallback? onHelp;
  final Key? helpKey;
  final String? helpTooltip;

  final List<Widget> children;

  /// Inset for non-tile control blocks inside a group.
  static const EdgeInsets blockPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 12,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 24, onHelp != null ? 8 : 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(label!, style: theme.textTheme.titleSmall),
                ),
                if (onHelp != null)
                  IconButton(
                    key: helpKey,
                    tooltip: helpTooltip,
                    icon: const Icon(Icons.help_outline),
                    onPressed: onHelp,
                  ),
              ],
            ),
          )
        else
          const SizedBox(height: 16),
        Card.filled(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

/// The divider between tiles inside a group — indented to the
/// tile's text so the group reads as one container.
class SettingsDivider extends StatelessWidget {
  const SettingsDivider({super.key});

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, indent: 16, endIndent: 16);
}
