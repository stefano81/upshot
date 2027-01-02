// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get settingsTitle => 'Settings';

  @override
  String get aboutTitle => 'About';

  @override
  String get versionTitle => 'Version';

  @override
  String get sourceCodeTitle => 'Source code';

  @override
  String get engineDescription =>
      'Hybrid (default): runs Peak and AI together and merges duplicate impacts, boosting consensus. Peak: disk-template matching. Holes: OpenCV where the native library is available, the pure-Dart engine elsewhere.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: the compact AnyUp-taught neural engine — experimental. Trained on synthetic faces; on real photos it trails the incumbent in the current proxy eval, so every proposal needs confirmation.';

  @override
  String get photoHelpTitle => 'Photo scoring help';

  @override
  String get photoHelpIntro =>
      'Photo scoring is optional. Manual scoring works the same whether or not you use a photo.';

  @override
  String get photoHelpAlignmentTitle => 'Face alignment';

  @override
  String get photoHelpAlignmentBody =>
      'Finds the target\'s rings in the photo so your taps and any detected impacts map to the right score. If automatic alignment is not confident, tap the four ring extremes yourself. You can recalibrate at any time.';

  @override
  String get photoHelpImpactTitle => 'Impact detection';

  @override
  String get photoHelpImpactBody =>
      'Proposes arrow holes in the aligned photo. You confirm, move, or dismiss every proposal; nothing is scored without your confirmation. If detection fails, keep scoring manually.';

  @override
  String get photoHelpManualTitle => 'Manual paths';

  @override
  String get photoHelpManualBody =>
      'Manual scoring, manual calibration, and correcting proposals are supported paths, not error states.';

  @override
  String get photoHelpTechnicalTitle => 'Impact-detection engines';

  @override
  String get helpTooltip => 'Help';

  @override
  String get unitsTitle => 'Units';

  @override
  String get unitsImperial => 'Imperial';

  @override
  String get unitsMetric => 'Metric';

  @override
  String get unitsDescription =>
      'How measurements are shown (equipment specs: draw weight, draw length, …). Stored values never change when you switch.';

  @override
  String get themeTitle => 'Theme';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeDescription =>
      'How the app looks: light, dark, or following the system setting.';

  @override
  String get lensSizeTitle => 'Magnifier';

  @override
  String get lensSizeSmall => 'Small';

  @override
  String get lensSizeMedium => 'Medium';

  @override
  String get lensSizeLarge => 'Large';

  @override
  String get lensSizeExtraLarge => 'Extra large';

  @override
  String get lensSizeDescription =>
      'How large the magnifier circle is while placing arrows with a long press.';

  @override
  String get lensReadoutTitle => 'Score preview';

  @override
  String get lensReadoutDescription =>
      'While placing arrows with the magnifier, show the score a release will enter.';

  @override
  String get impactMarkerSizeTitle => 'Equivalent arrow shaft size';

  @override
  String impactMarkerSizeValue(String value) {
    return '$value mm';
  }

  @override
  String get impactMarkerSizeDescription =>
      'Impact-marker size when the session\'s equipment has no measured arrow diameter. Common sizes: 4, 5, 6 and 6.5 mm; large aluminum/indoor shafts reach 10.7 mm.';

  @override
  String get impactMarkerSizeReset => 'Reset to 6.0 mm';

  @override
  String get fieldArrowDiameter => 'Arrow diameter';

  @override
  String get languageTitle => 'Language';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get recordRecognitionTitle => 'Record recognition data';

  @override
  String get recordRecognitionDescription =>
      'Stores each recognition run — the proposals and your corrections — as a local JSON sidecar next to the photo, to improve recognition. Never uploaded; export via the photo viewer. Off by default.';

  @override
  String get recognitionDataSectionTitle => 'Recognition data';

  @override
  String get settingsTooltip => 'Settings';

  @override
  String get newSessionTitle => 'New session';

  @override
  String get newSessionSubtitle => 'Rounds and free practice';

  @override
  String get equipmentTitle => 'Equipment';

  @override
  String get equipmentEmpty => 'Nothing set up yet';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profiles',
      one: '$countString profile',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Stats';

  @override
  String get statsEmpty => 'No scored sessions';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '$countString session',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'History';

  @override
  String get noSessions => 'No sessions yet';

  @override
  String get emptyHistorySubtitle =>
      'Your scored rounds and practice logs will appear here';

  @override
  String get lastSessionJustNow => 'last session just now';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'last session $timeAgo ago';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count min';
  }

  @override
  String timeAgoHours(int count) {
    return '$count h';
  }

  @override
  String timeAgoDays(int count) {
    return '$count d';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count w';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count mo';
  }

  @override
  String timeAgoYears(int count) {
    return '$count y';
  }

  @override
  String get firstRunHint =>
      'Start here: pick a round, or free practice to just shoot.';

  @override
  String get firstRunHintTitle => 'Start your first session';

  @override
  String get firstRunHintAction => 'Start a session';

  @override
  String get deleteSession => 'Delete session';

  @override
  String get groupingStats => 'Grouping stats';

  @override
  String get delete => 'Delete';

  @override
  String get historyResume => 'resume';

  @override
  String get historyIncomplete => 'Incomplete';

  @override
  String get historyPracticeOnly => 'Practice only';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString arrows';
  }

  @override
  String get deleteDialogTitle => 'Delete session?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" will be removed for good, photos included.';
  }

  @override
  String get deleteEquipmentTitle => 'Delete equipment?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" will be removed for good.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '$countString session',
    );
    return '\"$name\" was used by $_temp0. Those sessions keep their scores and dates, shown without an equipment tag.';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString pts';
  }

  @override
  String xCountShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'X $countString';
  }

  @override
  String avgShort(String value) {
    return 'avg $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString arrows';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'with $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Grouping — whole session';

  @override
  String get needPositions =>
      'Fewer than two positioned arrows. Score by tapping the target (or on the end photo) to collect positions.';

  @override
  String get medianRadius => 'Median radius';

  @override
  String get meanRadius => 'Mean radius';

  @override
  String get extremeSpread => 'Extreme spread';

  @override
  String get groupCenter => 'Group center';

  @override
  String offsetRight(String value) {
    return '$value cm right';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm left';
  }

  @override
  String offsetLow(String value) {
    return '$value cm low';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm high';
  }

  @override
  String get onCenter => 'on center';

  @override
  String get replaySession => 'Replay session';

  @override
  String get faceViewPoints => 'Points';

  @override
  String get faceViewGrouping => 'Grouping';

  @override
  String get faceViewDensity => 'Density';

  @override
  String get densitySemantics =>
      'Impact density by spot: the deeper the gold, the more arrows land there';

  @override
  String get densityModeOverall => 'Overall';

  @override
  String get densityModePerSpot => 'Per spot';

  @override
  String get impactPatterns => 'Impact patterns';

  @override
  String get impactGroupByFaceDistance => 'Face & distance';

  @override
  String get impactGroupByFace => 'Face';

  @override
  String spotCountLabel(int count) {
    return '$count-spot';
  }

  @override
  String get untaggedEquipment => 'No equipment';

  @override
  String get impactFirstHalf => 'First half';

  @override
  String get impactSecondHalf => 'Second half';

  @override
  String get noEquipment => 'No equipment';

  @override
  String get perEnd => 'Per end';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'End $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'median $median cm · spread $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Arrow $shownString of $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'median $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Spot $indexString';
  }

  @override
  String spotShort(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'S$indexString';
  }

  @override
  String get trendSemantics =>
      'End-by-end median grouping. Tap to jump to an end.';

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Play';

  @override
  String get replayPosition => 'Replay position';

  @override
  String get targetFaceSemantics =>
      'Target face. Tap where the arrow landed to score it.';

  @override
  String get statsNoSessions => 'No scored sessions yet';

  @override
  String get statSessions => 'Sessions';

  @override
  String get statArrows => 'Arrows';

  @override
  String get statAvgArrow => 'Avg / arrow';

  @override
  String get avgByDistance => 'Average per arrow by distance';

  @override
  String avgPerArrow(String value) {
    return 'avg $value per arrow';
  }

  @override
  String get recognitionAccuracy => 'Recognition accuracy';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% kept';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString kept · $correctedString corrected';
  }

  @override
  String get noArrowsYet => 'no arrows yet';

  @override
  String get addEquipment => 'Add equipment';

  @override
  String get editEquipment => 'Edit equipment';

  @override
  String get showArchived => 'Show archived';

  @override
  String get noSpecs => 'No specs yet';

  @override
  String archivedName(String name) {
    return '$name (archived)';
  }

  @override
  String copyName(String name) {
    return '$name (copy)';
  }

  @override
  String get edit => 'Edit';

  @override
  String get duplicate => 'Duplicate';

  @override
  String get unarchive => 'Unarchive';

  @override
  String get archive => 'Archive';

  @override
  String get save => 'Save';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldType => 'Type';

  @override
  String get equipmentTypeRecurve => 'Recurve';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Traditional';

  @override
  String get equipmentTypeLongbow => 'Longbow';

  @override
  String get equipmentTypeHistorical => 'Historical';

  @override
  String get equipmentTypeHorsebow => 'Mongolian horsebow';

  @override
  String get equipmentTypeOther => 'Other';

  @override
  String get sectionBow => 'Bow';

  @override
  String get sectionAccessories => 'Accessories';

  @override
  String get sectionSightMarks => 'Sight marks';

  @override
  String get sectionArrows => 'Arrows';

  @override
  String get sectionNotes => 'Notes';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Limbs';

  @override
  String get fieldBow => 'Bow';

  @override
  String get fieldCamType => 'Cam type';

  @override
  String get fieldLetOff => 'Let-off';

  @override
  String get fieldConstruction => 'Construction';

  @override
  String get fieldMaterial => 'Material';

  @override
  String get fieldDrawWeight => 'Draw weight';

  @override
  String get fieldDrawLength => 'Draw length';

  @override
  String get fieldBraceHeight => 'Brace height';

  @override
  String get fieldTiller => 'Tiller';

  @override
  String get fieldStringMaterial => 'String material';

  @override
  String get fieldStringStrands => 'String strands';

  @override
  String get fieldNockingPoint => 'Nocking point';

  @override
  String get fieldSight => 'Sight';

  @override
  String get fieldStabilizers => 'Stabilizers';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Arrow rest';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep sight';

  @override
  String get fieldReleaseAid => 'Release aid';

  @override
  String get fieldShaft => 'Shaft';

  @override
  String get fieldSpine => 'Spine';

  @override
  String get fieldCutLength => 'Cut length';

  @override
  String get fieldPointType => 'Point type';

  @override
  String get fieldPointWeight => 'Point weight';

  @override
  String get fieldFletching => 'Fletching';

  @override
  String get fieldNocks => 'Nocks';

  @override
  String get fieldNotes => 'Tuning / setup notes';

  @override
  String get fieldDistanceM => 'Distance (m)';

  @override
  String get fieldElevation => 'Elevation';

  @override
  String get fieldWindage => 'Windage';

  @override
  String get fieldNote => 'Note';

  @override
  String get removeSightMark => 'Remove sight mark';

  @override
  String get addSightMark => 'Add sight mark';

  @override
  String get handednessRight => 'Right-handed';

  @override
  String get handednessLeft => 'Left-handed';

  @override
  String get equipmentNameRequired => 'Enter a name';

  @override
  String get validationNumber => 'Enter a number';

  @override
  String get validationWholeNumber => 'Enter a whole number';

  @override
  String get validationPositive => 'Must be greater than 0';

  @override
  String get validationLetOffRange => 'Enter a value between 0 and 100';

  @override
  String get validationSightMarkDistance => 'Enter the distance';

  @override
  String get validationSightMarkElevation => 'Enter the elevation';

  @override
  String get sightMarkScaleHint => 'Scale reading';

  @override
  String get manageEquipment => 'Manage equipment';

  @override
  String get noneOption => 'None';

  @override
  String get roundsTitle => 'Rounds';

  @override
  String get outdoorGroup => 'Outdoor';

  @override
  String get indoorGroup => 'Indoor';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString arrows · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total arrows · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10-zone';

  @override
  String get roundScoringX => 'X ring';

  @override
  String get roundScoringSixRing => '6-ring, X';

  @override
  String get roundScoringField => '6–1, no X';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => 'inner 10 = 10, outer gold 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'The international outdoor 720: recurve\'s long-distance qualification round.';

  @override
  String get roundFormatWa720Compound =>
      'The compound outdoor 720, with 10–5 scoring on the 80 cm six-ring face.';

  @override
  String get roundFormatWa720Barebow =>
      'The barebow outdoor 720: 122 cm ten-zone scoring at 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'The indoor 18 m round on vertical three-spot faces; each spot scores 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'The indoor compound round: the inner ten scores 10, the rest of the gold 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Kings of Archery qualification for recurve: the complete yellow scores 10, with the two inner rings counting as X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Kings of Archery qualification for barebow, using the recurve ruleset.';

  @override
  String get roundFormatKoa30Compound =>
      'Kings of Archery qualification for compound: X and the 10-ring score 10, the outer gold 9.';

  @override
  String get freePractice => 'Free practice';

  @override
  String get freePracticeHint => 'Any face, any distance — ends of any size';

  @override
  String get blankBale => 'Blank bale';

  @override
  String get blankBaleHint =>
      'Tuning without rings — tap impacts, read the group';

  @override
  String get baleDiameterLabel => 'Bale';

  @override
  String get nextEnd => 'Next end';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Free practice · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Practice ends before scoring';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString arrows / practice end';
  }

  @override
  String get arrowsPerEndLabel => 'Arrows per end';

  @override
  String get lineBreakerTitle => 'Line-breaker scoring';

  @override
  String get lineBreakerDescription =>
      'WA rules: a shaft touching a line scores the higher value. Off scores strictly by arrow point.';

  @override
  String get xRingTitle => 'X ring (inner ten)';

  @override
  String get xRingDescription =>
      'Counts arrows in the inner ten as X. Defaults to the face: World Archery prints the X ring only on 122/80 cm faces.';

  @override
  String get autoBeginTitle => 'Auto-start scoring';

  @override
  String get autoBeginDescription =>
      'After the configured practice ends, the face-change question starts the round on its own';

  @override
  String get start => 'Start';

  @override
  String get distanceLabel => 'Distance';

  @override
  String get faceLabel => 'Face';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Practice end $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Practice end $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — practice';
  }

  @override
  String get notScored => 'not scored';

  @override
  String get practiceNote =>
      'Practice arrows are recorded but never counted toward the round score.';

  @override
  String get beginScoring => 'Begin scoring';

  @override
  String get keepPracticing => 'Keep practicing';

  @override
  String get facesChangedTitle => 'Faces changed after practice?';

  @override
  String get facesChangedBody =>
      'Practice arrows leave holes. If the faces were changed, practice holes are forgotten; if not, they count as known holes for later photo scoring.';

  @override
  String get sameFaces => 'Same faces';

  @override
  String get changed => 'Changed';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'End $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Add end photo';

  @override
  String get photoAttachedTooltip => 'End photo (tap to view or retake)';

  @override
  String get photoReplacedNote => 'Photo replaced — the end\'s scores stay';

  @override
  String get cameraPermissionMessage =>
      'Camera access is needed to photograph ends — allow it in Settings and come back, or cancel and pick from the gallery';

  @override
  String get captureInAppUnavailable =>
      'In-app camera unavailable — using the system camera';

  @override
  String get switchToPad => 'Switch to value pad';

  @override
  String get switchToTarget => 'Switch to target';

  @override
  String get captureFailedPlain =>
      'Could not use that photo — nothing was saved.';

  @override
  String captureFailedHeic(String error) {
    return 'Could not use that photo: unsupported format — the platform could not convert it to JPEG (a HEIC this device cannot decode?). ($error)';
  }

  @override
  String get viewPhoto => 'View photo';

  @override
  String get scoreOnPhoto => 'Score on this photo';

  @override
  String get retakePhoto => 'Retake with camera';

  @override
  String get takePhoto => 'Take photo';

  @override
  String get chooseFromGallery => 'Choose from gallery';

  @override
  String get noRunRecords => 'No recognition data recorded for this photo';

  @override
  String get recognitionRuns => 'Recognition runs';

  @override
  String get shareRunRecords => 'Share recognition data';

  @override
  String get close => 'Close';

  @override
  String get newPaperFromNextEnd => 'New paper from next end';

  @override
  String get newPaperDialogTitle => 'New paper from next end?';

  @override
  String get newPaperDialogBody =>
      'Hole tracking resets: arrows on the fresh paper no longer match holes shot before it. Arrows already in the current end stay on the old paper.';

  @override
  String get markNewPaper => 'Mark new paper';

  @override
  String get endSession => 'End session';

  @override
  String get sessionEnded => 'Session ended';

  @override
  String get historyEnded => 'Ended';

  @override
  String historyEndedProgress(int completed, int total) {
    return 'Ended · $completed/$total ends';
  }

  @override
  String get endSessionDialogTitle => 'End session?';

  @override
  String get endSessionDialogBody =>
      'This session will be final. You can review its score and statistics, but you won\'t be able to resume shooting or add arrows.';

  @override
  String get endSessionConfirm => 'End session';

  @override
  String get done => 'Done';

  @override
  String get sessionActionsTooltip => 'Session actions';

  @override
  String get undoLastArrow => 'Undo last arrow';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Duplicate-spot miss: was $notation, scores M';
  }

  @override
  String wasLabel(String notation) {
    return 'was $notation';
  }

  @override
  String get statTotal => 'Total';

  @override
  String get statAvg => 'Avg';

  @override
  String get statSpread => 'Spread';

  @override
  String statSpreadCm(String value) {
    return 'spread $value cm';
  }

  @override
  String get noEndsYet => 'No ends yet';

  @override
  String get roundComplete => 'Round complete';

  @override
  String avgGroupSpread(String value) {
    return 'avg group spread $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'with $name';
  }

  @override
  String get arrowValues => 'Arrow values';

  @override
  String get restartRound => 'Restart round';

  @override
  String get newPersonalBest => 'New personal best';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Personal best $totalString';
  }

  @override
  String get tiesAheadOnCountback => 'Ties your best — ahead on countback';

  @override
  String get tiesBehindOnCountback => 'Ties your best — behind on countback';

  @override
  String get tiesEqualByCountback => 'Ties your best — equal by countback';

  @override
  String get autoCalibrationUnavailable => 'Automatic calibration unavailable';

  @override
  String get autoCalibrationFailed => 'Automatic calibration failed';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — tap the four ring extremes';
  }

  @override
  String get calibrationInvalidPoints =>
      'Those points do not define a face — tap the four ring extremes again';

  @override
  String get recalibrate => 'recalibrate';

  @override
  String get looksLikeSpotFace => 'This looks like a 3-spot face';

  @override
  String get scoreWithoutPhoto => 'Score without the photo';

  @override
  String get ringsDontMatch => 'The rings don\'t match this face';

  @override
  String get selectionQuestion => 'Which target? Tap the one you\'re scoring';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Select target $numberString';
  }

  @override
  String get recognizing => 'Recognizing…';

  @override
  String get recognitionFailed => 'Recognition failed — tap to score';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString arrows missing — tap where they went',
      one: '$countString arrow missing — tap where they went',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Calibrating…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tap the $edge edge of the outer ring ($indexString of $totalString)';
  }

  @override
  String get edgeTop => 'top';

  @override
  String get edgeRight => 'right';

  @override
  String get edgeBottom => 'bottom';

  @override
  String get edgeLeft => 'left';

  @override
  String get dataSectionTitle => 'Data';

  @override
  String get exportDataTitle => 'Export data';

  @override
  String get exportDataDescription =>
      'One archive with every session, photo and recognition record, saved through the share sheet. App settings are not included.';

  @override
  String get importDataTitle => 'Import data';

  @override
  String get importDataDescription =>
      'Restores an export, replacing everything stored on this device. App settings are untouched.';

  @override
  String get importConfirmTitle => 'Replace all data?';

  @override
  String get importConfirmBody =>
      'The backup replaces every session, photo and equipment profile on this device. This cannot be undone.';

  @override
  String get importConfirmAction => 'Replace';

  @override
  String get importSuccess => 'Backup restored';

  @override
  String exportFailed(String error) {
    return 'Export failed: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import failed: $error';
  }

  @override
  String get importNotBackup => 'That file is not an Upshot backup';

  @override
  String get importNewerSchema =>
      'The backup is from a newer app version — update the app first';

  @override
  String get importCorrupt => 'The backup is damaged';

  @override
  String get importSessionActive => 'End the running session before importing';

  @override
  String get adminTitle => 'Admin';

  @override
  String get adminDescription =>
      'Operator tools for the collection service: enrollment codes, pending requests, device promotion';

  @override
  String adminPendingCount(Object count) {
    return '$count enrollment requests waiting';
  }

  @override
  String get adminConnectionTitle => 'Service connection';

  @override
  String get adminEndpointLabel => 'Service endpoint';

  @override
  String get adminTokenLabel => 'Admin token';

  @override
  String get adminSecretLabel => 'Promotion secret';

  @override
  String get adminSecretHint =>
      'From this device\'s promotion — its signature plus this secret open the admin surface';

  @override
  String get adminCheckConnection => 'Check connection';

  @override
  String adminServiceVersion(String version) {
    return 'Service version: $version';
  }

  @override
  String get adminNotConfigured =>
      'Set the endpoint and an admin credential first — the admin token or this device\'s promotion secret';

  @override
  String get adminBadEndpoint => 'The endpoint is not a valid URL';

  @override
  String get endpointInsecure =>
      'The endpoint must use https — plain http only for localhost';

  @override
  String get adminCodesTitle => 'Enrollment codes';

  @override
  String get adminMintCodes => 'Mint codes';

  @override
  String adminCodeExpires(String date) {
    return 'Valid until $date';
  }

  @override
  String get adminCopyCode => 'Copy code';

  @override
  String get adminCodeCopied => 'Code copied';

  @override
  String get adminPendingTitle => 'Pending enrollments';

  @override
  String get adminPendingEmpty =>
      'No pending enrollment requests. Refresh to check again.';

  @override
  String adminPendingSince(String date) {
    return 'Requested $date';
  }

  @override
  String get adminRefresh => 'Refresh';

  @override
  String get adminApprove => 'Approve';

  @override
  String get adminReject => 'Reject';

  @override
  String get adminPromoteTitle => 'Promote a device';

  @override
  String get adminPromoteDescription =>
      'Give a registered device admin rights by its device id';

  @override
  String get adminPromoteDeviceIdLabel => 'Device id';

  @override
  String get adminPromoteAction => 'Promote';

  @override
  String adminPromoted(String adminId) {
    return 'Promoted; admin id $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Promotion secret';

  @override
  String get adminPromotedSecretBody =>
      'Hand this to the promoted device\'s owner: it goes into the Promotion secret field on their admin screen, and it is shown exactly this once.';

  @override
  String get adminPromotedSecretCopy => 'Copy secret';

  @override
  String get adminSecretCopied => 'Secret copied';

  @override
  String adminActionFailed(String error) {
    return 'Action failed: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Share recognition data';

  @override
  String get recognitionDataToggleDescription =>
      'Optional — the consent screen shows exactly what would be sent';

  @override
  String get consentPolicyLink => 'Full privacy policy';

  @override
  String get consentEnable => 'Enable';

  @override
  String get consentTitle => 'Help improve Upshot’s recognition engines.';

  @override
  String get consentWhat =>
      'If you opt in, Upshot will send the recognition results and your corrections, target and calibration information, and a copy of the photo reduced to 1024 pixels on its long edge (never the original). These contributions are linked only to a device-generated identifier: no account, email address or name. Location and camera metadata are stripped. Contributions are used only to train and evaluate Upshot’s recognition engines; they are not published or redistributed as a dataset.';

  @override
  String get consentRights =>
      'This is entirely optional and off until you switch it on. You can switch it off at any time and request permanent deletion of everything your device contributed; rejoining uses a new service identity. Unreviewed images are deleted after 30 days; images approved for training are deleted after 90 days. Recognition records are kept while the program runs.';

  @override
  String get consentNot =>
      'No analytics, advertising or tracking. Nothing else leaves your phone.';

  @override
  String get consentClosing =>
      'By enabling this setting, you consent to the collection and use described above.';

  @override
  String get aboutAuthorsTitle => 'Authors';

  @override
  String get aboutAcknowledgement => 'With the support of Millennium Archers';

  @override
  String get aboutLicenseTitle => 'License';

  @override
  String get aboutSupportTitle => 'Support the project';

  @override
  String get enrollmentTitle => 'Enrollment';

  @override
  String get enrollmentDescription =>
      'Enroll this device in the recognition-data program';

  @override
  String get enrollmentAppTokenLabel => 'App token';

  @override
  String get enrollmentStatusTitle => 'Status';

  @override
  String get enrollmentUnknown => 'Not enrolled yet';

  @override
  String get enrollmentEnrolled => 'Enrolled — this device can contribute';

  @override
  String get enrollmentPending => 'Awaiting approval — the operator decides';

  @override
  String get enrollmentRejected => 'Rejected — request again or use a code';

  @override
  String get enrollmentExpired => 'Request expired — try again';

  @override
  String get enrollmentDead =>
      'This identity was deleted on the service. Deleting is permanent: a fresh identity is the only way back.';

  @override
  String get enrollmentStartFresh => 'Start fresh';

  @override
  String get enrollmentCodeLabel => 'Enrollment code';

  @override
  String get enrollmentEnroll => 'Enroll';

  @override
  String get enrollmentScan => 'Scan code';

  @override
  String get enrollmentRequest => 'Request access';

  @override
  String get enrollmentCheck => 'Check status';

  @override
  String get enrollmentContact => 'Contact the operator';

  @override
  String get enrollmentPendingHint =>
      'Requests are reviewed by hand. Nothing personal is collected or needed — the operator sees only the device ID above.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Set the service endpoint first';

  @override
  String get enrollmentNotConfiguredAppToken => 'Enter the app token first';

  @override
  String get enrollmentCodeRequired => 'Enter an enrollment code first';

  @override
  String get qrScanTitle => 'Scan enrollment code';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Connect to $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'This enrollment code comes from $host. The run records and photos you contribute will be sent there.';
  }

  @override
  String get enrollmentConfirmAction => 'Connect';

  @override
  String get enrollmentQrUnsupported =>
      'This QR code needs a newer version of the app.';

  @override
  String get enrollmentAppTokenRefused =>
      'The service refused this app\'s token. If you entered it by hand, check it; otherwise this app version is too old — update it.';

  @override
  String get dismissProposal => 'Dismiss this proposal';

  @override
  String proposalSemantics(String value) {
    return 'Arrow proposal, value $value — tap to confirm';
  }

  @override
  String promotableSemantics(String value) {
    return 'Known hole, value $value — tap to count it in this end';
  }

  @override
  String get enrollmentDeleteData => 'Delete your data from the service';

  @override
  String get enrollmentDeleteDataDescription =>
      'Every uploaded run record and photo leaves the service for good; nothing on this phone is touched';

  @override
  String get enrollmentDeleteConfirmTitle => 'Delete everything?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'All run records and photos this device uploaded are deleted from the service permanently. This does not affect anything stored on this phone.';

  @override
  String get enrollmentDeleteConfirmAction => 'Delete';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objects deleted from the service';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Tap the $edge edge of the $spot\'s outer ring ($index of $total)';
  }

  @override
  String get sheetSpotTop => 'top spot';

  @override
  String get sheetSpotMiddle => 'middle spot';

  @override
  String get sheetSpotBottom => 'bottom spot';

  @override
  String get sheetSpotBottomLeft => 'bottom-left spot';

  @override
  String get sheetSpotBottomRight => 'bottom-right spot';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString spots placed from the sheet layout',
      one: '$countString spot placed from the sheet layout',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Impact detection';

  @override
  String get sessionReflectionTitle => 'Session Reflection';

  @override
  String get sessionReflectionAddButton => 'Add reflection';

  @override
  String get sessionReflectionEditButton => 'Edit reflection';

  @override
  String get sessionReflectionViewButton => 'View reflection';

  @override
  String get sessionReflectionOptionalNote => 'All text fields are optional.';

  @override
  String get reflectionFeelingTitle => 'How did you feel today?';

  @override
  String get reflectionFeelingGreat => 'Great';

  @override
  String get reflectionFeelingGood => 'Good';

  @override
  String get reflectionFeelingOkay => 'Okay';

  @override
  String get reflectionFeelingBad => 'Bad';

  @override
  String get reflectionFitnessTitle => 'How was your fitness / energy?';

  @override
  String get reflectionFitnessHigh => 'High';

  @override
  String get reflectionFitnessGood => 'Good';

  @override
  String get reflectionFitnessLow => 'Low';

  @override
  String get reflectionFitnessExhausted => 'Exhausted';

  @override
  String get reflectionFocusTitle => 'What was your main focus?';

  @override
  String get reflectionFocusTechnique => 'Technique';

  @override
  String get reflectionFocusConsistency => 'Consistency';

  @override
  String get reflectionFocusMental => 'Mental focus';

  @override
  String get reflectionFocusScoring => 'Scoring / performance';

  @override
  String get reflectionFocusPhysical => 'Physical training';

  @override
  String get reflectionFocusOther => 'Other';

  @override
  String get reflectionFocusDetailsLabel => 'Focus details';

  @override
  String get reflectionProgressTitle => 'Did you make progress?';

  @override
  String get reflectionProgressYes => 'Yes';

  @override
  String get reflectionProgressSome => 'Some';

  @override
  String get reflectionProgressNo => 'No';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progress: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'What went well?';

  @override
  String get reflectionImprovedTitle => 'What could be improved?';

  @override
  String get reflectionNotesTitle => 'Notes';

  @override
  String get saveReflection => 'Save reflection';

  @override
  String get sessionReflectionLoadFailed => 'Could not load the reflection.';

  @override
  String get sessionReflectionSaveFailed => 'Could not save the reflection.';

  @override
  String get retry => 'Retry';
}
