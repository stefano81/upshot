import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'app_localizations.dart';

export 'app_localizations.dart' show AppLocalizations;

/// The app's full localizations delegate set: the generated
/// [AppLocalizations] plus material_ui's global delegates.
///
/// Not [AppLocalizations.localizationsDelegates]: the generated list
/// carries flutter_localizations' `GlobalMaterialLocalizations`,
/// whose values do not satisfy material_ui's own
/// MaterialLocalizations type — English only ever worked through
/// the framework's built-in default-locale fallback. material_ui's
/// [GlobalMaterialLocalizations.delegates] is the matching set.
const List<LocalizationsDelegate<dynamic>> appLocalizationDelegates = [
  AppLocalizations.delegate,
  ...GlobalMaterialLocalizations.delegates,
];

/// The supported locales with English pinned first: it is the
/// app's fallback language. Flutter's basicLocaleListResolution
/// falls back to the FIRST supported locale when the device
/// locale matches none, and the generated list is alphabetical —
/// Czech first — so without this reorder any unsupported device
/// locale (Korean, Japanese, …) would come up Czech. The app
/// should meet its users in English, not in a language neither
/// of them chose.
final List<Locale> appSupportedLocales = [
  const Locale('en'),
  ...AppLocalizations.supportedLocales.where(
    (locale) => locale.languageCode != 'en',
  ),
];
