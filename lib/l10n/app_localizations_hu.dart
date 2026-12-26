// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hungarian (`hu`).
class AppLocalizationsHu extends AppLocalizations {
  AppLocalizationsHu([String locale = 'hu']) : super(locale);

  @override
  String get settingsTitle => 'Beállítások';

  @override
  String get aboutTitle => 'Névjegy';

  @override
  String get versionTitle => 'Verzió';

  @override
  String get sourceCodeTitle => 'Forráskód';

  @override
  String get engineDescription =>
      'Hybrid (default): runs Peak and AI together and merges duplicate impacts, boosting consensus. Peak: disk-template matching. Holes: OpenCV where the native library is available, the pure-Dart engine elsewhere.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: the compact AnyUp-taught neural engine — experimental. Trained on synthetic faces; on real photos it trails the incumbent in the current proxy eval, so every proposal needs confirmation.';

  @override
  String get calibrationManual => 'Kézi';

  @override
  String get calibrationAuto => 'Auto';

  @override
  String get calibrationContour => 'Automatikus';

  @override
  String get calibrationNeural => 'Neural';

  @override
  String get calibrationDescription =>
      'Kézi: koppints a külső gyűrű négy szélső pontjára. Automatikus: a gyűrűket a fotóból ismeri fel; kézi koppintásokra esik vissza, ha a felismerés nem elég biztos.';

  @override
  String get calibrationNeuralNote =>
      'Experimental: single faces only; 3-spot uses the sheet fit. Falls back to the contour chain when the model is unavailable.';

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
  String get photoHelpTechnicalTitle => 'Engines and alignment modes';

  @override
  String get helpTooltip => 'Help';

  @override
  String get unitsTitle => 'Mértékegységek';

  @override
  String get unitsImperial => 'Angolszász';

  @override
  String get unitsMetric => 'Metrikus';

  @override
  String get unitsDescription =>
      'Hogyan jelennek meg a mérések (felszerelés: húzóerő, húzáshossz, …). A tárolt értékek váltáskor sosem változnak.';

  @override
  String get themeTitle => 'Téma';

  @override
  String get themeSystem => 'Rendszer';

  @override
  String get themeLight => 'Világos';

  @override
  String get themeDark => 'Sötét';

  @override
  String get themeDescription =>
      'Az app megjelenése: világos, sötét vagy a rendszer beállítása szerint.';

  @override
  String get lensSizeTitle => 'Nagyító';

  @override
  String get lensSizeSmall => 'Kis';

  @override
  String get lensSizeMedium => 'Közepes';

  @override
  String get lensSizeLarge => 'Nagy';

  @override
  String get lensSizeExtraLarge => 'Nagyon nagy';

  @override
  String get lensSizeDescription =>
      'A nagyító körének mérete, amikor hosszú nyomással helyezel el nyilakat.';

  @override
  String get languageTitle => 'Nyelv';

  @override
  String get languageLabel => 'Nyelv';

  @override
  String get languageSystemDefault => 'Rendszer alapértelmezése';

  @override
  String get developerModeTitle => 'Fejlesztői mód';

  @override
  String get developerModeDescription =>
      'A hibák technikai okukat mutatják az appban, és stack trace-eket naplóznak a konzolba, és lent a detektor küszöbei állíthatóvá válnak.';

  @override
  String get keepPhotosTitle => 'Fotók megtartása az eszközön';

  @override
  String get keepPhotosDescription =>
      'A készült fotók lemezre íródnak, hogy meg lehessen őket vizsgálni és le lehessen tölteni a felismerés hibakereséséhez. Ezen kapcsoló nélkül — és adatmegosztási hozzájárulás nélkül — a fotók csak memóriában maradnak, és az app bezárásakor megsemmisülnek.';

  @override
  String get recordRecognitionTitle => 'Felismerési adatok rögzítése';

  @override
  String get recordRecognitionDescription =>
      'Minden felismerési futást rögzít — a javaslatokat és a javításaidat — helyi JSON-ként a fotó mellett, hogy a felismerés javuljon. Soha nem töltődik fel; export a fotómegtekintőből. Alapból kikapcsolva.';

  @override
  String contrastThresholdLabel(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return 'Lyukak kontrasztküszöbe: $valueString';
  }

  @override
  String scoreThresholdLabel(String value) {
    return 'Peak alak-pontszám küszöb: $value';
  }

  @override
  String get settingsTooltip => 'Beállítások';

