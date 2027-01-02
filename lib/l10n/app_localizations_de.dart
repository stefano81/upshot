// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get settingsTitle => 'Einstellungen';

  @override
  String get aboutTitle => 'Über';

  @override
  String get versionTitle => 'Version';

  @override
  String get sourceCodeTitle => 'Quellcode';

  @override
  String get engineDescription =>
      'Hybrid (Standard): führt Peak und KI zusammen aus und führt doppelte Treffer zusammen, wobei Übereinstimmungen stärker gewichtet werden. Peak: Scheiben-Template-Abgleich. Holes: OpenCV, sofern die native Bibliothek verfügbar ist, andernfalls die reine Dart-Engine.';

  @override
  String get engineAiLabel => 'KI';

  @override
  String get engineAiDescription =>
      'KI: die kompakte, mit AnyUp trainierte neuronale Engine – experimentell. Mit synthetischen Auflagen trainiert; auf echten Fotos liegt sie in der aktuellen Proxy-Auswertung hinter der bisherigen Engine, daher muss jeder Vorschlag bestätigt werden.';

  @override
  String get photoHelpTitle => 'Hilfe zur Fotowertung';

  @override
  String get photoHelpIntro =>
      'Die Fotowertung ist optional. Die manuelle Wertung funktioniert mit oder ohne Foto gleich.';

  @override
  String get photoHelpAlignmentTitle => 'Ausrichtung der Auflage';

  @override
  String get photoHelpAlignmentBody =>
      'Findet die Ringe des Ziels auf dem Foto, damit deine Tippungen und erkannte Treffer der richtigen Punktzahl zugeordnet werden. Wenn die automatische Ausrichtung nicht sicher genug ist, tippe selbst auf die vier äußersten Punkte der Ringe. Du kannst jederzeit neu kalibrieren.';

  @override
  String get photoHelpImpactTitle => 'Treffererkennung';

  @override
  String get photoHelpImpactBody =>
      'Schlägt Pfeillöcher im ausgerichteten Foto vor. Du bestätigst, verschiebst oder verwirfst jeden Vorschlag; ohne deine Bestätigung wird nichts gewertet. Wenn die Erkennung fehlschlägt, werte weiter manuell.';

  @override
  String get photoHelpManualTitle => 'Manuelle Wege';

  @override
  String get photoHelpManualBody =>
      'Manuelle Wertung, manuelle Kalibrierung und das Korrigieren von Vorschlägen sind unterstützte Wege, keine Fehlerzustände.';

  @override
  String get photoHelpTechnicalTitle => 'Engines und Ausrichtungsmodi';

  @override
  String get helpTooltip => 'Hilfe';

  @override
  String get unitsTitle => 'Einheiten';

  @override
  String get unitsImperial => 'Imperial';

  @override
  String get unitsMetric => 'Metrisch';

  @override
  String get unitsDescription =>
      'Wie Messwerte angezeigt werden (Ausrüstung: Zuggewicht, Auszugslänge, …). Gespeicherte Werte ändern sich beim Umschalten nie.';

  @override
  String get themeTitle => 'Design';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Hell';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeDescription =>
      'Das Erscheinungsbild der App: hell, dunkel oder wie vom System eingestellt.';

  @override
  String get lensSizeTitle => 'Lupe';

  @override
  String get lensSizeSmall => 'Klein';

  @override
  String get lensSizeMedium => 'Mittel';

  @override
  String get lensSizeLarge => 'Groß';

  @override
  String get lensSizeExtraLarge => 'Sehr groß';

  @override
  String get lensSizeDescription =>
      'Wie groß der Lupenkreis ist, wenn du Pfeile mit langem Drücken platzierst.';

  @override
  String get lensReadoutTitle => 'Punktvorschau';

  @override
  String get lensReadoutDescription =>
      'Beim Platzieren von Pfeilen mit der Lupe den Wert anzeigen, den ein Loslassen einträgt.';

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
  String get languageTitle => 'Sprache';

  @override
  String get languageLabel => 'Sprache';

  @override
  String get languageSystemDefault => 'Systemstandard';

  @override
  String get recordRecognitionTitle => 'Erkennungsdaten aufzeichnen';

  @override
  String get recordRecognitionDescription =>
      'Speichert jeden Erkennungsdurchlauf — die Vorschläge und deine Korrekturen — als lokale JSON-Datei neben dem Foto, um die Erkennung zu verbessern. Wird nie hochgeladen; Export über den Fotobetrachter. Standardmäßig aus.';

  @override
  String get recognitionDataSectionTitle => 'Erkennungsdaten';

  @override
  String get settingsTooltip => 'Einstellungen';

  @override
  String get newSessionTitle => 'Neue Session';

  @override
  String get newSessionSubtitle => 'Runden und freies Training';

  @override
  String get equipmentTitle => 'Ausrüstung';

  @override
  String get equipmentEmpty => 'Noch nichts eingerichtet';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Profile',
      one: '$countString Profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statistik';

  @override
  String get statsEmpty => 'Keine gewerteten Sessions';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Sessions',
      one: '$countString Session',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Verlauf';

  @override
  String get noSessions => 'Noch keine Sessions';

  @override
  String get emptyHistorySubtitle =>
      'Deine gewerteten Runden und dein Training erscheinen hier';

  @override
  String get lastSessionJustNow => 'letzte Session gerade eben';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'letzte Session vor $timeAgo';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count Min.';
  }

  @override
  String timeAgoHours(int count) {
    return '$count Std.';
  }

  @override
  String timeAgoDays(int count) {
    return '$count T';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count W';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count Mon.';
  }

  @override
  String timeAgoYears(int count) {
    return '$count J.';
  }

  @override
  String get firstRunHint =>
      'Start hier: eine Runde wählen — oder freies Training und einfach schießen.';

  @override
  String get firstRunHintTitle => 'Starte deine erste Session';

  @override
  String get firstRunHintAction => 'Session starten';

  @override
  String get deleteSession => 'Session löschen';

  @override
  String get groupingStats => 'Gruppierungsstatistik';

  @override
  String get delete => 'Löschen';

  @override
  String get historyResume => 'fortsetzen';

  @override
  String get historyIncomplete => 'Unvollständig';

  @override
  String get historyPracticeOnly => 'Nur Training';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString Pfeile';
  }

  @override
  String get deleteDialogTitle => 'Session löschen?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" wird endgültig entfernt, Fotos inklusive.';
  }

  @override
  String get deleteEquipmentTitle => 'Ausrüstung löschen?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" wird endgültig entfernt.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Sessions',
      one: '$countString Session',
    );
    return '\"$name\" wurde von $_temp0 verwendet. Diese Sessions behalten ihre Ergebnisse und Daten und werden ohne Ausrüstungs-Tag angezeigt.';
  }

  @override
  String get cancel => 'Abbrechen';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString Pkt';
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
    return 'ø $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Pfeile';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'mit $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Gruppierung — ganze Session';

  @override
  String get needPositions =>
      'Weniger als zwei positionierte Pfeile. Tippe auf die Scheibe (oder auf das Pass-Foto), um Positionen zu sammeln.';

  @override
  String get medianRadius => 'Medianer Radius';

  @override
  String get meanRadius => 'Mittlerer Radius';

  @override
  String get extremeSpread => 'Größte Streuung';

  @override
  String get groupCenter => 'Gruppenzentrum';

  @override
  String offsetRight(String value) {
    return '$value cm rechts';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm links';
  }

  @override
  String offsetLow(String value) {
    return '$value cm tief';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm hoch';
  }

  @override
  String get onCenter => 'im Zentrum';

  @override
  String get replaySession => 'Session abspielen';

  @override
  String get faceViewPoints => 'Treffer';

  @override
  String get faceViewGrouping => 'Gruppierung';

  @override
  String get faceViewDensity => 'Dichte';

  @override
  String get densitySemantics =>
      'Trefferdichte je Blatt: je tiefer das Gold, desto mehr Pfeile landen dort';

  @override
  String get densityModeOverall => 'Gesamt';

  @override
  String get densityModePerSpot => 'Je Ziel';

  @override
  String get impactPatterns => 'Trefferbilder';

  @override
  String get impactGroupByFaceDistance => 'Blatt & Distanz';

  @override
  String get impactGroupByFace => 'Blatt';

  @override
  String spotCountLabel(int count) {
    return '$count-Blatt';
  }

  @override
  String get untaggedEquipment => 'Ohne Equipment';

  @override
  String get impactFirstHalf => 'Erste Hälfte';

  @override
  String get impactSecondHalf => 'Zweite Hälfte';

  @override
  String get noEquipment => 'Ohne Equipment';

  @override
  String get perEnd => 'Je Pass';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Pass $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'Median $median cm · Streuung $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Pfeil $shownString von $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'Median $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Ziel $indexString';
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
      'Median-Gruppierung je Pass. Tippen, um zu einer Pass zu springen.';

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Abspielen';

  @override
  String get replayPosition => 'Wiedergabeposition';

  @override
  String get targetFaceSemantics =>
      'Zielscheibe. Tippe, wo der Pfeil getroffen hat, um ihn zu werten.';

  @override
  String get statsNoSessions => 'Noch keine gewerteten Sessions';

  @override
  String get statSessions => 'Sessions';

  @override
  String get statArrows => 'Pfeile';

  @override
  String get statAvgArrow => 'ø / Pfeil';

  @override
  String get avgByDistance => 'Durchschnitt je Pfeil nach Entfernung';

  @override
  String avgPerArrow(String value) {
    return 'ø $value je Pfeil';
  }

  @override
  String get recognitionAccuracy => 'Erkennungsgenauigkeit';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% übernommen';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString übernommen · $correctedString korrigiert';
  }

  @override
  String get noArrowsYet => 'noch keine Pfeile';

  @override
  String get addEquipment => 'Ausrüstung hinzufügen';

  @override
  String get editEquipment => 'Ausrüstung bearbeiten';

  @override
  String get showArchived => 'Archivierte zeigen';

  @override
  String get noSpecs => 'Noch keine Daten';

  @override
  String archivedName(String name) {
    return '$name (archiviert)';
  }

  @override
  String copyName(String name) {
    return '$name (Kopie)';
  }

  @override
  String get edit => 'Bearbeiten';

  @override
  String get duplicate => 'Duplizieren';

  @override
  String get unarchive => 'Wiederherstellen';

  @override
  String get archive => 'Archivieren';

  @override
  String get save => 'Speichern';

  @override
  String get fieldName => 'Name';

  @override
  String get fieldType => 'Typ';

  @override
  String get equipmentTypeRecurve => 'Recurve';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Traditionell';

  @override
  String get equipmentTypeLongbow => 'Langbogen';

  @override
  String get equipmentTypeHistorical => 'Historisch';

  @override
  String get equipmentTypeHorsebow => 'Mongolischer Pferdebogen';

  @override
  String get equipmentTypeOther => 'Andere';

  @override
  String get sectionBow => 'Bogen';

  @override
  String get sectionAccessories => 'Zubehör';

  @override
  String get sectionSightMarks => 'Visiermarken';

  @override
  String get sectionArrows => 'Pfeile';

  @override
  String get sectionNotes => 'Notizen';

  @override
  String get fieldRiser => 'Mittelteil';

  @override
  String get fieldLimbs => 'Wurfarme';

  @override
  String get fieldBow => 'Bogen';

  @override
  String get fieldCamType => 'Cam-Typ';

  @override
  String get fieldLetOff => 'Let-off (Zugkraftabfall)';

  @override
  String get fieldConstruction => 'Bauweise';

  @override
  String get fieldMaterial => 'Material';

  @override
  String get fieldDrawWeight => 'Zuggewicht';

  @override
  String get fieldDrawLength => 'Auszugslänge';

  @override
  String get fieldBraceHeight => 'Standhöhe';

  @override
  String get fieldTiller => 'Tiller (Abstand)';

  @override
  String get fieldStringMaterial => 'Sehnenmaterial';

  @override
  String get fieldStringStrands => 'Sehnenstränge';

  @override
  String get fieldNockingPoint => 'Nockpunkt';

  @override
  String get fieldSight => 'Visierung';

  @override
  String get fieldStabilizers => 'Stabilisatoren';

  @override
  String get fieldClicker => 'Klicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Pfeilauflage';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Release';

  @override
  String get fieldShaft => 'Schaft';

  @override
  String get fieldSpine => 'Spine (Biegesteifigkeit)';

  @override
  String get fieldCutLength => 'Schnittlänge';

  @override
  String get fieldPointType => 'Spitzentyp';

  @override
  String get fieldPointWeight => 'Spitzengewicht';

  @override
  String get fieldFletching => 'Befiederung';

  @override
  String get fieldNocks => 'Nocken';

  @override
  String get fieldNotes => 'Tuning-/Setup-Notizen';

  @override
  String get fieldDistanceM => 'Entfernung (m)';

  @override
  String get fieldElevation => 'Höhe';

  @override
  String get fieldWindage => 'Seite';

  @override
  String get fieldNote => 'Notiz';

  @override
  String get removeSightMark => 'Visiermarke entfernen';

  @override
  String get addSightMark => 'Visiermarke hinzufügen';

  @override
  String get handednessRight => 'Rechtshänder';

  @override
  String get handednessLeft => 'Linkshänder';

  @override
  String get equipmentNameRequired => 'Namen eingeben';

  @override
  String get validationNumber => 'Zahl eingeben';

  @override
  String get validationWholeNumber => 'Ganze Zahl eingeben';

  @override
  String get validationPositive => 'Muss größer als 0 sein';

  @override
  String get validationLetOffRange => 'Wert zwischen 0 und 100 eingeben';

  @override
  String get validationSightMarkDistance => 'Entfernung eingeben';

  @override
  String get validationSightMarkElevation => 'Höhe eingeben';

  @override
  String get sightMarkScaleHint => 'Skalenwert';

  @override
  String get manageEquipment => 'Ausrüstung verwalten';

  @override
  String get noneOption => 'Keine';

  @override
  String get roundsTitle => 'Runden';

  @override
  String get outdoorGroup => 'Outdoor';

  @override
  String get indoorGroup => 'Halle';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString Pfeile · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total Pfeile · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10-Zonen';

  @override
  String get roundScoringX => 'X-Ring';

  @override
  String get roundScoringSixRing => '6-Ring, X';

  @override
  String get roundScoringField => '6–1, ohne X';

  @override
  String get roundScoringThreeSpot => '3-Spot, 10–6';

  @override
  String get roundScoringInnerTen => 'innere 10 = 10, äußeres Gold 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Die internationale Freiluft-720: die Langdistanz-Qualifikationsrunde im Recurve.';

  @override
  String get roundFormatWa720Compound =>
      'Die Compound-Freiluft-720 mit 10–5-Wertung auf der 80-cm-Auflage mit sechs Ringen.';

  @override
  String get roundFormatWa720Barebow =>
      'Die Barebow-Freiluft-720: 10-Zonen-Wertung auf 122 cm bei 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Die Hallenrunde über 18 m auf vertikalen Dreifach-Auflagen; jeder Spot zählt 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'Die Hallen-Compound-Runde: die innere Zehn zählt 10, das übrige Gold 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Kings-of-Archery-Qualifikation für Recurve: das gesamte Gelb zählt 10, die beiden inneren Ringe zählen als X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Kings-of-Archery-Qualifikation für Barebow nach dem Recurve-Regelwerk.';

  @override
  String get roundFormatKoa30Compound =>
      'Kings-of-Archery-Qualifikation für Compound: X und der 10er-Ring zählen 10, das äußere Gold 9.';

  @override
  String get freePractice => 'Freies Training';

  @override
  String get freePracticeHint =>
      'Jede Scheibe, jede Distanz — Pässe jeder Länge';

  @override
  String get blankBale => 'Blankbale';

  @override
  String get blankBaleHint =>
      'Tuning ohne Ringe — Treffer antippen, Gruppe beobachten';

  @override
  String get baleDiameterLabel => 'Bale';

  @override
  String get nextEnd => 'Nächste Pass';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Freies Training · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Trainingspassen vor der Wertung';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Pfeile / Trainingspass';
  }

  @override
  String get arrowsPerEndLabel => 'Pfeile pro Pass';

  @override
  String get lineBreakerTitle => 'Wertung bei Linienberührung';

  @override
  String get lineBreakerDescription =>
      'WA-Regeln: Ein Schaft, der eine Linie berührt, erhält den höheren Wert. Aus: strikte Wertung nach Pfeilspitze.';

  @override
  String get xRingTitle => 'X-Ring (innerer Zehner)';

  @override
  String get xRingDescription =>
      'Zählt Pfeile im inneren Zehner als X. Folgt standardmäßig der Auflage: Die World Archery druckt den X-Ring nur auf 122/80-cm-Auflagen.';

  @override
  String get autoBeginTitle => 'Wertung automatisch starten';

  @override
  String get autoBeginDescription =>
      'Nach den eingestellten Übungs-Pässen stellt sich die Frage zum Blattwechsel selbst und startet die Runde';

  @override
  String get start => 'Starten';

  @override
  String get distanceLabel => 'Entfernung';

  @override
  String get faceLabel => 'Auflage';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Trainingspass $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Trainingspass $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — Training';
  }

  @override
  String get notScored => 'nicht gewertet';

  @override
  String get practiceNote =>
      'Trainingspfeile werden aufgezeichnet, zählen aber nie zur Rundenwertung.';

  @override
  String get beginScoring => 'Wertung beginnen';

  @override
  String get keepPracticing => 'Weiter üben';

  @override
  String get facesChangedTitle => 'Auflagen nach dem Training gewechselt?';

  @override
  String get facesChangedBody =>
      'Trainingspfeile hinterlassen Löcher. Wurden die Auflagen gewechselt, werden Trainingslöcher verworfen; wenn nicht, zählen sie als bekannte Löcher für die Foto-Wertung.';

  @override
  String get sameFaces => 'Gleiche Auflagen';

  @override
  String get changed => 'Gewechselt';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Pass $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Pass-Foto hinzufügen';

  @override
  String get photoAttachedTooltip =>
      'Pass-Foto (zum Ansehen oder Neuauen antippen)';

  @override
  String get photoReplacedNote => 'Foto ersetzt — die Punkte der Pass bleiben';

  @override
  String get cameraPermissionMessage =>
      'Um Enden zu fotografieren, wird der Kamerazugriff benötigt — in den Einstellungen erlauben und zurückkehren, oder abbrechen und ein Foto aus der Galerie wählen';

  @override
  String get captureInAppUnavailable =>
      'In-App-Kamera nicht verfügbar — die Systemkamera wird verwendet';

  @override
  String get switchToPad => 'Zum Wertungsfeld wechseln';

  @override
  String get switchToTarget => 'Zur Scheibe wechseln';

  @override
  String get captureFailedPlain =>
      'Dieses Foto konnte nicht verwendet werden — es wurde nichts gespeichert.';

  @override
  String captureFailedHeic(String error) {
    return 'Dieses Foto konnte nicht verwendet werden: nicht unterstütztes Format — die Plattform konnte es nicht in JPEG konvertieren (ein HEIC, das dieses Gerät nicht dekodieren kann?). ($error)';
  }

  @override
  String get viewPhoto => 'Foto ansehen';

  @override
  String get scoreOnPhoto => 'Auf diesem Foto werten';

  @override
  String get retakePhoto => 'Mit Kamera neu aufnehmen';

  @override
  String get takePhoto => 'Foto aufnehmen';

  @override
  String get chooseFromGallery => 'Aus Galerie wählen';

  @override
  String get noRunRecords =>
      'Für dieses Foto sind keine Erkennungsdaten aufgezeichnet';

  @override
  String get recognitionRuns => 'Erkennungsdurchläufe';

  @override
  String get shareRunRecords => 'Erkennungsdaten teilen';

  @override
  String get close => 'Schließen';

  @override
  String get newPaperFromNextEnd => 'Neue Auflage ab der nächsten Pass';

  @override
  String get newPaperDialogTitle => 'Neue Auflage ab der nächsten Pass?';

  @override
  String get newPaperDialogBody =>
      'Die Lochverfolgung startet neu: Pfeile auf der neuen Auflage passen nicht mehr zu zuvor geschossenen Löchern. Pfeile der laufenden Pass bleiben auf der alten Auflage.';

  @override
  String get markNewPaper => 'Neue Auflage markieren';

  @override
  String get endSession => 'Session beenden';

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
  String get sessionActionsTooltip => 'Session-Aktionen';

  @override
  String get undoLastArrow => 'Letzten Pfeil zurücknehmen';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Spiegelspot-Fehlschuss: war $notation, zählt M';
  }

  @override
  String wasLabel(String notation) {
    return 'war $notation';
  }

  @override
  String get statTotal => 'Gesamt';

  @override
  String get statAvg => 'ø';

  @override
  String get statSpread => 'Streuung';

  @override
  String statSpreadCm(String value) {
    return 'Streuung $value cm';
  }

  @override
  String get noEndsYet => 'Noch keine Passen';

  @override
  String get roundComplete => 'Runde abgeschlossen';

  @override
  String avgGroupSpread(String value) {
    return 'ø Gruppenstreuung $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'mit $name';
  }

  @override
  String get arrowValues => 'Pfeilwerte';

  @override
  String get restartRound => 'Runde neu starten';

  @override
  String get newPersonalBest => 'Neue persönliche Bestleistung';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Persönliche Bestleistung $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Gleicht deine Bestleistung — vorne im Stechen';

  @override
  String get tiesBehindOnCountback =>
      'Gleicht deine Bestleistung — hinten im Stechen';

  @override
  String get tiesEqualByCountback =>
      'Gleicht deine Bestleistung — gleich im Stechen';

  @override
  String get autoCalibrationUnavailable =>
      'Automatische Kalibrierung nicht verfügbar';

  @override
  String get autoCalibrationFailed =>
      'Automatische Kalibrierung fehlgeschlagen';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — die vier äußeren Ringpunkte antippen';
  }

  @override
  String get calibrationInvalidPoints =>
      'Diese Punkte definieren keine Auflage — die vier äußeren Ringpunkte erneut antippen';

  @override
  String get recalibrate => 'neu kalibrieren';

  @override
  String get looksLikeSpotFace => 'Das sieht nach einer 3-Spot-Scheibe aus';

  @override
  String get scoreWithoutPhoto => 'Ohne Foto werten';

  @override
  String get ringsDontMatch =>
      'Die Ringe stimmen mit diesem Ziel nicht überein';

  @override
  String get selectionQuestion => 'Welches Ziel? Tippe das richtige an';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Ziel $numberString auswählen';
  }

  @override
  String get recognizing => 'Erkennung läuft…';

  @override
  String get recognitionFailed =>
      'Erkennung fehlgeschlagen — zum Werten antippen';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Pfeile fehlen — tippe, wo sie sitzen',
      one: '$countString Pfeil fehlt — tippe, wo er sitzt',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibrierung…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tippe die $edge Kante des Außenrings an ($indexString von $totalString)';
  }

  @override
  String get edgeTop => 'obere';

  @override
  String get edgeRight => 'rechte';

  @override
  String get edgeBottom => 'untere';

  @override
  String get edgeLeft => 'linke';

  @override
  String get dataSectionTitle => 'Daten';

  @override
  String get exportDataTitle => 'Daten exportieren';

  @override
  String get exportDataDescription =>
      'Ein Archiv mit allen Sessions, Fotos und Erkennungsdaten, über das Teilen-Menü gespeichert. App-Einstellungen sind nicht enthalten.';

  @override
  String get importDataTitle => 'Daten importieren';

  @override
  String get importDataDescription =>
      'Stellt einen Export wieder her und ersetzt alles auf diesem Gerät Gespeicherte. App-Einstellungen bleiben unberührt.';

  @override
  String get importConfirmTitle => 'Alle Daten ersetzen?';

  @override
  String get importConfirmBody =>
      'Das Backup ersetzt jede Session, jedes Foto und jedes Ausrüstungsprofil auf diesem Gerät. Kann nicht rückgängig gemacht werden.';

  @override
  String get importConfirmAction => 'Ersetzen';

  @override
  String get importSuccess => 'Backup wiederhergestellt';

  @override
  String exportFailed(String error) {
    return 'Export fehlgeschlagen: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import fehlgeschlagen: $error';
  }

  @override
  String get importNotBackup => 'Diese Datei ist kein Upshot-Backup';

  @override
  String get importNewerSchema =>
      'Das Backup stammt von einer neueren App-Version — zuerst die App aktualisieren';

  @override
  String get importCorrupt => 'Das Backup ist beschädigt';

  @override
  String get importSessionActive =>
      'Beende die laufende Session, bevor du importierst';

  @override
  String get adminTitle => 'Verwaltung';

  @override
  String get adminDescription =>
      'Werkzeuge des Dienstbetreibers: Registrierungscodes, ausstehende Anfragen, Gerätebeförderung';

  @override
  String adminPendingCount(Object count) {
    return '$count Aufnahmeanträge warten';
  }

  @override
  String get adminConnectionTitle => 'Dienstverbindung';

  @override
  String get adminEndpointLabel => 'Dienst-Endpunkt';

  @override
  String get adminTokenLabel => 'Admin-Token';

  @override
  String get adminSecretLabel => 'Promotion-Secret';

  @override
  String get adminSecretHint =>
      'Von der Beförderung dieses Geräts — seine Signatur plus dieses Secret öffnen die Admin-Oberfläche';

  @override
  String get adminCheckConnection => 'Verbindung prüfen';

  @override
  String adminServiceVersion(String version) {
    return 'Dienstversion: $version';
  }

  @override
  String get adminNotConfigured =>
      'Zuerst den Endpunkt und einen Admin-Ausweis setzen — das Admin-Token oder das Promotion-Secret dieses Geräts';

  @override
  String get adminBadEndpoint => 'Der Endpunkt ist keine gültige URL';

  @override
  String get endpointInsecure =>
      'Der Endpunkt muss https verwenden — unverschlüsseltes http nur für localhost';

  @override
  String get adminCodesTitle => 'Registrierungscodes';

  @override
  String get adminMintCodes => 'Codes erzeugen';

  @override
  String adminCodeExpires(String date) {
    return 'Gültig bis $date';
  }

  @override
  String get adminCopyCode => 'Code kopieren';

  @override
  String get adminCodeCopied => 'Code kopiert';

  @override
  String get adminPendingTitle => 'Ausstehende Anfragen';

  @override
  String get adminPendingEmpty =>
      'Keine ausstehenden Anfragen. Zum erneuten Prüfen aktualisieren.';

  @override
  String adminPendingSince(String date) {
    return 'Angefragt am $date';
  }

  @override
  String get adminRefresh => 'Aktualisieren';

  @override
  String get adminApprove => 'Genehmigen';

  @override
  String get adminReject => 'Ablehnen';

  @override
  String get adminPromoteTitle => 'Gerät befördern';

  @override
  String get adminPromoteDescription =>
      'Einem registrierten Gerät über seine Geräte-ID Admin-Rechte geben';

  @override
  String get adminPromoteDeviceIdLabel => 'Geräte-ID';

  @override
  String get adminPromoteAction => 'Befördern';

  @override
  String adminPromoted(String adminId) {
    return 'Befördert; Admin-ID $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Promotion-Secret';

  @override
  String get adminPromotedSecretBody =>
      'Gib dies an die Eigentümerin des beförderten Geräts weiter: es gehört ins Feld Promotion-Secret auf dessen Admin-Bildschirm und wird genau dieses eine Mal angezeigt.';

  @override
  String get adminPromotedSecretCopy => 'Secret kopieren';

  @override
  String get adminSecretCopied => 'Secret kopiert';

  @override
  String adminActionFailed(String error) {
    return 'Aktion fehlgeschlagen: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Erkennungsdaten teilen';

  @override
  String get recognitionDataToggleDescription =>
      'Optional — der Zustimmungsbildschirm zeigt genau, was gesendet würde';

  @override
  String get consentPolicyLink => 'Vollständige Datenschutzerklärung';

  @override
  String get consentEnable => 'Aktivieren';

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
  String get aboutAuthorsTitle => 'Autoren';

  @override
  String get aboutAcknowledgement => 'Mit Unterstützung der Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Lizenz';

  @override
  String get aboutSupportTitle => 'Das Projekt unterstützen';

  @override
  String get enrollmentTitle => 'Registrierung';

  @override
  String get enrollmentDescription =>
      'Dieses Gerät im Erkennungsdaten-Programm registrieren';

  @override
  String get enrollmentAppTokenLabel => 'App-Token';

  @override
  String get enrollmentStatusTitle => 'Status';

  @override
  String get enrollmentUnknown => 'Noch nicht registriert';

  @override
  String get enrollmentEnrolled => 'Registriert — dieses Gerät kann beitragen';

  @override
  String get enrollmentPending =>
      'Warten auf Genehmigung — die Verwaltung entscheidet';

  @override
  String get enrollmentRejected =>
      'Abgelehnt — erneut anfragen oder einen Code verwenden';

  @override
  String get enrollmentExpired => 'Anfrage abgelaufen — erneut versuchen';

  @override
  String get enrollmentDead =>
      'Diese Identität wurde im Dienst gelöscht. Löschen ist endgültig: ein Neuanfang ist der einzige Weg zurück.';

  @override
  String get enrollmentStartFresh => 'Neu beginnen';

  @override
  String get enrollmentCodeLabel => 'Registrierungscode';

  @override
  String get enrollmentEnroll => 'Registrieren';

  @override
  String get enrollmentScan => 'Code scannen';

  @override
  String get enrollmentRequest => 'Zugang anfragen';

  @override
  String get enrollmentCheck => 'Status prüfen';

  @override
  String get enrollmentContact => 'Verwaltung kontaktieren';

  @override
  String get enrollmentPendingHint =>
      'Anfragen werden von Hand geprüft. Es wird nichts Persönliches gesammelt, und nötig ist es auch nicht — die Verwaltung sieht nur die oben angezeigte Geräte-ID.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Zuerst den Endpunkt (Verwaltung) festlegen';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Zuerst den App-Token festlegen';

  @override
  String get enrollmentCodeRequired =>
      'Zuerst einen Registrierungscode eingeben';

  @override
  String get qrScanTitle => 'Registrierungscode scannen';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Mit $host verbinden?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Dieser Registrierungscode stammt von $host. Die Erkennungsprotokolle und Fotos, die du beisteuerst, werden dorthin gesendet.';
  }

  @override
  String get enrollmentConfirmAction => 'Verbinden';

  @override
  String get enrollmentQrUnsupported =>
      'Dieser QR-Code benötigt eine neuere Version der App.';

  @override
  String get enrollmentAppTokenRefused =>
      'Der Dienst hat das Token dieser App abgelehnt. Falls du es von Hand eingegeben hast, prüfe es; andernfalls ist diese App-Version zu alt — aktualisiere sie.';

  @override
  String get dismissProposal => 'Diesen Vorschlag verwerfen';

  @override
  String proposalSemantics(String value) {
    return 'Pfeilvorschlag, Wert $value — zum Bestätigen tippen';
  }

  @override
  String promotableSemantics(String value) {
    return 'Bekanntes Loch, Wert $value — tippen, um es in dieser Pass zu zählen';
  }

  @override
  String get enrollmentDeleteData => 'Deine Daten im Dienst löschen';

  @override
  String get enrollmentDeleteDataDescription =>
      'Jeder hochgeladene Erkennungslauf und jedes Foto verlässt den Dienst endgültig; nichts auf diesem Telefon wird angetastet';

  @override
  String get enrollmentDeleteConfirmTitle => 'Alles löschen?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Alle Erkennungsläufe und Fotos, die dieses Gerät hochgeladen hat, werden dauerhaft vom Dienst gelöscht. Das betrifft nichts, was auf diesem Telefon gespeichert ist.';

  @override
  String get enrollmentDeleteConfirmAction => 'Löschen';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString Objekte vom Dienst gelöscht';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Tippe die $edge-Kante des äußeren Rings von $spot an ($index von $total)';
  }

  @override
  String get sheetSpotTop => 'vom oberen Ziel';

  @override
  String get sheetSpotMiddle => 'vom mittleren Ziel';

  @override
  String get sheetSpotBottom => 'vom unteren Ziel';

  @override
  String get sheetSpotBottomLeft => 'vom unteren linken Ziel';

  @override
  String get sheetSpotBottomRight => 'vom unteren rechten Ziel';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString Ziele aus dem Aufbau des Bogenblatts platziert',
      one: '$countString Ziel aus dem Aufbau des Bogenblatts platziert',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Treffererkennung';

  @override
  String get sessionReflectionTitle => 'Sitzungsreflexion';

  @override
  String get sessionReflectionAddButton => 'Reflexion hinzufügen';

  @override
  String get sessionReflectionEditButton => 'Reflexion bearbeiten';

  @override
  String get sessionReflectionViewButton => 'Reflexion ansehen';

  @override
  String get sessionReflectionOptionalNote => 'Alle Textfelder sind optional.';

  @override
  String get reflectionFeelingTitle => 'Wie fühlten Sie sich heute?';

  @override
  String get reflectionFeelingGreat => 'Großartig';

  @override
  String get reflectionFeelingGood => 'Gut';

  @override
  String get reflectionFeelingOkay => 'Okay';

  @override
  String get reflectionFeelingBad => 'Schlecht';

  @override
  String get reflectionFitnessTitle => 'Wie war Ihre Kondition / Energie?';

  @override
  String get reflectionFitnessHigh => 'Hoch';

  @override
  String get reflectionFitnessGood => 'Gut';

  @override
  String get reflectionFitnessLow => 'Niedrig';

  @override
  String get reflectionFitnessExhausted => 'Erschöpft';

  @override
  String get reflectionFocusTitle => 'Worauf lag Ihr Hauptaugenmerk?';

  @override
  String get reflectionFocusTechnique => 'Technik';

  @override
  String get reflectionFocusConsistency => 'Konsistenz';

  @override
  String get reflectionFocusMental => 'Mentale Konzentration';

  @override
  String get reflectionFocusScoring => 'Punkte / Leistung';

  @override
  String get reflectionFocusPhysical => 'Körperliches Training';

  @override
  String get reflectionFocusOther => 'Andere';

  @override
  String get reflectionFocusDetailsLabel => 'Fokusdetails';

  @override
  String get reflectionProgressTitle => 'Haben Sie Fortschritte gemacht?';

  @override
  String get reflectionProgressYes => 'Ja';

  @override
  String get reflectionProgressSome => 'Etwas';

  @override
  String get reflectionProgressNo => 'Nein';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Fortschritt: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Was lief gut?';

  @override
  String get reflectionImprovedTitle => 'Was könnte verbessert werden?';

  @override
  String get reflectionNotesTitle => 'Notizen';

  @override
  String get saveReflection => 'Reflexion speichern';

  @override
  String get sessionReflectionLoadFailed =>
      'Die Reflexion konnte nicht geladen werden.';

  @override
  String get sessionReflectionSaveFailed =>
      'Die Reflexion konnte nicht gespeichert werden.';

  @override
  String get retry => 'Erneut versuchen';
}
