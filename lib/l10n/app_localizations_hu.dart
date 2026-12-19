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
  String get recognitionEngineTitle => 'Felismerő motor';

  @override
  String get engineDescription =>
      'Peak: lemezsablon-egyeztetés (alapértelmezett, valós fotókon a legjobb). Dart és OpenCV: a blob-motorok, összehasonlítás miatt megtartva.';

  @override
  String get engineOpenCvUnavailable =>
      'Az OpenCV nem érhető el ezen az eszközön — helyette a Dart motor van használva.';

  @override
  String get calibrationTitle => 'Cél kalibrálása';

  @override
  String get calibrationManual => 'Kézi';

  @override
  String get calibrationAutomatic => 'Automatikus';

  @override
  String get calibrationDescription =>
      'Kézi: koppints a külső gyűrű négy szélső pontjára. Automatikus: a gyűrűket a fotóból ismeri fel; kézi koppintásokra esik vissza, ha a felismerés nem elég biztos.';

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
  String get languageTitle => 'Nyelv';

  @override
  String get languageLabel => 'Nyelv';

  @override
  String get languageSystemDefault => 'Rendszer alapértelmezése';

  @override
  String get developerModeTitle => 'Fejlesztői mód';

  @override
  String get developerModeDescription =>
      'A hibák technikai okukat mutatják az appban, és stack trace-eket naplóznak a konzolba, és lent a detektor küszöbei állíthatóvá válnak. Debug buildekben alapból bekapcsolva.';

  @override
  String get keepPhotosTitle => 'Keep photos on device';

  @override
  String get keepPhotosDescription =>
      'Captured photos are written to disk so they can be inspected and pulled for recognition debugging. Without this switch — and without data-sharing consent — photos stay in memory only and are discarded when the app closes.';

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
  String get noEquipment => 'Még nincs felszerelés';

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
  String get fieldRiser => 'Riser';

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
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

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
  String get freePractice => 'Szabad edzés';

  @override
  String get freePracticeHint => '3 vagy 6 nyilas menetek, bármilyen távolság';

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
  String get lineBreakerTitle => 'Vonalérintéses pontozás';

  @override
  String get lineBreakerDescription =>
      'WA szabályok: a vonalat érintő nyél a magasabb értéket kapja. Kikapcsolva: szigorúan a nyílhegy szerinti pontozás.';

  @override
  String get start => 'Indítás';

  @override
  String get distanceLabel => 'Távolság';

  @override
  String get faceLabel => 'Cél';

  @override
  String arrowsPerEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString nyíl / menet';
  }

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
  String get switchToPad => 'Váltás értékpanelre';

  @override
  String get switchToTarget => 'Váltás célra';

  @override
  String get captureFailedPlain =>
      'Az a fotó nem használható — semmi sem lett mentve.';

  @override
  String captureFailedHeic(String error) {
    return 'Az a fotó nem használható: nem támogatott formátum — HEIC-ben ment a kamera? Válts JPEG-re. ($error)';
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
  String get adminConnectionTitle => 'Kapcsolat a szolgáltatással';

  @override
  String get adminEndpointLabel => 'A szolgáltatás végpontja';

  @override
  String get adminTokenLabel => 'Admin token';

  @override
  String get adminCheckConnection => 'Kapcsolat ellenőrzése';

  @override
  String adminServiceVersion(String version) {
    return 'Szolgáltatás verziója: $version';
  }

  @override
  String get adminNotConfigured =>
      'Először állítsd be a végpontot és az admin tokent';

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
  String adminActionFailed(String error) {
    return 'A művelet nem sikerült: $error';
  }

  @override
  String get recognitionDataTitle => 'Felismerési adatok';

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
  String get consentTitle =>
      'Help improve Upshot’s recognition engines and publish de-identified training datasets.';

  @override
  String get consentWhat =>
      'If you opt in, Upshot will send the recognition results and your corrections, target and calibration information, and a reduced 1024-pixel copy of the photo (never the original). These contributions are linked only to a device-generated identifier: no account, email address or name. Location and camera metadata are stripped. Published datasets contain only geometrically warped target-face crops, with backgrounds and bystanders removed.';

  @override
  String get consentRights =>
      'This is entirely optional and off until you switch it on. You can switch it off at any time and request permanent deletion of everything your device contributed; rejoining starts fresh. Images are kept for up to 90 days, then deleted automatically.';

  @override
  String get consentNot =>
      'No analytics, advertising or tracking. Nothing else leaves your phone.';

  @override
  String get consentClosing =>
      'By enabling this setting, you consent to both uses described above.';

  @override
  String get aboutAuthorsTitle => 'Authors';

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
  String get enrollmentNotConfigured =>
      'Set the endpoint (admin screen) and the app token first';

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
}
