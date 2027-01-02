import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_cs.dart';
import 'app_localizations_de.dart';
import 'app_localizations_el.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_ga.dart';
import 'app_localizations_hu.dart';
import 'app_localizations_it.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pl.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('cs'),
    Locale('de'),
    Locale('el'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('ga'),
    Locale('hu'),
    Locale('it'),
    Locale('nl'),
    Locale('pl'),
    Locale('pt'),
    Locale('pt', 'BR'),
    Locale('tr'),
  ];

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @versionTitle.
  ///
  /// In en, this message translates to:
  /// **'Version'**
  String get versionTitle;

  /// No description provided for @sourceCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Source code'**
  String get sourceCodeTitle;

  /// No description provided for @engineDescription.
  ///
  /// In en, this message translates to:
  /// **'Hybrid (default): runs Peak and AI together and merges duplicate impacts, boosting consensus. Peak: disk-template matching. Holes: OpenCV where the native library is available, the pure-Dart engine elsewhere.'**
  String get engineDescription;

  /// Impact-detection engine segment label; the description carries the experimental marker.
  ///
  /// In en, this message translates to:
  /// **'AI'**
  String get engineAiLabel;

  /// No description provided for @engineAiDescription.
  ///
  /// In en, this message translates to:
  /// **'AI: the compact AnyUp-taught neural engine — experimental. Trained on synthetic faces; on real photos it trails the incumbent in the current proxy eval, so every proposal needs confirmation.'**
  String get engineAiDescription;

  /// No description provided for @photoHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Photo scoring help'**
  String get photoHelpTitle;

  /// No description provided for @photoHelpIntro.
  ///
  /// In en, this message translates to:
  /// **'Photo scoring is optional. Manual scoring works the same whether or not you use a photo.'**
  String get photoHelpIntro;

  /// No description provided for @photoHelpAlignmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Face alignment'**
  String get photoHelpAlignmentTitle;

  /// No description provided for @photoHelpAlignmentBody.
  ///
  /// In en, this message translates to:
  /// **'Finds the target\'s rings in the photo so your taps and any detected impacts map to the right score. If automatic alignment is not confident, tap the four ring extremes yourself. You can recalibrate at any time.'**
  String get photoHelpAlignmentBody;

  /// No description provided for @photoHelpImpactTitle.
  ///
  /// In en, this message translates to:
  /// **'Impact detection'**
  String get photoHelpImpactTitle;

  /// No description provided for @photoHelpImpactBody.
  ///
  /// In en, this message translates to:
  /// **'Proposes arrow holes in the aligned photo. You confirm, move, or dismiss every proposal; nothing is scored without your confirmation. If detection fails, keep scoring manually.'**
  String get photoHelpImpactBody;

  /// No description provided for @photoHelpManualTitle.
  ///
  /// In en, this message translates to:
  /// **'Manual paths'**
  String get photoHelpManualTitle;

  /// No description provided for @photoHelpManualBody.
  ///
  /// In en, this message translates to:
  /// **'Manual scoring, manual calibration, and correcting proposals are supported paths, not error states.'**
  String get photoHelpManualBody;

  /// No description provided for @photoHelpTechnicalTitle.
  ///
  /// In en, this message translates to:
  /// **'Impact-detection engines'**
  String get photoHelpTechnicalTitle;

  /// No description provided for @helpTooltip.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpTooltip;

  /// No description provided for @unitsTitle.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get unitsTitle;

  /// No description provided for @unitsImperial.
  ///
  /// In en, this message translates to:
  /// **'Imperial'**
  String get unitsImperial;

  /// No description provided for @unitsMetric.
  ///
  /// In en, this message translates to:
  /// **'Metric'**
  String get unitsMetric;

  /// No description provided for @unitsDescription.
  ///
  /// In en, this message translates to:
  /// **'How measurements are shown (equipment specs: draw weight, draw length, …). Stored values never change when you switch.'**
  String get unitsDescription;

  /// No description provided for @themeTitle.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get themeTitle;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @themeDescription.
  ///
  /// In en, this message translates to:
  /// **'How the app looks: light, dark, or following the system setting.'**
  String get themeDescription;

  /// No description provided for @lensSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Magnifier'**
  String get lensSizeTitle;

  /// No description provided for @lensSizeSmall.
  ///
  /// In en, this message translates to:
  /// **'Small'**
  String get lensSizeSmall;

  /// No description provided for @lensSizeMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get lensSizeMedium;

  /// No description provided for @lensSizeLarge.
  ///
  /// In en, this message translates to:
  /// **'Large'**
  String get lensSizeLarge;

  /// No description provided for @lensSizeExtraLarge.
  ///
  /// In en, this message translates to:
  /// **'Extra large'**
  String get lensSizeExtraLarge;

  /// No description provided for @lensSizeDescription.
  ///
  /// In en, this message translates to:
  /// **'How large the magnifier circle is while placing arrows with a long press.'**
  String get lensSizeDescription;

  /// No description provided for @lensReadoutTitle.
  ///
  /// In en, this message translates to:
  /// **'Score preview'**
  String get lensReadoutTitle;

  /// No description provided for @lensReadoutDescription.
  ///
  /// In en, this message translates to:
  /// **'While placing arrows with the magnifier, show the score a release will enter.'**
  String get lensReadoutDescription;

  /// No description provided for @impactMarkerSizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Equivalent arrow shaft size'**
  String get impactMarkerSizeTitle;

  /// No description provided for @impactMarkerSizeValue.
  ///
  /// In en, this message translates to:
  /// **'{value} mm'**
  String impactMarkerSizeValue(String value);

  /// No description provided for @impactMarkerSizeDescription.
  ///
  /// In en, this message translates to:
  /// **'Impact-marker size when the session\'s equipment has no measured arrow diameter. Common sizes: 4, 5, 6 and 6.5 mm; large aluminum/indoor shafts reach 10.7 mm.'**
  String get impactMarkerSizeDescription;

  /// No description provided for @impactMarkerSizeReset.
  ///
  /// In en, this message translates to:
  /// **'Reset to 6.0 mm'**
  String get impactMarkerSizeReset;

  /// No description provided for @fieldArrowDiameter.
  ///
  /// In en, this message translates to:
  /// **'Arrow diameter'**
  String get fieldArrowDiameter;

  /// No description provided for @languageTitle.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageLabel;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// No description provided for @recordRecognitionTitle.
  ///
  /// In en, this message translates to:
  /// **'Record recognition data'**
  String get recordRecognitionTitle;

  /// No description provided for @recordRecognitionDescription.
  ///
  /// In en, this message translates to:
  /// **'Stores each recognition run — the proposals and your corrections — as a local JSON sidecar next to the photo, to improve recognition. Never uploaded; export via the photo viewer. Off by default.'**
  String get recordRecognitionDescription;

  /// No description provided for @recognitionDataSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Recognition data'**
  String get recognitionDataSectionTitle;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @newSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'New session'**
  String get newSessionTitle;

  /// No description provided for @newSessionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Rounds and free practice'**
  String get newSessionSubtitle;

  /// No description provided for @equipmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Equipment'**
  String get equipmentTitle;

  /// No description provided for @equipmentEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing set up yet'**
  String get equipmentEmpty;

  /// No description provided for @profileCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} profile} other{{count} profiles}}'**
  String profileCount(int count);

  /// No description provided for @statsTitle.
  ///
  /// In en, this message translates to:
  /// **'Stats'**
  String get statsTitle;

  /// No description provided for @statsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No scored sessions'**
  String get statsEmpty;

  /// No description provided for @sessionCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} session} other{{count} sessions}}'**
  String sessionCount(int count);

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @noSessions.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get noSessions;

  /// No description provided for @emptyHistorySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your scored rounds and practice logs will appear here'**
  String get emptyHistorySubtitle;

  /// No description provided for @lastSessionJustNow.
  ///
  /// In en, this message translates to:
  /// **'last session just now'**
  String get lastSessionJustNow;

  /// No description provided for @lastSessionAgo.
  ///
  /// In en, this message translates to:
  /// **'last session {timeAgo} ago'**
  String lastSessionAgo(String timeAgo);

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count} h'**
  String timeAgoHours(int count);

  /// No description provided for @timeAgoDays.
  ///
  /// In en, this message translates to:
  /// **'{count} d'**
  String timeAgoDays(int count);

  /// No description provided for @timeAgoWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count} w'**
  String timeAgoWeeks(int count);

  /// No description provided for @timeAgoMonths.
  ///
  /// In en, this message translates to:
  /// **'{count} mo'**
  String timeAgoMonths(int count);

  /// No description provided for @timeAgoYears.
  ///
  /// In en, this message translates to:
  /// **'{count} y'**
  String timeAgoYears(int count);

  /// No description provided for @firstRunHint.
  ///
  /// In en, this message translates to:
  /// **'Start here: pick a round, or free practice to just shoot.'**
  String get firstRunHint;

  /// No description provided for @firstRunHintTitle.
  ///
  /// In en, this message translates to:
  /// **'Start your first session'**
  String get firstRunHintTitle;

  /// No description provided for @firstRunHintAction.
  ///
  /// In en, this message translates to:
  /// **'Start a session'**
  String get firstRunHintAction;

  /// No description provided for @deleteSession.
  ///
  /// In en, this message translates to:
  /// **'Delete session'**
  String get deleteSession;

  /// No description provided for @groupingStats.
  ///
  /// In en, this message translates to:
  /// **'Grouping stats'**
  String get groupingStats;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @historyResume.
  ///
  /// In en, this message translates to:
  /// **'resume'**
  String get historyResume;

  /// No description provided for @historyIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Incomplete'**
  String get historyIncomplete;

  /// No description provided for @historyPracticeOnly.
  ///
  /// In en, this message translates to:
  /// **'Practice only'**
  String get historyPracticeOnly;

  /// No description provided for @historyProgress.
  ///
  /// In en, this message translates to:
  /// **'{scored}/{declared} arrows'**
  String historyProgress(int scored, int declared);

  /// No description provided for @deleteDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete session?'**
  String get deleteDialogTitle;

  /// No description provided for @deleteDialogBody.
  ///
  /// In en, this message translates to:
  /// **'\"{title}\" will be removed for good, photos included.'**
  String deleteDialogBody(String title);

  /// No description provided for @deleteEquipmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete equipment?'**
  String get deleteEquipmentTitle;

  /// No description provided for @deleteEquipmentBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" will be removed for good.'**
  String deleteEquipmentBody(String name);

  /// No description provided for @deleteEquipmentReferencedBody.
  ///
  /// In en, this message translates to:
  /// **'\"{name}\" was used by {count, plural, one{{count} session} other{{count} sessions}}. Those sessions keep their scores and dates, shown without an equipment tag.'**
  String deleteEquipmentReferencedBody(String name, int count);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @pointsShort.
  ///
  /// In en, this message translates to:
  /// **'{total} pts'**
  String pointsShort(int total);

  /// No description provided for @xCountShort.
  ///
  /// In en, this message translates to:
  /// **'X {count}'**
  String xCountShort(int count);

  /// No description provided for @avgShort.
  ///
  /// In en, this message translates to:
  /// **'avg {value}'**
  String avgShort(String value);

  /// No description provided for @arrowsShort.
  ///
  /// In en, this message translates to:
  /// **'{count} arrows'**
  String arrowsShort(int count);

  /// No description provided for @withEquipmentSetup.
  ///
  /// In en, this message translates to:
  /// **'with {name} · {setup}'**
  String withEquipmentSetup(String name, String setup);

  /// No description provided for @groupingWholeSession.
  ///
  /// In en, this message translates to:
  /// **'Grouping — whole session'**
  String get groupingWholeSession;

  /// No description provided for @needPositions.
  ///
  /// In en, this message translates to:
  /// **'Fewer than two positioned arrows. Score by tapping the target (or on the end photo) to collect positions.'**
  String get needPositions;

  /// No description provided for @medianRadius.
  ///
  /// In en, this message translates to:
  /// **'Median radius'**
  String get medianRadius;

  /// No description provided for @meanRadius.
  ///
  /// In en, this message translates to:
  /// **'Mean radius'**
  String get meanRadius;

  /// No description provided for @extremeSpread.
  ///
  /// In en, this message translates to:
  /// **'Extreme spread'**
  String get extremeSpread;

  /// No description provided for @groupCenter.
  ///
  /// In en, this message translates to:
  /// **'Group center'**
  String get groupCenter;

  /// No description provided for @offsetRight.
  ///
  /// In en, this message translates to:
  /// **'{value} cm right'**
  String offsetRight(String value);

  /// No description provided for @offsetLeft.
  ///
  /// In en, this message translates to:
  /// **'{value} cm left'**
  String offsetLeft(String value);

  /// No description provided for @offsetLow.
  ///
  /// In en, this message translates to:
  /// **'{value} cm low'**
  String offsetLow(String value);

  /// No description provided for @offsetHigh.
  ///
  /// In en, this message translates to:
  /// **'{value} cm high'**
  String offsetHigh(String value);

  /// No description provided for @onCenter.
  ///
  /// In en, this message translates to:
  /// **'on center'**
  String get onCenter;

  /// No description provided for @replaySession.
  ///
  /// In en, this message translates to:
  /// **'Replay session'**
  String get replaySession;

  /// No description provided for @faceViewPoints.
  ///
  /// In en, this message translates to:
  /// **'Points'**
  String get faceViewPoints;

  /// No description provided for @faceViewGrouping.
  ///
  /// In en, this message translates to:
  /// **'Grouping'**
  String get faceViewGrouping;

  /// No description provided for @faceViewDensity.
  ///
  /// In en, this message translates to:
  /// **'Density'**
  String get faceViewDensity;

  /// No description provided for @densitySemantics.
  ///
  /// In en, this message translates to:
  /// **'Impact density by spot: the deeper the gold, the more arrows land there'**
  String get densitySemantics;

  /// No description provided for @densityModeOverall.
  ///
  /// In en, this message translates to:
  /// **'Overall'**
  String get densityModeOverall;

  /// No description provided for @densityModePerSpot.
  ///
  /// In en, this message translates to:
  /// **'Per spot'**
  String get densityModePerSpot;

  /// No description provided for @impactPatterns.
  ///
  /// In en, this message translates to:
  /// **'Impact patterns'**
  String get impactPatterns;

  /// No description provided for @impactGroupByFaceDistance.
  ///
  /// In en, this message translates to:
  /// **'Face & distance'**
  String get impactGroupByFaceDistance;

  /// No description provided for @impactGroupByFace.
  ///
  /// In en, this message translates to:
  /// **'Face'**
  String get impactGroupByFace;

  /// No description provided for @spotCountLabel.
  ///
  /// In en, this message translates to:
  /// **'{count}-spot'**
  String spotCountLabel(int count);

  /// No description provided for @untaggedEquipment.
  ///
  /// In en, this message translates to:
  /// **'No equipment'**
  String get untaggedEquipment;

  /// No description provided for @impactFirstHalf.
  ///
  /// In en, this message translates to:
  /// **'First half'**
  String get impactFirstHalf;

  /// No description provided for @impactSecondHalf.
  ///
  /// In en, this message translates to:
  /// **'Second half'**
  String get impactSecondHalf;

  /// No description provided for @noEquipment.
  ///
  /// In en, this message translates to:
  /// **'No equipment'**
  String get noEquipment;

  /// No description provided for @perEnd.
  ///
  /// In en, this message translates to:
  /// **'Per end'**
  String get perEnd;

  /// No description provided for @endLabel.
  ///
  /// In en, this message translates to:
  /// **'End {index}'**
  String endLabel(int index);

  /// No description provided for @endMedianSpread.
  ///
  /// In en, this message translates to:
  /// **'median {median} cm · spread {spread} cm'**
  String endMedianSpread(String median, String spread);

  /// No description provided for @replayArrows.
  ///
  /// In en, this message translates to:
  /// **'Arrow {shown} of {total}'**
  String replayArrows(int shown, int total);

  /// No description provided for @replayMedian.
  ///
  /// In en, this message translates to:
  /// **'median {value} cm'**
  String replayMedian(String value);

  /// No description provided for @spotLabel.
  ///
  /// In en, this message translates to:
  /// **'Spot {index}'**
  String spotLabel(int index);

  /// No description provided for @spotShort.
  ///
  /// In en, this message translates to:
  /// **'S{index}'**
  String spotShort(int index);

  /// No description provided for @trendSemantics.
  ///
  /// In en, this message translates to:
  /// **'End-by-end median grouping. Tap to jump to an end.'**
  String get trendSemantics;

  /// No description provided for @pause.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// No description provided for @play.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// No description provided for @replayPosition.
  ///
  /// In en, this message translates to:
  /// **'Replay position'**
  String get replayPosition;

  /// No description provided for @targetFaceSemantics.
  ///
  /// In en, this message translates to:
  /// **'Target face. Tap where the arrow landed to score it.'**
  String get targetFaceSemantics;

  /// No description provided for @statsNoSessions.
  ///
  /// In en, this message translates to:
  /// **'No scored sessions yet'**
  String get statsNoSessions;

  /// No description provided for @statSessions.
  ///
  /// In en, this message translates to:
  /// **'Sessions'**
  String get statSessions;

  /// No description provided for @statArrows.
  ///
  /// In en, this message translates to:
  /// **'Arrows'**
  String get statArrows;

  /// No description provided for @statAvgArrow.
  ///
  /// In en, this message translates to:
  /// **'Avg / arrow'**
  String get statAvgArrow;

  /// No description provided for @avgByDistance.
  ///
  /// In en, this message translates to:
  /// **'Average per arrow by distance'**
  String get avgByDistance;

  /// No description provided for @avgPerArrow.
  ///
  /// In en, this message translates to:
  /// **'avg {value} per arrow'**
  String avgPerArrow(String value);

  /// No description provided for @recognitionAccuracy.
  ///
  /// In en, this message translates to:
  /// **'Recognition accuracy'**
  String get recognitionAccuracy;

  /// No description provided for @engineFaceLabel.
  ///
  /// In en, this message translates to:
  /// **'{engine} · {faceSize}'**
  String engineFaceLabel(String engine, String faceSize);

  /// No description provided for @percentKept.
  ///
  /// In en, this message translates to:
  /// **'{percent}% kept'**
  String percentKept(int percent);

  /// No description provided for @keptCorrected.
  ///
  /// In en, this message translates to:
  /// **'{recognized} kept · {corrected} corrected'**
  String keptCorrected(int recognized, int corrected);

  /// No description provided for @noArrowsYet.
  ///
  /// In en, this message translates to:
  /// **'no arrows yet'**
  String get noArrowsYet;

  /// No description provided for @addEquipment.
  ///
  /// In en, this message translates to:
  /// **'Add equipment'**
  String get addEquipment;

  /// No description provided for @editEquipment.
  ///
  /// In en, this message translates to:
  /// **'Edit equipment'**
  String get editEquipment;

  /// No description provided for @showArchived.
  ///
  /// In en, this message translates to:
  /// **'Show archived'**
  String get showArchived;

  /// No description provided for @noSpecs.
  ///
  /// In en, this message translates to:
  /// **'No specs yet'**
  String get noSpecs;

  /// No description provided for @archivedName.
  ///
  /// In en, this message translates to:
  /// **'{name} (archived)'**
  String archivedName(String name);

  /// No description provided for @copyName.
  ///
  /// In en, this message translates to:
  /// **'{name} (copy)'**
  String copyName(String name);

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @duplicate.
  ///
  /// In en, this message translates to:
  /// **'Duplicate'**
  String get duplicate;

  /// No description provided for @unarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get unarchive;

  /// No description provided for @archive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get archive;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get fieldName;

  /// No description provided for @fieldType.
  ///
  /// In en, this message translates to:
  /// **'Type'**
  String get fieldType;

  /// No description provided for @equipmentTypeRecurve.
  ///
  /// In en, this message translates to:
  /// **'Recurve'**
  String get equipmentTypeRecurve;

  /// No description provided for @equipmentTypeCompound.
  ///
  /// In en, this message translates to:
  /// **'Compound'**
  String get equipmentTypeCompound;

  /// No description provided for @equipmentTypeBarebow.
  ///
  /// In en, this message translates to:
  /// **'Barebow'**
  String get equipmentTypeBarebow;

  /// No description provided for @equipmentTypeTraditional.
  ///
  /// In en, this message translates to:
  /// **'Traditional'**
  String get equipmentTypeTraditional;

  /// No description provided for @equipmentTypeLongbow.
  ///
  /// In en, this message translates to:
  /// **'Longbow'**
  String get equipmentTypeLongbow;

  /// No description provided for @equipmentTypeHistorical.
  ///
  /// In en, this message translates to:
  /// **'Historical'**
  String get equipmentTypeHistorical;

  /// No description provided for @equipmentTypeHorsebow.
  ///
  /// In en, this message translates to:
  /// **'Mongolian horsebow'**
  String get equipmentTypeHorsebow;

  /// No description provided for @equipmentTypeOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get equipmentTypeOther;

  /// No description provided for @sectionBow.
  ///
  /// In en, this message translates to:
  /// **'Bow'**
  String get sectionBow;

  /// No description provided for @sectionAccessories.
  ///
  /// In en, this message translates to:
  /// **'Accessories'**
  String get sectionAccessories;

  /// No description provided for @sectionSightMarks.
  ///
  /// In en, this message translates to:
  /// **'Sight marks'**
  String get sectionSightMarks;

  /// No description provided for @sectionArrows.
  ///
  /// In en, this message translates to:
  /// **'Arrows'**
  String get sectionArrows;

  /// No description provided for @sectionNotes.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get sectionNotes;

  /// No description provided for @fieldRiser.
  ///
  /// In en, this message translates to:
  /// **'Riser'**
  String get fieldRiser;

  /// No description provided for @fieldLimbs.
  ///
  /// In en, this message translates to:
  /// **'Limbs'**
  String get fieldLimbs;

  /// No description provided for @fieldBow.
  ///
  /// In en, this message translates to:
  /// **'Bow'**
  String get fieldBow;

  /// No description provided for @fieldCamType.
  ///
  /// In en, this message translates to:
  /// **'Cam type'**
  String get fieldCamType;

  /// No description provided for @fieldLetOff.
  ///
  /// In en, this message translates to:
  /// **'Let-off'**
  String get fieldLetOff;

  /// No description provided for @fieldConstruction.
  ///
  /// In en, this message translates to:
  /// **'Construction'**
  String get fieldConstruction;

  /// No description provided for @fieldMaterial.
  ///
  /// In en, this message translates to:
  /// **'Material'**
  String get fieldMaterial;

  /// No description provided for @fieldDrawWeight.
  ///
  /// In en, this message translates to:
  /// **'Draw weight'**
  String get fieldDrawWeight;

  /// No description provided for @fieldDrawLength.
  ///
  /// In en, this message translates to:
  /// **'Draw length'**
  String get fieldDrawLength;

  /// No description provided for @fieldBraceHeight.
  ///
  /// In en, this message translates to:
  /// **'Brace height'**
  String get fieldBraceHeight;

  /// No description provided for @fieldTiller.
  ///
  /// In en, this message translates to:
  /// **'Tiller'**
  String get fieldTiller;

  /// No description provided for @fieldStringMaterial.
  ///
  /// In en, this message translates to:
  /// **'String material'**
  String get fieldStringMaterial;

  /// No description provided for @fieldStringStrands.
  ///
  /// In en, this message translates to:
  /// **'String strands'**
  String get fieldStringStrands;

  /// No description provided for @fieldNockingPoint.
  ///
  /// In en, this message translates to:
  /// **'Nocking point'**
  String get fieldNockingPoint;

  /// No description provided for @fieldSight.
  ///
  /// In en, this message translates to:
  /// **'Sight'**
  String get fieldSight;

  /// No description provided for @fieldStabilizers.
  ///
  /// In en, this message translates to:
  /// **'Stabilizers'**
  String get fieldStabilizers;

  /// No description provided for @fieldClicker.
  ///
  /// In en, this message translates to:
  /// **'Clicker'**
  String get fieldClicker;

  /// No description provided for @fieldPlunger.
  ///
  /// In en, this message translates to:
  /// **'Plunger'**
  String get fieldPlunger;

  /// No description provided for @fieldArrowRest.
  ///
  /// In en, this message translates to:
  /// **'Arrow rest'**
  String get fieldArrowRest;

  /// No description provided for @fieldScope.
  ///
  /// In en, this message translates to:
  /// **'Scope'**
  String get fieldScope;

  /// No description provided for @fieldPeepSight.
  ///
  /// In en, this message translates to:
  /// **'Peep sight'**
  String get fieldPeepSight;

  /// No description provided for @fieldReleaseAid.
  ///
  /// In en, this message translates to:
  /// **'Release aid'**
  String get fieldReleaseAid;

  /// No description provided for @fieldShaft.
  ///
  /// In en, this message translates to:
  /// **'Shaft'**
  String get fieldShaft;

  /// No description provided for @fieldSpine.
  ///
  /// In en, this message translates to:
  /// **'Spine'**
  String get fieldSpine;

  /// No description provided for @fieldCutLength.
  ///
  /// In en, this message translates to:
  /// **'Cut length'**
  String get fieldCutLength;

  /// No description provided for @fieldPointType.
  ///
  /// In en, this message translates to:
  /// **'Point type'**
  String get fieldPointType;

  /// No description provided for @fieldPointWeight.
  ///
  /// In en, this message translates to:
  /// **'Point weight'**
  String get fieldPointWeight;

  /// No description provided for @fieldFletching.
  ///
  /// In en, this message translates to:
  /// **'Fletching'**
  String get fieldFletching;

  /// No description provided for @fieldNocks.
  ///
  /// In en, this message translates to:
  /// **'Nocks'**
  String get fieldNocks;

  /// No description provided for @fieldNotes.
  ///
  /// In en, this message translates to:
  /// **'Tuning / setup notes'**
  String get fieldNotes;

  /// No description provided for @fieldDistanceM.
  ///
  /// In en, this message translates to:
  /// **'Distance (m)'**
  String get fieldDistanceM;

  /// No description provided for @fieldElevation.
  ///
  /// In en, this message translates to:
  /// **'Elevation'**
  String get fieldElevation;

  /// No description provided for @fieldWindage.
  ///
  /// In en, this message translates to:
  /// **'Windage'**
  String get fieldWindage;

  /// No description provided for @fieldNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get fieldNote;

  /// No description provided for @removeSightMark.
  ///
  /// In en, this message translates to:
  /// **'Remove sight mark'**
  String get removeSightMark;

  /// No description provided for @addSightMark.
  ///
  /// In en, this message translates to:
  /// **'Add sight mark'**
  String get addSightMark;

  /// No description provided for @handednessRight.
  ///
  /// In en, this message translates to:
  /// **'Right-handed'**
  String get handednessRight;

  /// No description provided for @handednessLeft.
  ///
  /// In en, this message translates to:
  /// **'Left-handed'**
  String get handednessLeft;

  /// No description provided for @equipmentNameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter a name'**
  String get equipmentNameRequired;

  /// No description provided for @validationNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a number'**
  String get validationNumber;

  /// No description provided for @validationWholeNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a whole number'**
  String get validationWholeNumber;

  /// No description provided for @validationPositive.
  ///
  /// In en, this message translates to:
  /// **'Must be greater than 0'**
  String get validationPositive;

  /// No description provided for @validationLetOffRange.
  ///
  /// In en, this message translates to:
  /// **'Enter a value between 0 and 100'**
  String get validationLetOffRange;

  /// No description provided for @validationSightMarkDistance.
  ///
  /// In en, this message translates to:
  /// **'Enter the distance'**
  String get validationSightMarkDistance;

  /// No description provided for @validationSightMarkElevation.
  ///
  /// In en, this message translates to:
  /// **'Enter the elevation'**
  String get validationSightMarkElevation;

  /// No description provided for @sightMarkScaleHint.
  ///
  /// In en, this message translates to:
  /// **'Scale reading'**
  String get sightMarkScaleHint;

  /// No description provided for @manageEquipment.
  ///
  /// In en, this message translates to:
  /// **'Manage equipment'**
  String get manageEquipment;

  /// No description provided for @noneOption.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get noneOption;

  /// No description provided for @roundsTitle.
  ///
  /// In en, this message translates to:
  /// **'Rounds'**
  String get roundsTitle;

  /// No description provided for @outdoorGroup.
  ///
  /// In en, this message translates to:
  /// **'Outdoor'**
  String get outdoorGroup;

  /// No description provided for @indoorGroup.
  ///
  /// In en, this message translates to:
  /// **'Indoor'**
  String get indoorGroup;

  /// No description provided for @roundSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{arrows} arrows · {distance} m'**
  String roundSubtitle(int arrows, int distance);

  /// No description provided for @roundStructureSegment.
  ///
  /// In en, this message translates to:
  /// **'{ends} × {arrowsPerEnd} = {total} arrows · {distance} m · {face}'**
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  );

  /// No description provided for @roundScoringTenZone.
  ///
  /// In en, this message translates to:
  /// **'10-zone'**
  String get roundScoringTenZone;

  /// No description provided for @roundScoringX.
  ///
  /// In en, this message translates to:
  /// **'X ring'**
  String get roundScoringX;

  /// No description provided for @roundScoringSixRing.
  ///
  /// In en, this message translates to:
  /// **'6-ring, X'**
  String get roundScoringSixRing;

  /// No description provided for @roundScoringField.
  ///
  /// In en, this message translates to:
  /// **'6–1, no X'**
  String get roundScoringField;

  /// No description provided for @roundScoringThreeSpot.
  ///
  /// In en, this message translates to:
  /// **'3-spot, 10–6'**
  String get roundScoringThreeSpot;

  /// No description provided for @roundScoringInnerTen.
  ///
  /// In en, this message translates to:
  /// **'inner 10 = 10, outer gold 9'**
  String get roundScoringInnerTen;

  /// No description provided for @roundScoringKoaRecurve.
  ///
  /// In en, this message translates to:
  /// **'X10-X10-10'**
  String get roundScoringKoaRecurve;

  /// No description provided for @roundScoringKoaCompound.
  ///
  /// In en, this message translates to:
  /// **'X10-10-9'**
  String get roundScoringKoaCompound;

  /// No description provided for @roundFormatWa720Recurve.
  ///
  /// In en, this message translates to:
  /// **'The international outdoor 720: recurve\'s long-distance qualification round.'**
  String get roundFormatWa720Recurve;

  /// No description provided for @roundFormatWa720Compound.
  ///
  /// In en, this message translates to:
  /// **'The compound outdoor 720, with 10–5 scoring on the 80 cm six-ring face.'**
  String get roundFormatWa720Compound;

  /// No description provided for @roundFormatWa720Barebow.
  ///
  /// In en, this message translates to:
  /// **'The barebow outdoor 720: 122 cm ten-zone scoring at 50 m.'**
  String get roundFormatWa720Barebow;

  /// No description provided for @roundFormatWa18mRecurve.
  ///
  /// In en, this message translates to:
  /// **'The indoor 18 m round on vertical three-spot faces; each spot scores 10–6.'**
  String get roundFormatWa18mRecurve;

  /// No description provided for @roundFormatWa18mCompound.
  ///
  /// In en, this message translates to:
  /// **'The indoor compound round: the inner ten scores 10, the rest of the gold 9.'**
  String get roundFormatWa18mCompound;

  /// No description provided for @roundFormatKoa30Recurve.
  ///
  /// In en, this message translates to:
  /// **'Kings of Archery qualification for recurve: the complete yellow scores 10, with the two inner rings counting as X.'**
  String get roundFormatKoa30Recurve;

  /// No description provided for @roundFormatKoa30Barebow.
  ///
  /// In en, this message translates to:
  /// **'Kings of Archery qualification for barebow, using the recurve ruleset.'**
  String get roundFormatKoa30Barebow;

  /// No description provided for @roundFormatKoa30Compound.
  ///
  /// In en, this message translates to:
  /// **'Kings of Archery qualification for compound: X and the 10-ring score 10, the outer gold 9.'**
  String get roundFormatKoa30Compound;

  /// No description provided for @freePractice.
  ///
  /// In en, this message translates to:
  /// **'Free practice'**
  String get freePractice;

  /// No description provided for @freePracticeHint.
  ///
  /// In en, this message translates to:
  /// **'Any face, any distance — ends of any size'**
  String get freePracticeHint;

  /// No description provided for @blankBale.
  ///
  /// In en, this message translates to:
  /// **'Blank bale'**
  String get blankBale;

  /// No description provided for @blankBaleHint.
  ///
  /// In en, this message translates to:
  /// **'Tuning without rings — tap impacts, read the group'**
  String get blankBaleHint;

  /// No description provided for @baleDiameterLabel.
  ///
  /// In en, this message translates to:
  /// **'Bale'**
  String get baleDiameterLabel;

  /// No description provided for @nextEnd.
  ///
  /// In en, this message translates to:
  /// **'Next end'**
  String get nextEnd;

  /// No description provided for @freePracticeTitle.
  ///
  /// In en, this message translates to:
  /// **'Free practice · {distance} m · {face}'**
  String freePracticeTitle(String distance, String face);

  /// No description provided for @practiceEndsLabel.
  ///
  /// In en, this message translates to:
  /// **'Practice ends before scoring'**
  String get practiceEndsLabel;

  /// No description provided for @arrowsPerPracticeEnd.
  ///
  /// In en, this message translates to:
  /// **'{count} arrows / practice end'**
  String arrowsPerPracticeEnd(int count);

  /// No description provided for @arrowsPerEndLabel.
  ///
  /// In en, this message translates to:
  /// **'Arrows per end'**
  String get arrowsPerEndLabel;

  /// No description provided for @lineBreakerTitle.
  ///
  /// In en, this message translates to:
  /// **'Line-breaker scoring'**
  String get lineBreakerTitle;

  /// No description provided for @lineBreakerDescription.
  ///
  /// In en, this message translates to:
  /// **'WA rules: a shaft touching a line scores the higher value. Off scores strictly by arrow point.'**
  String get lineBreakerDescription;

  /// No description provided for @xRingTitle.
  ///
  /// In en, this message translates to:
  /// **'X ring (inner ten)'**
  String get xRingTitle;

  /// No description provided for @xRingDescription.
  ///
  /// In en, this message translates to:
  /// **'Counts arrows in the inner ten as X. Defaults to the face: World Archery prints the X ring only on 122/80 cm faces.'**
  String get xRingDescription;

  /// No description provided for @autoBeginTitle.
  ///
  /// In en, this message translates to:
  /// **'Auto-start scoring'**
  String get autoBeginTitle;

  /// No description provided for @autoBeginDescription.
  ///
  /// In en, this message translates to:
  /// **'After the configured practice ends, the face-change question starts the round on its own'**
  String get autoBeginDescription;

  /// No description provided for @start.
  ///
  /// In en, this message translates to:
  /// **'Start'**
  String get start;

  /// No description provided for @distanceLabel.
  ///
  /// In en, this message translates to:
  /// **'Distance'**
  String get distanceLabel;

  /// No description provided for @faceLabel.
  ///
  /// In en, this message translates to:
  /// **'Face'**
  String get faceLabel;

  /// No description provided for @practiceEndLabel.
  ///
  /// In en, this message translates to:
  /// **'Practice end {index}'**
  String practiceEndLabel(int index);

  /// No description provided for @practiceEndLabelTotal.
  ///
  /// In en, this message translates to:
  /// **'Practice end {index}/{total}'**
  String practiceEndLabelTotal(int index, int total);

  /// No description provided for @practiceTitle.
  ///
  /// In en, this message translates to:
  /// **'{title} — practice'**
  String practiceTitle(String title);

  /// No description provided for @notScored.
  ///
  /// In en, this message translates to:
  /// **'not scored'**
  String get notScored;

  /// No description provided for @practiceNote.
  ///
  /// In en, this message translates to:
  /// **'Practice arrows are recorded but never counted toward the round score.'**
  String get practiceNote;

  /// No description provided for @beginScoring.
  ///
  /// In en, this message translates to:
  /// **'Begin scoring'**
  String get beginScoring;

  /// No description provided for @keepPracticing.
  ///
  /// In en, this message translates to:
  /// **'Keep practicing'**
  String get keepPracticing;

  /// No description provided for @facesChangedTitle.
  ///
  /// In en, this message translates to:
  /// **'Faces changed after practice?'**
  String get facesChangedTitle;

  /// No description provided for @facesChangedBody.
  ///
  /// In en, this message translates to:
  /// **'Practice arrows leave holes. If the faces were changed, practice holes are forgotten; if not, they count as known holes for later photo scoring.'**
  String get facesChangedBody;

  /// No description provided for @sameFaces.
  ///
  /// In en, this message translates to:
  /// **'Same faces'**
  String get sameFaces;

  /// No description provided for @changed.
  ///
  /// In en, this message translates to:
  /// **'Changed'**
  String get changed;

  /// No description provided for @endLabelTotal.
  ///
  /// In en, this message translates to:
  /// **'End {index}/{total}'**
  String endLabelTotal(int index, int total);

  /// No description provided for @addPhotoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add end photo'**
  String get addPhotoTooltip;

  /// No description provided for @photoAttachedTooltip.
  ///
  /// In en, this message translates to:
  /// **'End photo (tap to view or retake)'**
  String get photoAttachedTooltip;

  /// No description provided for @photoReplacedNote.
  ///
  /// In en, this message translates to:
  /// **'Photo replaced — the end\'s scores stay'**
  String get photoReplacedNote;

  /// No description provided for @cameraPermissionMessage.
  ///
  /// In en, this message translates to:
  /// **'Camera access is needed to photograph ends — allow it in Settings and come back, or cancel and pick from the gallery'**
  String get cameraPermissionMessage;

  /// No description provided for @captureInAppUnavailable.
  ///
  /// In en, this message translates to:
  /// **'In-app camera unavailable — using the system camera'**
  String get captureInAppUnavailable;

  /// No description provided for @switchToPad.
  ///
  /// In en, this message translates to:
  /// **'Switch to value pad'**
  String get switchToPad;

  /// No description provided for @switchToTarget.
  ///
  /// In en, this message translates to:
  /// **'Switch to target'**
  String get switchToTarget;

  /// No description provided for @captureFailedPlain.
  ///
  /// In en, this message translates to:
  /// **'Could not use that photo — nothing was saved.'**
  String get captureFailedPlain;

  /// No description provided for @captureFailedHeic.
  ///
  /// In en, this message translates to:
  /// **'Could not use that photo: unsupported format — the platform could not convert it to JPEG (a HEIC this device cannot decode?). ({error})'**
  String captureFailedHeic(String error);

  /// No description provided for @viewPhoto.
  ///
  /// In en, this message translates to:
  /// **'View photo'**
  String get viewPhoto;

  /// No description provided for @scoreOnPhoto.
  ///
  /// In en, this message translates to:
  /// **'Score on this photo'**
  String get scoreOnPhoto;

  /// No description provided for @retakePhoto.
  ///
  /// In en, this message translates to:
  /// **'Retake with camera'**
  String get retakePhoto;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get chooseFromGallery;

  /// No description provided for @noRunRecords.
  ///
  /// In en, this message translates to:
  /// **'No recognition data recorded for this photo'**
  String get noRunRecords;

  /// No description provided for @recognitionRuns.
  ///
  /// In en, this message translates to:
  /// **'Recognition runs'**
  String get recognitionRuns;

  /// No description provided for @shareRunRecords.
  ///
  /// In en, this message translates to:
  /// **'Share recognition data'**
  String get shareRunRecords;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @newPaperFromNextEnd.
  ///
  /// In en, this message translates to:
  /// **'New paper from next end'**
  String get newPaperFromNextEnd;

  /// No description provided for @newPaperDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'New paper from next end?'**
  String get newPaperDialogTitle;

  /// No description provided for @newPaperDialogBody.
  ///
  /// In en, this message translates to:
  /// **'Hole tracking resets: arrows on the fresh paper no longer match holes shot before it. Arrows already in the current end stay on the old paper.'**
  String get newPaperDialogBody;

  /// No description provided for @markNewPaper.
  ///
  /// In en, this message translates to:
  /// **'Mark new paper'**
  String get markNewPaper;

  /// No description provided for @endSession.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get endSession;

  /// No description provided for @sessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Session ended'**
  String get sessionEnded;

  /// No description provided for @historyEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get historyEnded;

  /// No description provided for @historyEndedProgress.
  ///
  /// In en, this message translates to:
  /// **'Ended · {completed}/{total} ends'**
  String historyEndedProgress(int completed, int total);

  /// No description provided for @endSessionDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'End session?'**
  String get endSessionDialogTitle;

  /// No description provided for @endSessionDialogBody.
  ///
  /// In en, this message translates to:
  /// **'This session will be final. You can review its score and statistics, but you won\'t be able to resume shooting or add arrows.'**
  String get endSessionDialogBody;

  /// No description provided for @endSessionConfirm.
  ///
  /// In en, this message translates to:
  /// **'End session'**
  String get endSessionConfirm;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @sessionActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Session actions'**
  String get sessionActionsTooltip;

  /// No description provided for @undoLastArrow.
  ///
  /// In en, this message translates to:
  /// **'Undo last arrow'**
  String get undoLastArrow;

  /// No description provided for @duplicateSpotMiss.
  ///
  /// In en, this message translates to:
  /// **'Duplicate-spot miss: was {notation}, scores M'**
  String duplicateSpotMiss(String notation);

  /// No description provided for @wasLabel.
  ///
  /// In en, this message translates to:
  /// **'was {notation}'**
  String wasLabel(String notation);

  /// No description provided for @statTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get statTotal;

  /// No description provided for @statAvg.
  ///
  /// In en, this message translates to:
  /// **'Avg'**
  String get statAvg;

  /// No description provided for @statSpread.
  ///
  /// In en, this message translates to:
  /// **'Spread'**
  String get statSpread;

  /// No description provided for @statSpreadCm.
  ///
  /// In en, this message translates to:
  /// **'spread {value} cm'**
  String statSpreadCm(String value);

  /// No description provided for @noEndsYet.
  ///
  /// In en, this message translates to:
  /// **'No ends yet'**
  String get noEndsYet;

  /// No description provided for @roundComplete.
  ///
  /// In en, this message translates to:
  /// **'Round complete'**
  String get roundComplete;

  /// No description provided for @avgGroupSpread.
  ///
  /// In en, this message translates to:
  /// **'avg group spread {value} cm'**
  String avgGroupSpread(String value);

  /// No description provided for @withEquipmentName.
  ///
  /// In en, this message translates to:
  /// **'with {name}'**
  String withEquipmentName(String name);

  /// No description provided for @arrowValues.
  ///
  /// In en, this message translates to:
  /// **'Arrow values'**
  String get arrowValues;

  /// No description provided for @restartRound.
  ///
  /// In en, this message translates to:
  /// **'Restart round'**
  String get restartRound;

  /// No description provided for @newPersonalBest.
  ///
  /// In en, this message translates to:
  /// **'New personal best'**
  String get newPersonalBest;

  /// No description provided for @personalBestLabel.
  ///
  /// In en, this message translates to:
  /// **'Personal best {total}'**
  String personalBestLabel(int total);

  /// No description provided for @tiesAheadOnCountback.
  ///
  /// In en, this message translates to:
  /// **'Ties your best — ahead on countback'**
  String get tiesAheadOnCountback;

  /// No description provided for @tiesBehindOnCountback.
  ///
  /// In en, this message translates to:
  /// **'Ties your best — behind on countback'**
  String get tiesBehindOnCountback;

  /// No description provided for @tiesEqualByCountback.
  ///
  /// In en, this message translates to:
  /// **'Ties your best — equal by countback'**
  String get tiesEqualByCountback;

  /// No description provided for @autoCalibrationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Automatic calibration unavailable'**
  String get autoCalibrationUnavailable;

  /// No description provided for @autoCalibrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Automatic calibration failed'**
  String get autoCalibrationFailed;

  /// No description provided for @calibrationFailedHint.
  ///
  /// In en, this message translates to:
  /// **'{reason} — tap the four ring extremes'**
  String calibrationFailedHint(String reason);

  /// No description provided for @calibrationInvalidPoints.
  ///
  /// In en, this message translates to:
  /// **'Those points do not define a face — tap the four ring extremes again'**
  String get calibrationInvalidPoints;

  /// No description provided for @recalibrate.
  ///
  /// In en, this message translates to:
  /// **'recalibrate'**
  String get recalibrate;

  /// No description provided for @looksLikeSpotFace.
  ///
  /// In en, this message translates to:
  /// **'This looks like a 3-spot face'**
  String get looksLikeSpotFace;

  /// No description provided for @scoreWithoutPhoto.
  ///
  /// In en, this message translates to:
  /// **'Score without the photo'**
  String get scoreWithoutPhoto;

  /// No description provided for @ringsDontMatch.
  ///
  /// In en, this message translates to:
  /// **'The rings don\'t match this face'**
  String get ringsDontMatch;

  /// No description provided for @selectionQuestion.
  ///
  /// In en, this message translates to:
  /// **'Which target? Tap the one you\'re scoring'**
  String get selectionQuestion;

  /// No description provided for @selectTargetSemantics.
  ///
  /// In en, this message translates to:
  /// **'Select target {number}'**
  String selectTargetSemantics(int number);

  /// No description provided for @recognizing.
  ///
  /// In en, this message translates to:
  /// **'Recognizing…'**
  String get recognizing;

  /// No description provided for @recognitionFailed.
  ///
  /// In en, this message translates to:
  /// **'Recognition failed — tap to score'**
  String get recognitionFailed;

  /// No description provided for @arrowsMissing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} arrow missing — tap where they went} other{{count} arrows missing — tap where they went}}'**
  String arrowsMissing(int count);

  /// No description provided for @calibrating.
  ///
  /// In en, this message translates to:
  /// **'Calibrating…'**
  String get calibrating;

  /// No description provided for @calibrationPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap the {edge} edge of the outer ring ({index} of {total})'**
  String calibrationPrompt(String edge, int index, int total);

  /// No description provided for @edgeTop.
  ///
  /// In en, this message translates to:
  /// **'top'**
  String get edgeTop;

  /// No description provided for @edgeRight.
  ///
  /// In en, this message translates to:
  /// **'right'**
  String get edgeRight;

  /// No description provided for @edgeBottom.
  ///
  /// In en, this message translates to:
  /// **'bottom'**
  String get edgeBottom;

  /// No description provided for @edgeLeft.
  ///
  /// In en, this message translates to:
  /// **'left'**
  String get edgeLeft;

  /// No description provided for @dataSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Data'**
  String get dataSectionTitle;

  /// No description provided for @exportDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Export data'**
  String get exportDataTitle;

  /// No description provided for @exportDataDescription.
  ///
  /// In en, this message translates to:
  /// **'One archive with every session, photo and recognition record, saved through the share sheet. App settings are not included.'**
  String get exportDataDescription;

  /// No description provided for @importDataTitle.
  ///
  /// In en, this message translates to:
  /// **'Import data'**
  String get importDataTitle;

  /// No description provided for @importDataDescription.
  ///
  /// In en, this message translates to:
  /// **'Restores an export, replacing everything stored on this device. App settings are untouched.'**
  String get importDataDescription;

  /// No description provided for @importConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Replace all data?'**
  String get importConfirmTitle;

  /// No description provided for @importConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The backup replaces every session, photo and equipment profile on this device. This cannot be undone.'**
  String get importConfirmBody;

  /// No description provided for @importConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get importConfirmAction;

  /// No description provided for @importSuccess.
  ///
  /// In en, this message translates to:
  /// **'Backup restored'**
  String get importSuccess;

  /// No description provided for @exportFailed.
  ///
  /// In en, this message translates to:
  /// **'Export failed: {error}'**
  String exportFailed(String error);

  /// No description provided for @importFailed.
  ///
  /// In en, this message translates to:
  /// **'Import failed: {error}'**
  String importFailed(String error);

  /// No description provided for @importNotBackup.
  ///
  /// In en, this message translates to:
  /// **'That file is not an Upshot backup'**
  String get importNotBackup;

  /// No description provided for @importNewerSchema.
  ///
  /// In en, this message translates to:
  /// **'The backup is from a newer app version — update the app first'**
  String get importNewerSchema;

  /// No description provided for @importCorrupt.
  ///
  /// In en, this message translates to:
  /// **'The backup is damaged'**
  String get importCorrupt;

  /// No description provided for @importSessionActive.
  ///
  /// In en, this message translates to:
  /// **'End the running session before importing'**
  String get importSessionActive;

  /// No description provided for @adminTitle.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get adminTitle;

  /// No description provided for @adminDescription.
  ///
  /// In en, this message translates to:
  /// **'Operator tools for the collection service: enrollment codes, pending requests, device promotion'**
  String get adminDescription;

  /// No description provided for @adminPendingCount.
  ///
  /// In en, this message translates to:
  /// **'{count} enrollment requests waiting'**
  String adminPendingCount(Object count);

  /// No description provided for @adminConnectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Service connection'**
  String get adminConnectionTitle;

  /// No description provided for @adminEndpointLabel.
  ///
  /// In en, this message translates to:
  /// **'Service endpoint'**
  String get adminEndpointLabel;

  /// No description provided for @adminTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Admin token'**
  String get adminTokenLabel;

  /// No description provided for @adminSecretLabel.
  ///
  /// In en, this message translates to:
  /// **'Promotion secret'**
  String get adminSecretLabel;

  /// No description provided for @adminSecretHint.
  ///
  /// In en, this message translates to:
  /// **'From this device\'s promotion — its signature plus this secret open the admin surface'**
  String get adminSecretHint;

  /// No description provided for @adminCheckConnection.
  ///
  /// In en, this message translates to:
  /// **'Check connection'**
  String get adminCheckConnection;

  /// No description provided for @adminServiceVersion.
  ///
  /// In en, this message translates to:
  /// **'Service version: {version}'**
  String adminServiceVersion(String version);

  /// No description provided for @adminNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Set the endpoint and an admin credential first — the admin token or this device\'s promotion secret'**
  String get adminNotConfigured;

  /// No description provided for @adminBadEndpoint.
  ///
  /// In en, this message translates to:
  /// **'The endpoint is not a valid URL'**
  String get adminBadEndpoint;

  /// No description provided for @endpointInsecure.
  ///
  /// In en, this message translates to:
  /// **'The endpoint must use https — plain http only for localhost'**
  String get endpointInsecure;

  /// No description provided for @adminCodesTitle.
  ///
  /// In en, this message translates to:
  /// **'Enrollment codes'**
  String get adminCodesTitle;

  /// No description provided for @adminMintCodes.
  ///
  /// In en, this message translates to:
  /// **'Mint codes'**
  String get adminMintCodes;

  /// No description provided for @adminCodeExpires.
  ///
  /// In en, this message translates to:
  /// **'Valid until {date}'**
  String adminCodeExpires(String date);

  /// No description provided for @adminCopyCode.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get adminCopyCode;

  /// No description provided for @adminCodeCopied.
  ///
  /// In en, this message translates to:
  /// **'Code copied'**
  String get adminCodeCopied;

  /// No description provided for @adminPendingTitle.
  ///
  /// In en, this message translates to:
  /// **'Pending enrollments'**
  String get adminPendingTitle;

  /// No description provided for @adminPendingEmpty.
  ///
  /// In en, this message translates to:
  /// **'No pending enrollment requests. Refresh to check again.'**
  String get adminPendingEmpty;

  /// No description provided for @adminPendingSince.
  ///
  /// In en, this message translates to:
  /// **'Requested {date}'**
  String adminPendingSince(String date);

  /// No description provided for @adminRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get adminRefresh;

  /// No description provided for @adminApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get adminApprove;

  /// No description provided for @adminReject.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get adminReject;

  /// No description provided for @adminPromoteTitle.
  ///
  /// In en, this message translates to:
  /// **'Promote a device'**
  String get adminPromoteTitle;

  /// No description provided for @adminPromoteDescription.
  ///
  /// In en, this message translates to:
  /// **'Give a registered device admin rights by its device id'**
  String get adminPromoteDescription;

  /// No description provided for @adminPromoteDeviceIdLabel.
  ///
  /// In en, this message translates to:
  /// **'Device id'**
  String get adminPromoteDeviceIdLabel;

  /// No description provided for @adminPromoteAction.
  ///
  /// In en, this message translates to:
  /// **'Promote'**
  String get adminPromoteAction;

  /// No description provided for @adminPromoted.
  ///
  /// In en, this message translates to:
  /// **'Promoted; admin id {adminId}'**
  String adminPromoted(String adminId);

  /// No description provided for @adminPromotedSecretTitle.
  ///
  /// In en, this message translates to:
  /// **'Promotion secret'**
  String get adminPromotedSecretTitle;

  /// No description provided for @adminPromotedSecretBody.
  ///
  /// In en, this message translates to:
  /// **'Hand this to the promoted device\'s owner: it goes into the Promotion secret field on their admin screen, and it is shown exactly this once.'**
  String get adminPromotedSecretBody;

  /// No description provided for @adminPromotedSecretCopy.
  ///
  /// In en, this message translates to:
  /// **'Copy secret'**
  String get adminPromotedSecretCopy;

  /// No description provided for @adminSecretCopied.
  ///
  /// In en, this message translates to:
  /// **'Secret copied'**
  String get adminSecretCopied;

  /// No description provided for @adminActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Action failed: {error}'**
  String adminActionFailed(String error);

  /// No description provided for @recognitionDataToggleTitle.
  ///
  /// In en, this message translates to:
  /// **'Share recognition data'**
  String get recognitionDataToggleTitle;

  /// No description provided for @recognitionDataToggleDescription.
  ///
  /// In en, this message translates to:
  /// **'Optional — the consent screen shows exactly what would be sent'**
  String get recognitionDataToggleDescription;

  /// No description provided for @consentPolicyLink.
  ///
  /// In en, this message translates to:
  /// **'Full privacy policy'**
  String get consentPolicyLink;

  /// No description provided for @consentEnable.
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get consentEnable;

  /// No description provided for @consentTitle.
  ///
  /// In en, this message translates to:
  /// **'Help improve Upshot’s recognition engines.'**
  String get consentTitle;

  /// No description provided for @consentWhat.
  ///
  /// In en, this message translates to:
  /// **'If you opt in, Upshot will send the recognition results and your corrections, target and calibration information, and a copy of the photo reduced to 1024 pixels on its long edge (never the original). These contributions are linked only to a device-generated identifier: no account, email address or name. Location and camera metadata are stripped. Contributions are used only to train and evaluate Upshot’s recognition engines; they are not published or redistributed as a dataset.'**
  String get consentWhat;

  /// No description provided for @consentRights.
  ///
  /// In en, this message translates to:
  /// **'This is entirely optional and off until you switch it on. You can switch it off at any time and request permanent deletion of everything your device contributed; rejoining uses a new service identity. Unreviewed images are deleted after 30 days; images approved for training are deleted after 90 days. Recognition records are kept while the program runs.'**
  String get consentRights;

  /// No description provided for @consentNot.
  ///
  /// In en, this message translates to:
  /// **'No analytics, advertising or tracking. Nothing else leaves your phone.'**
  String get consentNot;

  /// No description provided for @consentClosing.
  ///
  /// In en, this message translates to:
  /// **'By enabling this setting, you consent to the collection and use described above.'**
  String get consentClosing;

  /// No description provided for @aboutAuthorsTitle.
  ///
  /// In en, this message translates to:
  /// **'Authors'**
  String get aboutAuthorsTitle;

  /// No description provided for @aboutAcknowledgement.
  ///
  /// In en, this message translates to:
  /// **'With the support of Millennium Archers'**
  String get aboutAcknowledgement;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutSupportTitle.
  ///
  /// In en, this message translates to:
  /// **'Support the project'**
  String get aboutSupportTitle;

  /// No description provided for @enrollmentTitle.
  ///
  /// In en, this message translates to:
  /// **'Enrollment'**
  String get enrollmentTitle;

  /// No description provided for @enrollmentDescription.
  ///
  /// In en, this message translates to:
  /// **'Enroll this device in the recognition-data program'**
  String get enrollmentDescription;

  /// No description provided for @enrollmentAppTokenLabel.
  ///
  /// In en, this message translates to:
  /// **'App token'**
  String get enrollmentAppTokenLabel;

  /// No description provided for @enrollmentStatusTitle.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get enrollmentStatusTitle;

  /// No description provided for @enrollmentUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not enrolled yet'**
  String get enrollmentUnknown;

  /// No description provided for @enrollmentEnrolled.
  ///
  /// In en, this message translates to:
  /// **'Enrolled — this device can contribute'**
  String get enrollmentEnrolled;

  /// No description provided for @enrollmentPending.
  ///
  /// In en, this message translates to:
  /// **'Awaiting approval — the operator decides'**
  String get enrollmentPending;

  /// No description provided for @enrollmentRejected.
  ///
  /// In en, this message translates to:
  /// **'Rejected — request again or use a code'**
  String get enrollmentRejected;

  /// No description provided for @enrollmentExpired.
  ///
  /// In en, this message translates to:
  /// **'Request expired — try again'**
  String get enrollmentExpired;

  /// No description provided for @enrollmentDead.
  ///
  /// In en, this message translates to:
  /// **'This identity was deleted on the service. Deleting is permanent: a fresh identity is the only way back.'**
  String get enrollmentDead;

  /// No description provided for @enrollmentStartFresh.
  ///
  /// In en, this message translates to:
  /// **'Start fresh'**
  String get enrollmentStartFresh;

  /// No description provided for @enrollmentCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Enrollment code'**
  String get enrollmentCodeLabel;

  /// No description provided for @enrollmentEnroll.
  ///
  /// In en, this message translates to:
  /// **'Enroll'**
  String get enrollmentEnroll;

  /// No description provided for @enrollmentScan.
  ///
  /// In en, this message translates to:
  /// **'Scan code'**
  String get enrollmentScan;

  /// No description provided for @enrollmentRequest.
  ///
  /// In en, this message translates to:
  /// **'Request access'**
  String get enrollmentRequest;

  /// No description provided for @enrollmentCheck.
  ///
  /// In en, this message translates to:
  /// **'Check status'**
  String get enrollmentCheck;

  /// No description provided for @enrollmentContact.
  ///
  /// In en, this message translates to:
  /// **'Contact the operator'**
  String get enrollmentContact;

  /// No description provided for @enrollmentPendingHint.
  ///
  /// In en, this message translates to:
  /// **'Requests are reviewed by hand. Nothing personal is collected or needed — the operator sees only the device ID above.'**
  String get enrollmentPendingHint;

  /// No description provided for @enrollmentNotConfiguredEndpoint.
  ///
  /// In en, this message translates to:
  /// **'Set the service endpoint first'**
  String get enrollmentNotConfiguredEndpoint;

  /// No description provided for @enrollmentNotConfiguredAppToken.
  ///
  /// In en, this message translates to:
  /// **'Enter the app token first'**
  String get enrollmentNotConfiguredAppToken;

  /// No description provided for @enrollmentCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter an enrollment code first'**
  String get enrollmentCodeRequired;

  /// No description provided for @qrScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan enrollment code'**
  String get qrScanTitle;

  /// No description provided for @enrollmentConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to {host}?'**
  String enrollmentConfirmTitle(String host);

  /// No description provided for @enrollmentConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This enrollment code comes from {host}. The run records and photos you contribute will be sent there.'**
  String enrollmentConfirmBody(String host);

  /// No description provided for @enrollmentConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get enrollmentConfirmAction;

  /// No description provided for @enrollmentQrUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This QR code needs a newer version of the app.'**
  String get enrollmentQrUnsupported;

  /// No description provided for @enrollmentAppTokenRefused.
  ///
  /// In en, this message translates to:
  /// **'The service refused this app\'s token. If you entered it by hand, check it; otherwise this app version is too old — update it.'**
  String get enrollmentAppTokenRefused;

  /// No description provided for @dismissProposal.
  ///
  /// In en, this message translates to:
  /// **'Dismiss this proposal'**
  String get dismissProposal;

  /// No description provided for @proposalSemantics.
  ///
  /// In en, this message translates to:
  /// **'Arrow proposal, value {value} — tap to confirm'**
  String proposalSemantics(String value);

  /// No description provided for @promotableSemantics.
  ///
  /// In en, this message translates to:
  /// **'Known hole, value {value} — tap to count it in this end'**
  String promotableSemantics(String value);

  /// No description provided for @enrollmentDeleteData.
  ///
  /// In en, this message translates to:
  /// **'Delete your data from the service'**
  String get enrollmentDeleteData;

  /// No description provided for @enrollmentDeleteDataDescription.
  ///
  /// In en, this message translates to:
  /// **'Every uploaded run record and photo leaves the service for good; nothing on this phone is touched'**
  String get enrollmentDeleteDataDescription;

  /// No description provided for @enrollmentDeleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete everything?'**
  String get enrollmentDeleteConfirmTitle;

  /// No description provided for @enrollmentDeleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'All run records and photos this device uploaded are deleted from the service permanently. This does not affect anything stored on this phone.'**
  String get enrollmentDeleteConfirmBody;

  /// No description provided for @enrollmentDeleteConfirmAction.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get enrollmentDeleteConfirmAction;

  /// No description provided for @enrollmentDeleted.
  ///
  /// In en, this message translates to:
  /// **'{count} objects deleted from the service'**
  String enrollmentDeleted(int count);

  /// No description provided for @sheetCalibrationPrompt.
  ///
  /// In en, this message translates to:
  /// **'Tap the {edge} edge of the {spot}\'s outer ring ({index} of {total})'**
  String sheetCalibrationPrompt(String edge, String spot, int index, int total);

  /// No description provided for @sheetSpotTop.
  ///
  /// In en, this message translates to:
  /// **'top spot'**
  String get sheetSpotTop;

  /// No description provided for @sheetSpotMiddle.
  ///
  /// In en, this message translates to:
  /// **'middle spot'**
  String get sheetSpotMiddle;

  /// No description provided for @sheetSpotBottom.
  ///
  /// In en, this message translates to:
  /// **'bottom spot'**
  String get sheetSpotBottom;

  /// No description provided for @sheetSpotBottomLeft.
  ///
  /// In en, this message translates to:
  /// **'bottom-left spot'**
  String get sheetSpotBottomLeft;

  /// No description provided for @sheetSpotBottomRight.
  ///
  /// In en, this message translates to:
  /// **'bottom-right spot'**
  String get sheetSpotBottomRight;

  /// No description provided for @spotsFromLayout.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{{count} spot placed from the sheet layout} other{{count} spots placed from the sheet layout}}'**
  String spotsFromLayout(int count);

  /// No description provided for @taskASectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Impact detection'**
  String get taskASectionTitle;

  /// No description provided for @sessionReflectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Session Reflection'**
  String get sessionReflectionTitle;

  /// No description provided for @sessionReflectionAddButton.
  ///
  /// In en, this message translates to:
  /// **'Add reflection'**
  String get sessionReflectionAddButton;

  /// No description provided for @sessionReflectionEditButton.
  ///
  /// In en, this message translates to:
  /// **'Edit reflection'**
  String get sessionReflectionEditButton;

  /// No description provided for @sessionReflectionViewButton.
  ///
  /// In en, this message translates to:
  /// **'View reflection'**
  String get sessionReflectionViewButton;

  /// No description provided for @sessionReflectionOptionalNote.
  ///
  /// In en, this message translates to:
  /// **'All text fields are optional.'**
  String get sessionReflectionOptionalNote;

  /// No description provided for @reflectionFeelingTitle.
  ///
  /// In en, this message translates to:
  /// **'How did you feel today?'**
  String get reflectionFeelingTitle;

  /// No description provided for @reflectionFeelingGreat.
  ///
  /// In en, this message translates to:
  /// **'Great'**
  String get reflectionFeelingGreat;

  /// No description provided for @reflectionFeelingGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get reflectionFeelingGood;

  /// No description provided for @reflectionFeelingOkay.
  ///
  /// In en, this message translates to:
  /// **'Okay'**
  String get reflectionFeelingOkay;

  /// No description provided for @reflectionFeelingBad.
  ///
  /// In en, this message translates to:
  /// **'Bad'**
  String get reflectionFeelingBad;

  /// No description provided for @reflectionFitnessTitle.
  ///
  /// In en, this message translates to:
  /// **'How was your fitness / energy?'**
  String get reflectionFitnessTitle;

  /// No description provided for @reflectionFitnessHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get reflectionFitnessHigh;

  /// No description provided for @reflectionFitnessGood.
  ///
  /// In en, this message translates to:
  /// **'Good'**
  String get reflectionFitnessGood;

  /// No description provided for @reflectionFitnessLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get reflectionFitnessLow;

  /// No description provided for @reflectionFitnessExhausted.
  ///
  /// In en, this message translates to:
  /// **'Exhausted'**
  String get reflectionFitnessExhausted;

  /// No description provided for @reflectionFocusTitle.
  ///
  /// In en, this message translates to:
  /// **'What was your main focus?'**
  String get reflectionFocusTitle;

  /// No description provided for @reflectionFocusTechnique.
  ///
  /// In en, this message translates to:
  /// **'Technique'**
  String get reflectionFocusTechnique;

  /// No description provided for @reflectionFocusConsistency.
  ///
  /// In en, this message translates to:
  /// **'Consistency'**
  String get reflectionFocusConsistency;

  /// No description provided for @reflectionFocusMental.
  ///
  /// In en, this message translates to:
  /// **'Mental focus'**
  String get reflectionFocusMental;

  /// No description provided for @reflectionFocusScoring.
  ///
  /// In en, this message translates to:
  /// **'Scoring / performance'**
  String get reflectionFocusScoring;

  /// No description provided for @reflectionFocusPhysical.
  ///
  /// In en, this message translates to:
  /// **'Physical training'**
  String get reflectionFocusPhysical;

  /// No description provided for @reflectionFocusOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get reflectionFocusOther;

  /// No description provided for @reflectionFocusDetailsLabel.
  ///
  /// In en, this message translates to:
  /// **'Focus details'**
  String get reflectionFocusDetailsLabel;

  /// No description provided for @reflectionProgressTitle.
  ///
  /// In en, this message translates to:
  /// **'Did you make progress?'**
  String get reflectionProgressTitle;

  /// No description provided for @reflectionProgressYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get reflectionProgressYes;

  /// No description provided for @reflectionProgressSome.
  ///
  /// In en, this message translates to:
  /// **'Some'**
  String get reflectionProgressSome;

  /// No description provided for @reflectionProgressNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get reflectionProgressNo;

  /// No description provided for @reflectionProgressSummary.
  ///
  /// In en, this message translates to:
  /// **'Progress: {progress}'**
  String reflectionProgressSummary(String progress);

  /// No description provided for @reflectionWentWellTitle.
  ///
  /// In en, this message translates to:
  /// **'What went well?'**
  String get reflectionWentWellTitle;

  /// No description provided for @reflectionImprovedTitle.
  ///
  /// In en, this message translates to:
  /// **'What could be improved?'**
  String get reflectionImprovedTitle;

  /// No description provided for @reflectionNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get reflectionNotesTitle;

  /// No description provided for @saveReflection.
  ///
  /// In en, this message translates to:
  /// **'Save reflection'**
  String get saveReflection;

  /// No description provided for @sessionReflectionLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load the reflection.'**
  String get sessionReflectionLoadFailed;

  /// No description provided for @sessionReflectionSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save the reflection.'**
  String get sessionReflectionSaveFailed;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'cs',
    'de',
    'el',
    'en',
    'es',
    'fr',
    'ga',
    'hu',
    'it',
    'nl',
    'pl',
    'pt',
    'tr',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'cs':
      return AppLocalizationsCs();
    case 'de':
      return AppLocalizationsDe();
    case 'el':
      return AppLocalizationsEl();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'ga':
      return AppLocalizationsGa();
    case 'hu':
      return AppLocalizationsHu();
    case 'it':
      return AppLocalizationsIt();
    case 'nl':
      return AppLocalizationsNl();
    case 'pl':
      return AppLocalizationsPl();
    case 'pt':
      return AppLocalizationsPt();
    case 'tr':
      return AppLocalizationsTr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
