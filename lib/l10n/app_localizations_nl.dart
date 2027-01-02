// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Dutch Flemish (`nl`).
class AppLocalizationsNl extends AppLocalizations {
  AppLocalizationsNl([String locale = 'nl']) : super(locale);

  @override
  String get settingsTitle => 'Instellingen';

  @override
  String get aboutTitle => 'Over';

  @override
  String get versionTitle => 'Versie';

  @override
  String get sourceCodeTitle => 'Broncode';

  @override
  String get engineDescription =>
      'Hybride (standaard): voert Peak en AI samen uit en voegt dubbele inslagen samen, waarbij consensus wordt versterkt. Peak: matching met schijfsjabloon. Holes: OpenCV waar de native bibliotheek beschikbaar is, elders de pure-Dart-engine.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: de compacte, met AnyUp getrainde neurale engine — experimenteel. Getraind op synthetische blazoenen; op echte foto\'s blijft hij in de huidige proxy-evaluatie achter op de bestaande engine, dus elk voorstel moet worden bevestigd.';

  @override
  String get photoHelpTitle => 'Hulp bij fotoscoren';

  @override
  String get photoHelpIntro =>
      'Fotoscoren is optioneel. Handmatig scoren werkt hetzelfde, met of zonder foto.';

  @override
  String get photoHelpAlignmentTitle => 'Blazoenuitlijning';

  @override
  String get photoHelpAlignmentBody =>
      'Vindt de ringen van het doel op de foto, zodat je tikken en gedetecteerde inslagen aan de juiste score worden gekoppeld. Als automatische uitlijning niet betrouwbaar genoeg is, tik je zelf op de vier uiterste punten van de ringen. Je kunt altijd opnieuw kalibreren.';

  @override
  String get photoHelpImpactTitle => 'Inslagsdetectie';

  @override
  String get photoHelpImpactBody =>
      'Stelt pijlgaten in de uitgelijnde foto voor. Jij bevestigt, verplaatst of verwijdert elk voorstel; er wordt niets gescoord zonder jouw bevestiging. Als detectie mislukt, blijf je handmatig scoren.';

  @override
  String get photoHelpManualTitle => 'Handmatige routes';

  @override
  String get photoHelpManualBody =>
      'Handmatig scoren, handmatig kalibreren en voorstellen corrigeren zijn ondersteunde routes, geen fouttoestanden.';

  @override
  String get photoHelpTechnicalTitle => 'Engines en uitlijnmodi';

  @override
  String get helpTooltip => 'Help';

  @override
  String get unitsTitle => 'Eenheden';

  @override
  String get unitsImperial => 'Imperiaal';

  @override
  String get unitsMetric => 'Metrisch';

  @override
  String get unitsDescription =>
      'Hoe maten worden weergegeven (uitrusting: trekgewicht, treklengte, …). Opgeslagen waarden veranderen nooit bij wisselen.';

  @override
  String get themeTitle => 'Thema';

  @override
  String get themeSystem => 'Systeem';

  @override
  String get themeLight => 'Licht';

  @override
  String get themeDark => 'Donker';

  @override
  String get themeDescription =>
      'Het uiterlijk van de app: licht, donker of volgens het systeem.';

  @override
  String get lensSizeTitle => 'Loep';

  @override
  String get lensSizeSmall => 'Klein';

  @override
  String get lensSizeMedium => 'Middel';

  @override
  String get lensSizeLarge => 'Groot';

  @override
  String get lensSizeExtraLarge => 'Zeer groot';

  @override
  String get lensSizeDescription =>
      'Hoe groot de loepcirkel is wanneer je pijlen plaatst met een lange druk.';

  @override
  String get lensReadoutTitle => 'Scorevoorbeeld';

  @override
  String get lensReadoutDescription =>
      'Toon bij het plaatsen van pijlen met de loep de score die bij het loslaten wordt genoteerd.';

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
  String get languageTitle => 'Taal';

  @override
  String get languageLabel => 'Taal';

  @override
  String get languageSystemDefault => 'Systeemstandaard';

  @override
  String get recordRecognitionTitle => 'Herkenningsgegevens opnemen';

  @override
  String get recordRecognitionDescription =>
      'Slaat elke herkenningssessie — de voorstellen en je correcties — op als lokaal JSON-bestand naast de foto, om herkenning te verbeteren. Wordt nooit geüpload; export via de fotoviewer. Standaard uit.';

