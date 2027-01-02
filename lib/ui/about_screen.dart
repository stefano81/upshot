/// The About screen (#46): the build identity and the project home,
/// pushed from the settings panel's About entry — out of the panel
/// itself, which is for settings. #47 added the people (authors from
/// the git history), the license, and the support entry. The link
/// rows carry brand marks (assets/icons/), and the version row hides
/// the dev easter egg: six taps shoot an indoor end.
library;

import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app_info.dart';
import '../l10n/app_localizations.dart';
import 'settings_group.dart';
import 'system_insets.dart';

/// A brand mark from assets/icons/ (provenance in that directory's
/// README), tinted by the surrounding [IconTheme] — the same
/// contract as [EquipmentTypeIcon].
class _BrandIcon extends StatelessWidget {
  const _BrandIcon(this.asset, {super.key});

  final String asset;

  @override
  Widget build(BuildContext context) {
    final color = IconTheme.of(context).color;
    return SvgPicture.asset(
      asset,
      width: 24,
      height: 24,
      colorFilter: color == null
          ? null
          : ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}

/// The faces an arrow can score: a miss, 1–10, and the inner ten.
/// X counts 10 — the domain's own value rule.
const List<String> _arrowFaces = [
  'M',
  '1',
  '2',
  '3',
  '4',
  '5',
  '6',
  '7',
  '8',
  '9',
  '10',
  'X',
];

/// Six arrows — an indoor end.
const int _arrowsPerEnd = 6;

class AboutScreen extends ConsumerStatefulWidget {
  const AboutScreen({super.key});

  @override
  ConsumerState<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends ConsumerState<AboutScreen> {
  final List<String> _arrows = [];
  final Random _random = Random();

  /// The dev easter egg: each tap of the version row shoots one
  /// arrow; the sixth completes an end and scores it. Deliberately
  /// not localized — the joke is for the devs, and a pun
  /// machine-translated into thirteen locales stops being one.
  void _shootArrow() {
    setState(() {
      _arrows.add(_arrowFaces[_random.nextInt(_arrowFaces.length)]);
    });
    if (_arrows.length < _arrowsPerEnd) {
      return;
    }
    final total = _arrows.map(_arrowScore).reduce((a, b) => a + b);
    final faces = _arrows.join(' · ');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        key: const ValueKey('about-easter-egg'),
        content: Text('🎯 End complete: $faces = $total. ${_verdict(total)}'),
      ),
    );
    setState(_arrows.clear);
  }

  int _arrowScore(String face) => switch (face) {
    'X' => 10,
    'M' => 0,
    _ => int.parse(face),
  };

  String _verdict(int total) {
    if (total == 60) {
      return 'A perfect end, by tapping. '
          'The recognition engine is nervous.';
    }
    if (total < 20) {
      return 'Even the debug-signed builds shoot straighter.';
    }
    return 'The recognition engine is unimpressed.';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.aboutTitle)),
      body: ListView(
        padding: withSystemBottomInset(
          context,
          const EdgeInsets.only(bottom: 16),
        ),
        children: [
          SettingsSection(
            children: [
              // The build identity — CI bakes the tag and run number
              // into it — so a tester's report names the exact build.
              // Six taps shoot an end (the dev easter egg).
              ListTile(
                key: const ValueKey('version-row'),
                title: Text(l10n.versionTitle),
                subtitle: ref
                    .watch(packageInfoProvider)
                    .maybeWhen(
                      data: (info) => Text(appVersionString(info)),
                      orElse: () => const SizedBox.shrink(),
                    ),
                onTap: _shootArrow,
              ),
              const SettingsDivider(),
              // The project is open source; About says where it
              // lives.
              ListTile(
                key: const ValueKey('source-code-row'),
                leading: const _BrandIcon(
                  'assets/icons/logo_github.svg',
                  key: ValueKey('logo-github'),
                ),
                title: Text(l10n.sourceCodeTitle),
                subtitle: const Text('github.com/stefano81/upshot'),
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
              // The club behind the app's mark — its own coin,
              // traced from the club's reference image
              // (assets/icons/millennium_archers.svg).
              ListTile(
                key: const ValueKey('about-acknowledgement'),
                leading: SvgPicture.asset(
                  'assets/icons/millennium_archers.svg',
                  width: 40,
                  height: 40,
                ),
                title: Text(l10n.aboutAcknowledgement),
                onTap: () => launchUrl(
                  Uri.parse(millenniumArchersUrl),
                  mode: LaunchMode.externalApplication,
                ),
              ),
              const SettingsDivider(),
              ListTile(
                key: const ValueKey('about-license'),
                leading: const _BrandIcon(
                  'assets/icons/logo_gnu.svg',
                  key: ValueKey('logo-gnu'),
                ),
                title: Text(l10n.aboutLicenseTitle),
                subtitle: const Text('GNU GPL v3'),
              ),
              const SettingsDivider(),
              // The support entry — GitHub Sponsors; the URL goes
              // live when the operator creates the campaign (#47).
              ListTile(
                key: const ValueKey('about-support'),
                leading: const _BrandIcon(
                  'assets/icons/logo_sponsors.svg',
                  key: ValueKey('logo-sponsors'),
                ),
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