  @override
  String get newSessionTitle => 'Új munkamenet';

  @override
  String get newSessionSubtitle => 'Fordulók és szabad edzés';

  @override
  String get equipmentTitle => 'Felszerelés';

  @override
  String get equipmentEmpty => 'Még semmi nincs beállítva';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profil',
      one: '$countString profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statisztikák';

  @override
  String get statsEmpty => 'Nincs pontozott munkamenet';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString munkamenet',
      one: '$countString munkamenet',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Előzmények';

  @override
  String get noSessions => 'Még nincs munkamenet';

  @override
  String get emptyHistorySubtitle => 'A fordulóid és edzéseid itt jelennek meg';

  @override
  String get lastSessionJustNow => 'utolsó munkamenet az imént';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'utolsó munkamenet $timeAgo ezelőtt';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count perc';
  }

  @override
  String timeAgoHours(int count) {
    return '$count óra';
  }

  @override
  String timeAgoDays(int count) {
    return '$count nap';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count hét';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count hó';
  }

  @override
  String timeAgoYears(int count) {
    return '$count év';
  }

  @override
  String get firstRunHint =>
      'Kezdd itt: válassz egy fordulót, vagy szabad edzést és egyszerűen lőj.';

  @override
  String get firstRunHintTitle => 'Start your first session';

  @override
  String get firstRunHintAction => 'Start a session';

  @override
  String get deleteSession => 'Munkamenet törlése';

  @override
  String get groupingStats => 'Csoportosulási statisztikák';

  @override
  String get delete => 'Törlés';

  @override
  String get historyResume => 'folytatás';

  @override
  String get historyIncomplete => 'Befejezetlen';

  @override
  String get historyPracticeOnly => 'Csak edzés';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString nyíl';
  }

  @override
  String get deleteDialogTitle => 'Törli a munkamenetet?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" véglegesen törlődik, fotókkal együtt.';
  }

  @override
  String get deleteEquipmentTitle => 'Felszerelés törlése?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" véglegesen törlődik.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString munkamenet',
      one: '$countString munkamenet',
    );
    return 'A(z) \"$name\" felszerelést $_temp0 használta. Ezek a munkamenetek megtartják pontszámaikat és dátumaikat, felszerelés-címke nélkül jelennek meg.';
  }

  @override
  String get cancel => 'Mégse';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString pont';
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
    return 'átl. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString nyíl';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return '$name · $setup';
  }

  @override
  String get groupingWholeSession => 'Csoportosulás — teljes munkamenet';

  @override
  String get needPositions =>
      'Kevesebb mint két pozicionált nyíl. Pozíciók gyűjtéséhez pontozz a célra koppintva (vagy a menet fotóján).';

  @override
  String get medianRadius => 'Medián sugár';

  @override
  String get meanRadius => 'Átlagos sugár';

  @override
  String get extremeSpread => 'Legnagyobb szórás';

  @override
  String get groupCenter => 'Csoport közepe';

  @override
  String offsetRight(String value) {
    return '$value cm jobbra';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm balra';
  }

  @override
  String offsetLow(String value) {
    return '$value cm lejjebb';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm feljebb';
  }

  @override
  String get onCenter => 'a középen';

  @override
  String get replaySession => 'Munkamenet visszajátszása';

  @override
  String get faceViewPoints => 'Találatok';

  @override
  String get faceViewGrouping => 'Csoportosulás';

  @override
  String get faceViewDensity => 'Sűrűség';

  @override
  String get densitySemantics =>
      'Találat-sűrűség céltáblánként: minél mélyebb az arany, annál több nyíl landol ott';

  @override
  String get densityModeOverall => 'Összesen';

  @override
  String get densityModePerSpot => 'Lőlaponként';

  @override
  String get impactPatterns => 'Találati mintázatok';

  @override
  String get impactGroupByFaceDistance => 'Tábla és távolság';

  @override
  String get impactGroupByFace => 'Tábla';

  @override
  String spotCountLabel(int count) {
    return '$count cél';
  }

  @override
  String get untaggedEquipment => 'Felszerelés nélkül';

  @override
  String get impactFirstHalf => 'Első fél';

  @override
  String get impactSecondHalf => 'Második fél';

  @override
  String get noEquipment => 'Felszerelés nélkül';

  @override
  String get perEnd => 'Menetenként';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Menet $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'medián $median cm · szórás $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$shownString. nyíl / $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'medián $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Lőlap $indexString';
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
      'Medián csoportosulás menetenként. Koppints egy menetre ugráshoz.';

  @override
  String get pause => 'Szünet';

  @override
  String get play => 'Lejátszás';

  @override
  String get replayPosition => 'Lejátszási pozíció';

  @override
  String get targetFaceSemantics =>
      'Cél. Koppints oda, ahová a nyíl talált, hogy pontozd.';

  @override
  String get statsNoSessions => 'Még nincs pontozott munkamenet';

  @override
  String get statSessions => 'Munkamenetek';

  @override
  String get statArrows => 'Nyilak';

  @override
  String get statAvgArrow => 'Átl. / nyíl';

  @override
  String get avgByDistance => 'Nyílonkénti átlag távolság szerint';

  @override
  String avgPerArrow(String value) {
    return 'nyílonként átl. $value';
  }

  @override
  String get recognitionAccuracy => 'Felismerés pontossága';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% megtartva';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString megtartva · $correctedString javítva';
  }

  @override
  String get noArrowsYet => 'még nincs nyíl';

  @override
  String get addEquipment => 'Felszerelés hozzáadása';

  @override
  String get editEquipment => 'Felszerelés szerkesztése';

  @override
  String get showArchived => 'Archiváltak mutatása';

  @override
  String get noSpecs => 'Még nincsenek adatok';

  @override
  String archivedName(String name) {
    return '$name (archiválva)';
  }

  @override
  String copyName(String name) {
    return '$name (másolat)';
  }

  @override
  String get edit => 'Szerkesztés';

  @override
  String get duplicate => 'Duplikálás';

  @override
  String get unarchive => 'Visszahozás archívumból';

  @override
  String get archive => 'Archiválás';

  @override
  String get save => 'Mentés';

  @override
  String get fieldName => 'Név';

  @override
  String get fieldType => 'Típus';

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
  String get sectionBow => 'Íj';

  @override
  String get sectionAccessories => 'Kiegészítők';

  @override
  String get sectionSightMarks => 'Célzójelek';

  @override
  String get sectionArrows => 'Nyilak';

  @override
  String get sectionNotes => 'Jegyzetek';

  @override
  String get fieldRiser => 'Középrész';

  @override
  String get fieldLimbs => 'Karok';

  @override
  String get fieldBow => 'Íj';

  @override
  String get fieldCamType => 'Cam típus';

  @override
  String get fieldLetOff => 'Let-off';

  @override
  String get fieldConstruction => 'Építés';

  @override
  String get fieldMaterial => 'Anyag';

  @override
  String get fieldDrawWeight => 'Húzóerő';

  @override
  String get fieldDrawLength => 'Húzáshossz';

  @override
  String get fieldBraceHeight => 'Húrmagasság';

  @override
  String get fieldTiller => 'Tiller';

  @override
  String get fieldStringMaterial => 'Húr anyaga';

  @override
  String get fieldStringStrands => 'Húr szálai';

  @override
  String get fieldNockingPoint => 'Nocking pont';

  @override
  String get fieldSight => 'Célzó';

  @override
  String get fieldStabilizers => 'Stabilizátorok';

  @override
  String get fieldClicker => 'Kattintó';

  @override
  String get fieldPlunger => 'Berger';

  @override
  String get fieldArrowRest => 'Nyílfekvés';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Release';

  @override
  String get fieldShaft => 'Nyélcső';

  @override
  String get fieldSpine => 'Spine';

  @override
  String get fieldCutLength => 'Vágási hossz';

  @override
  String get fieldPointType => 'Hegy típus';

  @override
  String get fieldPointWeight => 'Hegy súlya';

  @override
  String get fieldFletching => 'Tollazat';

  @override
  String get fieldNocks => 'Nockok';

  @override
  String get fieldNotes => 'Hangolási / beállítási jegyzetek';

  @override
  String get fieldDistanceM => 'Távolság (m)';

  @override
  String get fieldElevation => 'Magasság';

  @override
  String get fieldWindage => 'Oldalirány';

  @override
  String get fieldNote => 'Jegyzet';

  @override
  String get removeSightMark => 'Célzójel eltávolítása';

  @override
  String get addSightMark => 'Célzójel hozzáadása';

  @override
  String get manageEquipment => 'Felszerelés kezelése';

  @override
  String get noneOption => 'Nincs';

  @override
  String get roundsTitle => 'Fordulók';

  @override
  String get outdoorGroup => 'Szabadtéri';

  @override
  String get indoorGroup => 'Terem';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString nyíl · $distanceString m';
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
  String get freePractice => 'Szabad edzés';

  @override
  String get freePracticeHint =>
      'Bármilyen lap és távolság — tetszőleges hosszú menetek';

  @override
  String get nextEnd => 'Következő menet';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Szabad edzés · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Edzőmenetek a pontozás előtt';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString nyíl / edzőmenet';
  }

  @override
  String get arrowsPerEndLabel => 'Nyilak soronként';

  @override
  String get lineBreakerTitle => 'Vonalérintéses pontozás';

  @override
  String get lineBreakerDescription =>
      'WA szabályok: a vonalat érintő nyél a magasabb értéket kapja. Kikapcsolva: szigorúan a nyílhegy szerinti pontozás.';

  @override
  String get xRingTitle => 'X-gyűrű (belső tízes)';

  @override
  String get xRingDescription =>
      'A belső tízesbe talált nyilakat X-ként számolja. Alapértelmezésben a lapot követi: a World Archery csak 122/80 cm-es lapokon nyomtat X-gyűrűt.';

  @override
  String get autoBeginTitle => 'Pontozás automatikus indítása';

  @override
  String get autoBeginDescription =>
      'A beállított gyakorló végek után a céltábla-csere kérdése magától felteszi és elindítja a kört';

  @override
  String get start => 'Indítás';

  @override
  String get distanceLabel => 'Távolság';

  @override
  String get faceLabel => 'Cél';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Edzőmenet $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Edzőmenet $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — edzés';
  }

  @override
  String get notScored => 'nincs pontozva';

  @override
  String get practiceNote =>
      'Az edzőnyilak rögzítésre kerülnek, de sosem számítanak a forduló pontszámába.';

  @override
  String get beginScoring => 'Pontozás indítása';

  @override
  String get keepPracticing => 'Gyakorlás folytatása';

  @override
  String get facesChangedTitle => 'Cserélted a célokat az edzés után?';

  @override
  String get facesChangedBody =>
      'Az edzőnyilak lyukakat hagynak. Ha a célok cserélve voltak, az edzőlyukak elfelejtődnek; ha nem, ismert lyukakként számítanak a fotós pontozáshoz.';

  @override
  String get sameFaces => 'Ugyanazok a célok';

  @override
  String get changed => 'Cserélve';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Menet $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Menet fotójának hozzáadása';

  @override
  String get photoAttachedTooltip =>
      'Menet fotója (koppints a megtekintéshez vagy újrafelvételhez)';

  @override
  String get photoReplacedNote =>
      'A fotó kicserélve — a menet pontjai megmaradnak';

  @override
  String get cameraPermissionMessage =>
      'A végek lefényképezéséhez kamera-hozzáférés kell — engedélyezd a Beállításokban és térj vissza, vagy mondj le és válassz képet a galériából';

  @override
  String get captureInAppUnavailable =>
      'A beépített kamera nem érhető el — a rendszer kamerája lesz használva';

  @override
  String get switchToPad => 'Váltás értékpanelre';

  @override
  String get switchToTarget => 'Váltás célra';

  @override
  String get captureFailedPlain =>
      'Az a fotó nem használható — semmi sem lett mentve.';

  @override
  String captureFailedHeic(String error) {
    return 'Ez a fotó nem használható: nem támogatott formátum — a platform nem tudta JPEG-re konvertálni (egy HEIC, amit ez az eszköz nem tud dekódolni?). ($error)';
  }

  @override
  String captureFailedDetail(String error) {
    return 'Az a fotó nem használható: $error';
  }

  @override
  String get viewPhoto => 'Fotó megtekintése';

  @override
  String get scoreOnPhoto => 'Pontozás ezen a fotón';

  @override
  String get retakePhoto => 'Újrakép a kamerával';

  @override
  String get takePhoto => 'Fotó készítése';

  @override
  String get chooseFromGallery => 'Választás a galériából';

  @override
  String get noRunRecords => 'Nincs rögzített felismerési adat ehhez a fotóhoz';

  @override
  String get recognitionRuns => 'Felismerési futások';

  @override
  String get shareRunRecords => 'Felismerési adatok megosztása';

  @override
  String get close => 'Bezárás';

  @override
  String get newPaperFromNextEnd => 'Új cél a következő menettől';

  @override
  String get newPaperDialogTitle => 'Új cél a következő menettől?';

  @override
  String get newPaperDialogBody =>
      'A lyukkövetés nullázódik: az új célon lévő nyilak már nem egyeznek a korábban lőtt lyukakkal. A folyamatban lévő menet nyilai a régi célon maradnak.';

  @override
  String get markNewPaper => 'Új cél megjelölése';

  @override
  String get endSession => 'Munkamenet befejezése';

  @override
  String get sessionActionsTooltip => 'Munkamenet-műveletek';

  @override
  String get undoLastArrow => 'Utolsó nyíl visszavonása';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Mellélőés dupla spot miatt: $notation volt, M-t ér';
  }

  @override
  String wasLabel(String notation) {
    return '$notation volt';
  }

  @override
  String get statTotal => 'Összesen';

  @override
  String get statAvg => 'Átl.';

  @override
  String get noEndsYet => 'Még nincs menet';

  @override
  String get roundComplete => 'Forduló kész';

  @override
  String avgGroupSpread(String value) {
    return 'átlagos csoportszórás $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return '$name';
  }

  @override
  String get arrowValues => 'Nyílértékek';

  @override
  String get restartRound => 'Forduló újraindítása';

  @override
  String get newPersonalBest => 'Új személyes csúcs';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Személyes csúcs $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Egyenlő a csúcsoddal — előrébb a számításnál';

  @override
  String get tiesBehindOnCountback =>
      'Egyenlő a csúcsoddal — hátrébb a számításnál';

  @override
  String get tiesEqualByCountback =>
      'Egyenlő a csúcsoddal — döntetlen a számításnál';

  @override
  String get autoCalibrationUnavailable =>
      'Automatikus kalibráció nem érhető el';

  @override
  String get autoCalibrationFailed => 'Automatikus kalibráció sikertelen';

  @override
  String autoCalibrationFailedReason(String reason) {
    return 'Automatikus kalibráció sikertelen ($reason)';
  }

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — koppints a gyűrű négy szélső pontjára';
  }

  @override
  String get calibrationInvalidPoints =>
      'Ezek a pontok nem határoznak meg célt — koppints újra a gyűrű négy szélső pontjára';

  @override
  String get recalibrate => 'újrakalibrálás';

  @override
  String get looksLikeSpotFace => 'Ez egy 3-spot célnak tűnik';

  @override
  String get scoreWithoutPhoto => 'Pontozás fotó nélkül';

  @override
  String get ringsDontMatch => 'A gyűrűk nem illeszkednek ehhez a célhoz';

  @override
  String get selectionQuestion => 'Melyik cél? Koppints a helyesre';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return '$numberString. cél kiválasztása';
  }

  @override
  String get recognizing => 'Felismerés…';

  @override
  String get recognitionFailed =>
      'Felismerés sikertelen — koppints a pontozáshoz';

  @override
  String recognitionFailedDetail(String error) {
    return 'Felismerés sikertelen — $error (koppints a pontozáshoz)';
  }

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString nyíl hiányzik — koppints oda, ahová mentek',
      one: '$countString nyíl hiányzik — koppints oda, ahová ment',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibrálás…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Koppints a külső gyűrű $edge szélére ($indexString / $totalString)';
  }

  @override
  String get edgeTop => 'felső';

  @override
  String get edgeRight => 'jobb';

  @override
  String get edgeBottom => 'alsó';

  @override
  String get edgeLeft => 'bal';

  @override
  String get dataSectionTitle => 'Adatok';

  @override
  String get exportDataTitle => 'Adatok exportálása';

  @override
  String get exportDataDescription =>
      'Egy archívum az összes munkamenettel, fotóval és felismerési adattal, megosztással mentve. Az app beállításai nem szerepelnek benne.';

  @override
  String get importDataTitle => 'Adatok importálása';

  @override
  String get importDataDescription =>
      'Visszaállít egy exportot, lecserélve mindent, ami ezen az eszközön van. Az app beállításai érintetlenek maradnak.';

  @override
  String get importConfirmTitle => 'Minden adat cseréje?';

  @override
  String get importConfirmBody =>
      'A biztonsági mentés lecseréli az eszközön lévő összes munkamenetet, fotót és felszerelés-profilt. Nem vonható vissza.';

  @override
  String get importConfirmAction => 'Csere';

  @override
  String get importSuccess => 'Mentés visszaállítva';

  @override
  String exportFailed(String error) {
    return 'Az exportálás nem sikerült: $error';
  }

  @override
  String importFailed(String error) {
    return 'Az importálás nem sikerült: $error';
  }

  @override
  String get importNotBackup => 'Ez a fájl nem Upshot-mentés';

  @override
  String get importNewerSchema =>
      'A mentés újabb app-verzióból származik — először frissítsd az appot';

  @override
  String get importCorrupt => 'A mentés sérült';

  @override
  String get importSessionActive =>
      'Zárd be a folyamatban lévő munkamenetet az importálás előtt';

  @override
  String get adminTitle => 'Adminisztráció';

  @override
  String get adminDescription =>
      'A szolgáltatás kezelőjének eszközei: regisztrációs kódok, függőben lévő kérések, eszközök előléptetése';

  @override
  String adminPendingCount(Object count) {
    return '$count regisztrációs kérelem vár';
  }

  @override
  String get adminConnectionTitle => 'Kapcsolat a szolgáltatással';

  @override
  String get adminEndpointLabel => 'A szolgáltatás végpontja';

  @override
  String get adminTokenLabel => 'Adminisztrációs token';

  @override
  String get adminSecretLabel => 'Előléptetési titok';

  @override
  String get adminSecretHint =>
      'Ezen eszköz előléptetéséből — az aláírása és ez a titok együtt nyitja meg a felületet';

  @override
  String get adminCheckConnection => 'Kapcsolat ellenőrzése';

  @override
  String adminServiceVersion(String version) {
    return 'Szolgáltatás verziója: $version';
  }

  @override
  String get adminNotConfigured =>
      'Előbb állítsd be a végpontot és egy admin hitelesítő adatot — a tokent vagy az eszköz előléptetési titkát';

  @override
  String get adminBadEndpoint => 'A végpont nem érvényes URL';

  @override
  String get endpointInsecure =>
      'A végpontnak https-t kell használnia — sima http csak localhosthoz';

  @override
  String get adminCodesTitle => 'Regisztrációs kódok';

  @override
  String get adminMintCodes => 'Kódok létrehozása';

  @override
  String adminCodeExpires(String date) {
    return 'Érvényes: $date';
  }

  @override
  String get adminCopyCode => 'Kód másolása';

  @override
  String get adminCodeCopied => 'Kód kimásolva';

  @override
  String get adminPendingTitle => 'Függőben lévő kérések';

  @override
  String get adminPendingEmpty =>
      'Nincs függőben lévő kérés. Frissíts az ellenőrzéshez.';

  @override
  String adminPendingSince(String date) {
    return 'Kérve: $date';
  }

  @override
  String get adminRefresh => 'Frissítés';

  @override
  String get adminApprove => 'Jóváhagy';

  @override
  String get adminReject => 'Elutasít';

  @override
  String get adminPromoteTitle => 'Eszköz előléptetése';

  @override
  String get adminPromoteDescription =>
      'Admin jogok adása egy regisztrált eszköznek az eszközazonosítója alapján';

  @override
  String get adminPromoteDeviceIdLabel => 'Eszközazonosító';

  @override
  String get adminPromoteAction => 'Előléptetés';

  @override
  String adminPromoted(String adminId) {
    return 'Előléptetve; admin azonosító $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Előléptetési titok';

  @override
  String get adminPromotedSecretBody =>
      'Add át az előléptetett eszköz tulajdonosának: az ő admin képernyőjének Előléptetési titok mezőjébe való, és pontosan most látszik egyszer.';

  @override
  String get adminPromotedSecretCopy => 'Titok másolása';

  @override
  String get adminSecretCopied => 'Titok kimásolva';

  @override
  String adminActionFailed(String error) {
    return 'A művelet nem sikerült: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Felismerési adatok megosztása';

  @override
  String get recognitionDataToggleDescription =>
      'Opcionális — a hozzájárulási képernyő pontosan mutatja, mit küldene el';

  @override
  String get consentPolicyLink => 'Teljes adatvédelmi tájékoztató';

  @override
  String get consentEnable => 'Engedélyezés';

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
  String get aboutAuthorsTitle => 'Szerzők';

  @override
  String get aboutAcknowledgement => 'With the support of Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licenc';

  @override
  String get aboutSupportTitle => 'Támogasd a projektet';

  @override
  String get enrollmentTitle => 'Regisztráció';

  @override
  String get enrollmentDescription =>
      'Az eszköz regisztrálása a felismerési adatprogramba';

  @override
  String get enrollmentAppTokenLabel => 'App-token';

  @override
  String get enrollmentStatusTitle => 'Állapot';

  @override
  String get enrollmentUnknown => 'Még nincs regisztrálva';

  @override
  String get enrollmentEnrolled => 'Regisztrálva — ez az eszköz hozzájárulhat';

  @override
  String get enrollmentPending => 'Jóváhagyásra vár — a kezelő dönt';

  @override
  String get enrollmentRejected =>
      'Elutasítva — kérj újra, vagy használj kódot';

  @override
  String get enrollmentExpired => 'A kérés lejárt — próbáld újra';

  @override
  String get enrollmentDead =>
      'Ez az identitás törölve lett a szolgáltatásban. A törlés végleges: az egyetlen út vissza a friss kezdet.';

  @override
  String get enrollmentStartFresh => 'Újrakezdés';

  @override
  String get enrollmentCodeLabel => 'Regisztrációs kód';

  @override
  String get enrollmentEnroll => 'Regisztrálás';

  @override
  String get enrollmentScan => 'Kód beolvasása';

  @override
  String get enrollmentRequest => 'Hozzáférés kérése';

  @override
  String get enrollmentCheck => 'Állapot ellenőrzése';

  @override
  String get enrollmentContact => 'Kapcsolatfelvétel a kezelővel';

  @override
  String get enrollmentPendingHint =>
      'A kérelmek kézi ellenőrzéssel mennek. Semmilyen személyes adatot nem gyűjt a program és nem is kell — a kezelő csak a fenti eszközazonosítót látja.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Állítsd be előbb a végpontot (admin képernyő)';

  @override
  String get enrollmentNotConfiguredAppToken => 'Add meg előbb az app-tokent';

  @override
  String get enrollmentCodeRequired => 'Adj meg előbb egy regisztrációs kódot';

  @override
  String get qrScanTitle => 'Regisztrációs kód beolvasása';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Kapcsolódás ehhez: $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Ez a regisztrációs kód innen származik: $host. Az általad beküldött futási rekordok és fotók oda lesznek elküldve.';
  }

  @override
  String get enrollmentConfirmAction => 'Kapcsolódás';

  @override
  String get enrollmentQrUnsupported =>
      'Ehhez a QR-kódhoz az app újabb verziója kell.';

  @override
  String get enrollmentAppTokenRefused =>
      'A szolgáltatás elutasította az app tokenjét. Ha kézzel adtad meg, ellenőrizd; különben ez az appverzió túl régi — frissítsd.';

  @override
  String get dismissProposal => 'Javaslat elvetése';

  @override
  String proposalSemantics(String value) {
    return 'Nyíljavaslat, $value értékkel — koppints a megerősítéshez';
  }

  @override
  String promotableSemantics(String value) {
    return 'Ismert lyuk, $value értékkel — koppints a beleszámításához ebbe a menetbe';
  }

  @override
  String get enrollmentDeleteData => 'Adataid törlése a szolgáltatásból';

  @override
  String get enrollmentDeleteDataDescription =>
      'Minden feltöltött futási rekord és fotó végleg eltávozik a szolgáltatásból; ezen a telefonon semmihez nem nyúl';

  @override
  String get enrollmentDeleteConfirmTitle => 'Mindent törölsz?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Az eszköz által feltöltött összes futási rekord és fotó végleg törlődik a szolgáltatásból. Ez nem érinti a telefonon tárolt semmit.';

  @override
  String get enrollmentDeleteConfirmAction => 'Törlés';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objektum törölve a szolgáltatásból';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Koppints a $spot külső gyűrűjének $edge szélére ($index / $total)';
  }

  @override
  String get sheetSpotTop => 'felső lőlap';

  @override
  String get sheetSpotMiddle => 'középső lőlap';

  @override
  String get sheetSpotBottom => 'alsó lőlap';

  @override
  String get sheetSpotBottomLeft => 'bal alsó lőlap';

  @override
  String get sheetSpotBottomRight => 'jobb alsó lőlap';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString lőlap elhelyezve a lap elrendezése szerint',
      one: '$countString lőlap elhelyezve a lap elrendezése szerint',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Impact detection';

  @override
  String get taskBSectionTitle => 'Face alignment';
}