  @override
  String get recognitionDataSectionTitle => 'Herkenningsgegevens';

  @override
  String get settingsTooltip => 'Instellingen';

  @override
  String get newSessionTitle => 'Nieuwe sessie';

  @override
  String get newSessionSubtitle => 'Ronden en vrij schieten';

  @override
  String get equipmentTitle => 'Uitrusting';

  @override
  String get equipmentEmpty => 'Nog niets ingesteld';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profielen',
      one: '$countString profiel',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statistieken';

  @override
  String get statsEmpty => 'Geen gescoorde sessies';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessies',
      one: '$countString sessie',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Geschiedenis';

  @override
  String get noSessions => 'Nog geen sessies';

  @override
  String get emptyHistorySubtitle =>
      'Je gescoorde rondes en trainingen verschijnen hier';

  @override
  String get lastSessionJustNow => 'laatste sessie zojuist';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'laatste sessie $timeAgo geleden';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count min';
  }

  @override
  String timeAgoHours(int count) {
    return '$count u';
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
    return '$count m';
  }

  @override
  String timeAgoYears(int count) {
    return '$count j';
  }

  @override
  String get firstRunHint =>
      'Begin hier: kies een ronde, of vrij schieten om gewoon te schieten.';

  @override
  String get firstRunHintTitle => 'Start je eerste sessie';

  @override
  String get firstRunHintAction => 'Sessie starten';

  @override
  String get deleteSession => 'Sessie verwijderen';

  @override
  String get groupingStats => 'Groeperingsstatistieken';

  @override
  String get delete => 'Verwijderen';

  @override
  String get historyResume => 'hervatten';

  @override
  String get historyIncomplete => 'Onvolledig';

  @override
  String get historyPracticeOnly => 'Alleen training';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString pijlen';
  }

  @override
  String get deleteDialogTitle => 'Sessie verwijderen?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" wordt definitief verwijderd, foto\'s inbegrepen.';
  }

  @override
  String get deleteEquipmentTitle => 'Uitrusting verwijderen?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" wordt definitief verwijderd.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessies',
      one: '$countString sessie',
    );
    return '\"$name\" is gebruikt in $_temp0. Die sessies behouden hun scores en datums en worden zonder uitrusting-label getoond.';
  }

  @override
  String get cancel => 'Annuleren';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString ptn';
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
    return 'gem. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString pijlen';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'met $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Groepering — hele sessie';

  @override
  String get needPositions =>
      'Minder dan twee gepositioneerde pijlen. Scoor door op het doel (of op de passfoto) te tikken om posities te verzamelen.';

  @override
  String get medianRadius => 'Mediaan radius';

  @override
  String get meanRadius => 'Gemiddelde radius';

  @override
  String get extremeSpread => 'Grootste spreiding';

  @override
  String get groupCenter => 'Groepsmidden';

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
    return '$value cm laag';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm hoog';
  }

  @override
  String get onCenter => 'in het midden';

  @override
  String get replaySession => 'Sessie terugkijken';

  @override
  String get faceViewPoints => 'Treffers';

  @override
  String get faceViewGrouping => 'Groepering';

  @override
  String get faceViewDensity => 'Dichtheid';

  @override
  String get densitySemantics =>
      'Treffersdichtheid per blad: hoe dieper het goud, hoe meer pijlen daar landen';

  @override
  String get densityModeOverall => 'Totaal';

  @override
  String get densityModePerSpot => 'Per spot';

  @override
  String get impactPatterns => 'Trefpatronen';

  @override
  String get impactGroupByFaceDistance => 'Blad en afstand';

  @override
  String get impactGroupByFace => 'Blad';

  @override
  String spotCountLabel(int count) {
    return '$count-blad';
  }

  @override
  String get untaggedEquipment => 'Zonder uitrusting';

  @override
  String get impactFirstHalf => 'Eerste helft';

  @override
  String get impactSecondHalf => 'Tweede helft';

  @override
  String get noEquipment => 'Zonder uitrusting';

  @override
  String get perEnd => 'Per beurt';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Beurt $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediaan $median cm · spreiding $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Pijl $shownString van $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'mediaan $value cm';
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
      'Mediaan groepering per beurt. Tik om naar een beurt te springen.';

  @override
  String get pause => 'Pauzeer';

  @override
  String get play => 'Afspelen';

  @override
  String get replayPosition => 'Afspeelpositie';

  @override
  String get targetFaceSemantics =>
      'Doel. Tik waar de pijl terechtkwam om te scoren.';

  @override
  String get statsNoSessions => 'Nog geen gescoorde sessies';

  @override
  String get statSessions => 'Sessies';

  @override
  String get statArrows => 'Pijlen';

  @override
  String get statAvgArrow => 'Gem. / pijl';

  @override
  String get avgByDistance => 'Gemiddelde per pijl per afstand';

  @override
  String avgPerArrow(String value) {
    return 'gem. $value per pijl';
  }

  @override
  String get recognitionAccuracy => 'Herkenningsnauwkeurigheid';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% behouden';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString behouden · $correctedString gecorrigeerd';
  }

  @override
  String get noArrowsYet => 'nog geen pijlen';

  @override
  String get addEquipment => 'Uitrusting toevoegen';

  @override
  String get editEquipment => 'Uitrusting bewerken';

  @override
  String get showArchived => 'Gearchiveerd tonen';

  @override
  String get noSpecs => 'Nog geen specificaties';

  @override
  String archivedName(String name) {
    return '$name (gearchiveerd)';
  }

  @override
  String copyName(String name) {
    return '$name (kopie)';
  }

  @override
  String get edit => 'Bewerken';

  @override
  String get duplicate => 'Dupliceren';

  @override
  String get unarchive => 'Dearchiveren';

  @override
  String get archive => 'Archiveren';

  @override
  String get save => 'Opslaan';

  @override
  String get fieldName => 'Naam';

  @override
  String get fieldType => 'Type';

  @override
  String get equipmentTypeRecurve => 'Recurve';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Traditioneel';

  @override
  String get equipmentTypeLongbow => 'Longbow';

  @override
  String get equipmentTypeHistorical => 'Historisch';

  @override
  String get equipmentTypeHorsebow => 'Mongoolse paardenboog';

  @override
  String get equipmentTypeOther => 'Anders';

  @override
  String get sectionBow => 'Boog';

  @override
  String get sectionAccessories => 'Accessoires';

  @override
  String get sectionSightMarks => 'Viziermarkeringen';

  @override
  String get sectionArrows => 'Pijlen';

  @override
  String get sectionNotes => 'Notities';

  @override
  String get fieldRiser => 'Middenstuk';

  @override
  String get fieldLimbs => 'Wieken';

  @override
  String get fieldBow => 'Boog';

  @override
  String get fieldCamType => 'Camtype';

  @override
  String get fieldLetOff => 'Let-off (krachtvermindering)';

  @override
  String get fieldConstruction => 'Constructie';

  @override
  String get fieldMaterial => 'Materiaal';

  @override
  String get fieldDrawWeight => 'Trekgewicht';

  @override
  String get fieldDrawLength => 'Treklengte';

  @override
  String get fieldBraceHeight => 'Brace height';

  @override
  String get fieldTiller => 'Tiller (afstelling)';

  @override
  String get fieldStringMaterial => 'Peesmateriaal';

  @override
  String get fieldStringStrands => 'Peesdraden';

  @override
  String get fieldNockingPoint => 'Nocking point';

  @override
  String get fieldSight => 'Vizier';

  @override
  String get fieldStabilizers => 'Stabilisatoren';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Drukpunt';

  @override
  String get fieldArrowRest => 'Rest';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Release';

  @override
  String get fieldShaft => 'Shaft';

  @override
  String get fieldSpine => 'Spine (stijfheid)';

  @override
  String get fieldCutLength => 'Coupeurlengte';

  @override
  String get fieldPointType => 'Punttype';

  @override
  String get fieldPointWeight => 'Puntgewicht';

  @override
  String get fieldFletching => 'Bevedering';

  @override
  String get fieldNocks => 'Nocks';

  @override
  String get fieldNotes => 'Tuning-/setupnotities';

  @override
  String get fieldDistanceM => 'Afstand (m)';

  @override
  String get fieldElevation => 'Hoogte';

  @override
  String get fieldWindage => 'Zijwaartse afwijking';

  @override
  String get fieldNote => 'Notitie';

  @override
  String get removeSightMark => 'Viziermarkering verwijderen';

  @override
  String get addSightMark => 'Viziermarkering toevoegen';

  @override
  String get handednessRight => 'Rechtshandig';

  @override
  String get handednessLeft => 'Linkshandig';

  @override
  String get equipmentNameRequired => 'Voer een naam in';

  @override
  String get validationNumber => 'Voer een getal in';

  @override
  String get validationWholeNumber => 'Voer een geheel getal in';

  @override
  String get validationPositive => 'Moet groter zijn dan 0';

  @override
  String get validationLetOffRange => 'Voer een waarde tussen 0 en 100 in';

  @override
  String get validationSightMarkDistance => 'Voer de afstand in';

  @override
  String get validationSightMarkElevation => 'Voer de hoogte in';

  @override
  String get sightMarkScaleHint => 'Schaalwaarde';

  @override
  String get manageEquipment => 'Uitrusting beheren';

  @override
  String get noneOption => 'Geen';

  @override
  String get roundsTitle => 'Ronden';

  @override
  String get outdoorGroup => 'Buiten';

  @override
  String get indoorGroup => 'Binnen';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString pijlen · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total pijlen · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10-zone';

  @override
  String get roundScoringX => 'X-ring';

  @override
  String get roundScoringSixRing => '6-ring, X';

  @override
  String get roundScoringField => '6–1, geen X';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => 'binnen-10 = 10, buiten-goud 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'De internationale outdoor-720: de kwalificatieronde voor recurve op lange afstand.';

  @override
  String get roundFormatWa720Compound =>
      'De outdoor-720 voor compound, met 10–5-scoring op het 80 cm grote blazoen met zes ringen.';

  @override
  String get roundFormatWa720Barebow =>
      'De outdoor-720 voor barebow: 10-zonescoring op 122 cm op 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'De indoorronde van 18 m op verticale drie-spotblazoenen; elke spot scoort 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'De indoorronde voor compound: de binnen-10 telt als 10, de rest van het goud als 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Kings of Archery-kwalificatie voor recurve: het volledige geel telt als 10, de twee binnenringen tellen als X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Kings of Archery-kwalificatie voor barebow, volgens het recurvereglement.';

  @override
  String get roundFormatKoa30Compound =>
      'Kings of Archery-kwalificatie voor compound: X en de 10-ring tellen als 10, het buitengoud als 9.';

  @override
  String get freePractice => 'Vrij schieten';

  @override
  String get freePracticeHint =>
      'Elk blazoen en elke afstand — beurten van elke lengte';

  @override
  String get blankBale => 'Blanco baal';

  @override
  String get blankBaleHint =>
      'Afstellen zonder ringen — tik op inslagen, bekijk de groep';

  @override
  String get baleDiameterLabel => 'Baal';

  @override
  String get nextEnd => 'Volgende beurt';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Vrij schieten · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Trainingsbeurten vóór het scoren';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString pijlen / trainingsbeurt';
  }

  @override
  String get arrowsPerEndLabel => 'Pijlen per beurt';

  @override
  String get lineBreakerTitle => 'Lijnbreker-scoring';

  @override
  String get lineBreakerDescription =>
      'WA-regels: een shaft die een lijn raakt krijgt de hogere waarde. Uit: strikt scoren op de pijlpunt.';

  @override
  String get xRingTitle => 'X-ring (innerste tien)';

  @override
  String get xRingDescription =>
      'Telt pijlen in de innerste tien als X. Volgt standaard het blazoen: World Archery drukt de X-ring alleen op 122/80 cm-blazoenen.';

  @override
  String get autoBeginTitle => 'Scoren automatisch starten';

  @override
  String get autoBeginDescription =>
      'Na de ingestelde oefenends stelt de vraag over het wisselen van de bladen de ronde zelf in';

  @override
  String get start => 'Start';

  @override
  String get distanceLabel => 'Afstand';

  @override
  String get faceLabel => 'Blazoen';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Trainingsbeurt $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Trainingsbeurt $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — training';
  }

  @override
  String get notScored => 'niet gescoord';

  @override
  String get practiceNote =>
      'Trainingspijlen worden opgenomen maar tellen nooit mee voor de rondescore.';

  @override
  String get beginScoring => 'Beginnen met scoren';

  @override
  String get keepPracticing => 'Doorgaan met oefenen';

  @override
  String get facesChangedTitle => 'Blazoenen gewisseld na de training?';

  @override
  String get facesChangedBody =>
      'Trainingspijlen laten gaten achter. Zijn de blazoenen gewisseld, dan worden trainingsgaten vergeten; zo niet, dan tellen ze als bekende gaten voor het scoren op foto.';

  @override
  String get sameFaces => 'Zelfde blazoenen';

  @override
  String get changed => 'Gewisseld';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Beurt $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Beurtfoto toevoegen';

  @override
  String get photoAttachedTooltip =>
      'Beurtfoto (tik om te bekijken of opnieuw te nemen)';

  @override
  String get photoReplacedNote =>
      'Foto vervangen — de punten van de beurt blijven staan';

  @override
  String get cameraPermissionMessage =>
      'Om endes te fotograferen is cameratoegang nodig — sta het toe in Instellingen en kom terug, of annuleer en kies een foto uit de galerij';

  @override
  String get captureInAppUnavailable =>
      'In-app camera niet beschikbaar — de systeemcamera wordt gebruikt';

  @override
  String get switchToPad => 'Naar waardepaneel wisselen';

  @override
  String get switchToTarget => 'Naar het doel wisselen';

  @override
  String get captureFailedPlain =>
      'Die foto kon niet gebruikt worden — er is niets opgeslagen.';

  @override
  String captureFailedHeic(String error) {
    return 'Die foto kon niet worden gebruikt: niet-ondersteund formaat — het platform kon hem niet naar JPEG converteren (een HEIC dat dit apparaat niet kan decoderen?). ($error)';
  }

  @override
  String get viewPhoto => 'Foto bekijken';

  @override
  String get scoreOnPhoto => 'Op deze foto scoren';

  @override
  String get retakePhoto => 'Opnieuw nemen met camera';

  @override
  String get takePhoto => 'Foto nemen';

  @override
  String get chooseFromGallery => 'Uit galerij kiezen';

  @override
  String get noRunRecords =>
      'Geen herkenningsgegevens opgenomen voor deze foto';

  @override
  String get recognitionRuns => 'Herkenningsessies';

  @override
  String get shareRunRecords => 'Herkenningsgegevens delen';

  @override
  String get close => 'Sluiten';

  @override
  String get newPaperFromNextEnd => 'Nieuw blazoen vanaf de volgende beurt';

  @override
  String get newPaperDialogTitle => 'Nieuw blazoen vanaf de volgende beurt?';

  @override
  String get newPaperDialogBody =>
      'Gatregistratie begint opnieuw: pijlen op het nieuwe blazoen matchen niet langer met eerder gemaakte gaten. Pijlen die al in de lopende beurt zitten blijven op het oude blazoen.';

  @override
  String get markNewPaper => 'Nieuw blazoen markeren';

  @override
  String get endSession => 'Sessie beëindigen';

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
  String get sessionActionsTooltip => 'Sessieacties';

  @override
  String get undoLastArrow => 'Laatste pijl ongedaan maken';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Mis door dubbele spot: was $notation, telt M';
  }

  @override
  String wasLabel(String notation) {
    return 'was $notation';
  }

  @override
  String get statTotal => 'Totaal';

  @override
  String get statAvg => 'Gem.';

  @override
  String get statSpread => 'Spreiding';

  @override
  String statSpreadCm(String value) {
    return 'spreiding $value cm';
  }

  @override
  String get noEndsYet => 'Nog geen beurten';

  @override
  String get roundComplete => 'Ronde voltooid';

  @override
  String avgGroupSpread(String value) {
    return 'gem. groepsspreiding $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'met $name';
  }

  @override
  String get arrowValues => 'Pijlwaarden';

  @override
  String get restartRound => 'Ronde opnieuw starten';

  @override
  String get newPersonalBest => 'Nieuw persoonlijk record';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Persoonlijk record $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Gelijk aan je record — voor in de telling';

  @override
  String get tiesBehindOnCountback =>
      'Gelijk aan je record — achter in de telling';

  @override
  String get tiesEqualByCountback =>
      'Gelijk aan je record — gelijk in de telling';

  @override
  String get autoCalibrationUnavailable =>
      'Automatische kalibratie niet beschikbaar';

  @override
  String get autoCalibrationFailed => 'Automatische kalibratie mislukt';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — tik op de vier uiterste punten van de ring';
  }

  @override
  String get calibrationInvalidPoints =>
      'Die punten definiëren geen blazoen — tik opnieuw op de vier uiterste punten van de ring';

  @override
  String get recalibrate => 'herkalibreren';

  @override
  String get looksLikeSpotFace => 'Dit lijkt op een 3-spot doel';

  @override
  String get scoreWithoutPhoto => 'Scoren zonder de foto';

  @override
  String get ringsDontMatch => 'De ringen kloppen niet met dit doel';

  @override
  String get selectionQuestion => 'Welk doel? Tik op het juiste';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Doel $numberString kiezen';
  }

  @override
  String get recognizing => 'Bezig met herkennen…';

  @override
  String get recognitionFailed => 'Herkennen mislukt — tik om te scoren';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString pijlen missen — tik waar ze zitten',
      one: '$countString pijl mist — tik waar hij zit',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibreren…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tik op de $edge rand van de buitenring ($indexString van $totalString)';
  }

  @override
  String get edgeTop => 'bovenste';

  @override
  String get edgeRight => 'rechter';

  @override
  String get edgeBottom => 'onderste';

  @override
  String get edgeLeft => 'linker';

  @override
  String get dataSectionTitle => 'Gegevens';

  @override
  String get exportDataTitle => 'Gegevens exporteren';

  @override
  String get exportDataDescription =>
      'Eén archief met alle sessies, foto\'s en herkenningsgegevens, bewaard via delen. App-instellingen zijn niet inbegrepen.';

  @override
  String get importDataTitle => 'Gegevens importeren';

  @override
  String get importDataDescription =>
      'Zet een export terug en vervangt alles wat op dit apparaat staat. App-instellingen blijven onaangeroerd.';

  @override
  String get importConfirmTitle => 'Alle gegevens vervangen?';

  @override
  String get importConfirmBody =>
      'De back-up vervangt elke sessie, foto en uitrustingsprofiel op dit apparaat. Kan niet ongedaan worden gemaakt.';

  @override
  String get importConfirmAction => 'Vervangen';

  @override
  String get importSuccess => 'Back-up teruggezet';

  @override
  String exportFailed(String error) {
    return 'Exporteren mislukt: $error';
  }

  @override
  String importFailed(String error) {
    return 'Importeren mislukt: $error';
  }

  @override
  String get importNotBackup => 'Dat bestand is geen Upshot-back-up';

  @override
  String get importNewerSchema =>
      'De back-up komt van een nieuwere app-versie — werk eerst de app bij';

  @override
  String get importCorrupt => 'De back-up is beschadigd';

  @override
  String get importSessionActive =>
      'Beëindig de lopende sessie voordat je importeert';

  @override
  String get adminTitle => 'Beheer';

  @override
  String get adminDescription =>
      'Hulpmiddelen van de servicebeheerder: inschrijfcodes, openstaande verzoeken, apparaatbevordering';

  @override
  String adminPendingCount(Object count) {
    return '$count inschrijvingsverzoeken in behandeling';
  }

  @override
  String get adminConnectionTitle => 'Serviceverbinding';

  @override
  String get adminEndpointLabel => 'Service-endpoint';

  @override
  String get adminTokenLabel => 'Beheerderstoken';

  @override
  String get adminSecretLabel => 'Promotiegeheim';

  @override
  String get adminSecretHint =>
      'Van de promotie van dit apparaat — zijn handtekening plus dit geheim openen het adminvlak';

  @override
  String get adminCheckConnection => 'Verbinding controleren';

  @override
  String adminServiceVersion(String version) {
    return 'Serviceversie: $version';
  }

  @override
  String get adminNotConfigured =>
      'Stel eerst het endpoint en een adminreferentie in — de token of het promotiegeheim van dit apparaat';

  @override
  String get adminBadEndpoint => 'Het endpoint is geen geldige URL';

  @override
  String get endpointInsecure =>
      'Het endpoint moet https gebruiken — gewone http alleen voor localhost';

  @override
  String get adminCodesTitle => 'Inschrijfcodes';

  @override
  String get adminMintCodes => 'Codes aanmaken';

  @override
  String adminCodeExpires(String date) {
    return 'Geldig tot $date';
  }

  @override
  String get adminCopyCode => 'Copieer code';

  @override
  String get adminCodeCopied => 'Code gekopieerd';

  @override
  String get adminPendingTitle => 'Openstaande verzoeken';

  @override
  String get adminPendingEmpty =>
      'Geen openstaande verzoeken. Ververs om opnieuw te controleren.';

  @override
  String adminPendingSince(String date) {
    return 'Aangevraagd op $date';
  }

  @override
  String get adminRefresh => 'Verversen';

  @override
  String get adminApprove => 'Goedkeuren';

  @override
  String get adminReject => 'Afwijzen';

  @override
  String get adminPromoteTitle => 'Apparaat bevorderen';

  @override
  String get adminPromoteDescription =>
      'Een geregistreerd apparaat via zijn apparaat-id beheerdersrechten geven';

  @override
  String get adminPromoteDeviceIdLabel => 'Apparaat-id';

  @override
  String get adminPromoteAction => 'Bevorderen';

  @override
  String adminPromoted(String adminId) {
    return 'Bevorderd; beheerders-id $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Promotiegeheim';

  @override
  String get adminPromotedSecretBody =>
      'Geef dit door aan de eigenaar van het gepromoveerde apparaat: het hoort in het veld Promotiegeheim op het adminscherm en wordt precies deze ene keer getoond.';

  @override
  String get adminPromotedSecretCopy => 'Geheim kopiëren';

  @override
  String get adminSecretCopied => 'Geheim gekopieerd';

  @override
  String adminActionFailed(String error) {
    return 'Actie mislukt: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Herkenningsgegevens delen';

  @override
  String get recognitionDataToggleDescription =>
      'Optioneel — het toestemmingsscherm toont precies wat er verzonden zou worden';

  @override
  String get consentPolicyLink => 'Volledig privacybeleid';

  @override
  String get consentEnable => 'Inschakelen';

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
  String get aboutAuthorsTitle => 'Auteurs';

  @override
  String get aboutAcknowledgement => 'Met steun van Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licentie';

  @override
  String get aboutSupportTitle => 'Steun het project';

  @override
  String get enrollmentTitle => 'Registratie';

  @override
  String get enrollmentDescription =>
      'Registreer dit apparaat voor het herkenningsgegevensprogramma';

  @override
  String get enrollmentAppTokenLabel => 'App-token';

  @override
  String get enrollmentStatusTitle => 'Status';

  @override
  String get enrollmentUnknown => 'Nog niet geregistreerd';

  @override
  String get enrollmentEnrolled => 'Geregistreerd — dit apparaat kan bijdragen';

  @override
  String get enrollmentPending =>
      'In afwachting van goedkeuring — de beheerder beslist';

  @override
  String get enrollmentRejected =>
      'Afgewezen — vraag opnieuw of gebruik een code';

  @override
  String get enrollmentExpired => 'Aanvraag verlopen — probeer het opnieuw';

  @override
  String get enrollmentDead =>
      'Deze identiteit is bij de dienst verwijderd. Verwijderen is permanent: vers beginnen is de enige weg terug.';

  @override
  String get enrollmentStartFresh => 'Vers beginnen';

  @override
  String get enrollmentCodeLabel => 'Registratiecode';

  @override
  String get enrollmentEnroll => 'Registreren';

  @override
  String get enrollmentScan => 'Code scannen';

  @override
  String get enrollmentRequest => 'Toegang aanvragen';

  @override
  String get enrollmentCheck => 'Status controleren';

  @override
  String get enrollmentContact => 'Contact opnemen met de beheerder';

  @override
  String get enrollmentPendingHint =>
      'Aanvragen worden handmatig beoordeeld. Er wordt niets persoonlijks verzameld of nodig — de beheerder ziet alleen het apparaat-ID hierboven.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Stel eerst het endpoint (beheerscherm) in';

  @override
  String get enrollmentNotConfiguredAppToken => 'Vul eerst het app-token in';

  @override
  String get enrollmentCodeRequired => 'Voer eerst een registratiecode in';

  @override
  String get qrScanTitle => 'Registratiecode scannen';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Verbinden met $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Deze registratiecode komt van $host. De runregistraties en foto\'s die je bijdraagt worden daarheen gestuurd.';
  }

  @override
  String get enrollmentConfirmAction => 'Verbinden';

  @override
  String get enrollmentQrUnsupported =>
      'Deze QR-code heeft een nieuwere versie van de app nodig.';

  @override
  String get enrollmentAppTokenRefused =>
      'De dienst weigerde het token van deze app. Als je het handmatig invoerde, controleer het; anders is deze app-versie te oud — werk haar bij.';

  @override
  String get dismissProposal => 'Dit voorstel verwerpen';

  @override
  String proposalSemantics(String value) {
    return 'Pijlvoorstel, waarde $value — tik om te bevestigen';
  }

  @override
  String promotableSemantics(String value) {
    return 'Bekend gat, waarde $value — tik om het in deze beurt te tellen';
  }

  @override
  String get enrollmentDeleteData => 'Je gegevens bij de dienst verwijderen';

  @override
  String get enrollmentDeleteDataDescription =>
      'Elke geüploade runregistratie en foto verlaat de dienst voorgoed; er wordt niets op deze telefoon aangeraakt';

  @override
  String get enrollmentDeleteConfirmTitle => 'Alles verwijderen?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Alle runregistraties en foto\'s die dit apparaat heeft geüpload, worden permanent bij de dienst verwijderd. Dit raakt niets wat op deze telefoon staat.';

  @override
  String get enrollmentDeleteConfirmAction => 'Verwijderen';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objecten verwijderd uit de dienst';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Tik op de $edge rand van de buitenring van de $spot ($index van $total)';
  }

  @override
  String get sheetSpotTop => 'bovenste spot';

  @override
  String get sheetSpotMiddle => 'middelste spot';

  @override
  String get sheetSpotBottom => 'onderste spot';

  @override
  String get sheetSpotBottomLeft => 'spot linksonder';

  @override
  String get sheetSpotBottomRight => 'spot rechtsonder';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString spots geplaatst volgens de opstelling van het blad',
      one: '$countString spot geplaatst volgens de opstelling van het blad',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Inslagsdetectie';

  @override
  String get sessionReflectionTitle => 'Sessiereflectie';

  @override
  String get sessionReflectionAddButton => 'Reflectie toevoegen';

  @override
  String get sessionReflectionEditButton => 'Reflectie bewerken';

  @override
  String get sessionReflectionViewButton => 'Reflectie bekijken';

  @override
  String get sessionReflectionOptionalNote =>
      'Alle tekstvelden zijn optioneel.';

  @override
  String get reflectionFeelingTitle => 'Hoe voelde je je vandaag?';

  @override
  String get reflectionFeelingGreat => 'Geweldig';

  @override
  String get reflectionFeelingGood => 'Goed';

  @override
  String get reflectionFeelingOkay => 'Oké';

  @override
  String get reflectionFeelingBad => 'Slecht';

  @override
  String get reflectionFitnessTitle => 'Hoe was je conditie / energie?';

  @override
  String get reflectionFitnessHigh => 'Hoog';

  @override
  String get reflectionFitnessGood => 'Goed';

  @override
  String get reflectionFitnessLow => 'Laag';

  @override
  String get reflectionFitnessExhausted => 'Uitgeput';

  @override
  String get reflectionFocusTitle => 'Waar lag je belangrijkste focus?';

  @override
  String get reflectionFocusTechnique => 'Techniek';

  @override
  String get reflectionFocusConsistency => 'Consistentie';

  @override
  String get reflectionFocusMental => 'Mentale focus';

  @override
  String get reflectionFocusScoring => 'Score / prestatie';

  @override
  String get reflectionFocusPhysical => 'Fysieke training';

  @override
  String get reflectionFocusOther => 'Anders';

  @override
  String get reflectionFocusDetailsLabel => 'Focusdetails';

  @override
  String get reflectionProgressTitle => 'Heb je vooruitgang geboekt?';

  @override
  String get reflectionProgressYes => 'Ja';

  @override
  String get reflectionProgressSome => 'Deels';

  @override
  String get reflectionProgressNo => 'Nee';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Vooruitgang: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Wat ging goed?';

  @override
  String get reflectionImprovedTitle => 'Wat kan er beter?';

  @override
  String get reflectionNotesTitle => 'Notities';

  @override
  String get saveReflection => 'Reflectie opslaan';

  @override
  String get sessionReflectionLoadFailed => 'Kon de reflectie niet laden.';

  @override
  String get sessionReflectionSaveFailed => 'Kon de reflectie niet opslaan.';

  @override
  String get retry => 'Opnieuw proberen';
}
