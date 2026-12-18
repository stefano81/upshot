/// The About screen (#46): the build identity and the project home,
/// pushed from the settings panel's About entry — out of the panel
/// itself, which is for settings. #47 adds the people (authors from
/// the git history), the license, and the support entry.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../l10n/app_localizations.dart';
import 'settings_group.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          SettingsSection(
            children: [
              // The build identity — CI bakes the tag and run number
              // into it — so a tester's report names the exact build.
              ListTile(
                key: const ValueKey('version-row'),
                title: Text(l10n.versionTitle),
                subtitle: ref
                    .watch(packageInfoProvider)
                    .maybeWhen(
                      data: (info) => Text(appVersionString(info)),
                      orElse: () => const SizedBox.shrink(),
                    ),
              ),
              const SettingsDivider(),
              // The project is open source; About says where it
              // lives.
              ListTile(
                key: const ValueKey('source-code-row'),
                title: Text(l10n.sourceCodeTitle),
                subtitle: const Text('github.com/stefano81/archery-scorer'),
                onTap: () => launchUrl(
                  Uri.parse(sourceRepoUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
          SettingsSection(
            children: [
              // The people, from the git history — names are proper
              // nouns and stay as-is.
              ListTile(
                key: const ValueKey('about-authors'),
                title: Text(l10n.aboutAuthorsTitle),
                subtitle: const Text('Stefano Braghin, Fabio Lorenzi'),
              ),
              const SettingsDivider(),
              ListTile(
                key: const ValueKey('about-license'),
                title: Text(l10n.aboutLicenseTitle),
                subtitle: const Text('GNU GPL v3'),
              ),
              const SettingsDivider(),
              // The support entry — GitHub Sponsors; the URL goes
              // live when the operator creates the campaign (#47).
              ListTile(
                key: const ValueKey('about-support'),
                title: Text(l10n.aboutSupportTitle),
                subtitle: const Text('GitHub Sponsors'),
                onTap: () => launchUrl(
                  Uri.parse(sponsorsUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
