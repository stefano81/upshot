// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Czech (`cs`).
class AppLocalizationsCs extends AppLocalizations {
  AppLocalizationsCs([String locale = 'cs']) : super(locale);

  @override
  String get settingsTitle => 'Nastavení';

  @override
  String get aboutTitle => 'O aplikaci';

  @override
  String get versionTitle => 'Verze';

  @override
  String get sourceCodeTitle => 'Zdrojový kód';

  @override
  String get engineDescription =>
      'Hybridní (výchozí): spouští Peak a AI společně a slučuje duplicitní zásahy, čímž posiluje shodu. Peak: porovnávání s diskovou šablonou. Holes: OpenCV tam, kde je dostupná nativní knihovna, jinde čistě dartový engine.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: kompaktní neuronový engine vytrénovaný pomocí AnyUp — experimentální. Trénovaný na syntetických terčích; na reálných fotografiích zaostává za stávajícím enginem v aktuálním proxy hodnocení, proto je nutné každý návrh potvrdit.';

  @override
  String get photoHelpTitle => 'Nápověda k bodování podle fotografie';

  @override
  String get photoHelpIntro =>
      'Bodování podle fotografie je volitelné. Ruční bodování funguje stejně s fotografií i bez ní.';

  @override
  String get photoHelpAlignmentTitle => 'Zarovnání terče';

  @override
  String get photoHelpAlignmentBody =>
      'Najde na fotografii kruhy terče, aby vaše klepnutí a zjištěné zásahy odpovídaly správnému skóre. Pokud automatické zarovnání není dostatečně spolehlivé, klepněte sami na čtyři krajní body kruhů. Kdykoli můžete znovu kalibrovat.';

  @override
  String get photoHelpImpactTitle => 'Detekce zásahů';

  @override
  String get photoHelpImpactBody =>
      'Navrhuje otvory po šípech na zarovnané fotografii. Každý návrh potvrdíte, přesunete nebo zamítnete; bez vašeho potvrzení se nic neboduje. Pokud detekce selže, pokračujte v ručním bodování.';

  @override
  String get photoHelpManualTitle => 'Ruční postupy';

  @override
  String get photoHelpManualBody =>
      'Ruční bodování, ruční kalibrace a opravy návrhů jsou podporované postupy, nikoli chybové stavy.';

  @override
  String get photoHelpTechnicalTitle => 'Enginy a režimy zarovnání';

  @override
  String get helpTooltip => 'Nápověda';

  @override
  String get unitsTitle => 'Jednotky';

  @override
  String get unitsImperial => 'Imperiální';

  @override
  String get unitsMetric => 'Metrické';

  @override
  String get unitsDescription =>
      'Jak se zobrazují měření (vybavení: síla nátahu, délka nátahu, …). Uložené hodnoty se při přepnutí nikdy nemění.';

  @override
  String get themeTitle => 'Motiv';

  @override
  String get themeSystem => 'Systém';

  @override
  String get themeLight => 'Světlý';

  @override
  String get themeDark => 'Tmavý';

  @override
  String get themeDescription =>
      'Vzhled aplikace: světlý, tmavý nebo podle systému.';

  @override
  String get lensSizeTitle => 'Lupa';

  @override
  String get lensSizeSmall => 'Malá';

  @override
  String get lensSizeMedium => 'Střední';

  @override
  String get lensSizeLarge => 'Velká';

  @override
  String get lensSizeExtraLarge => 'Velmi velká';

  @override
  String get lensSizeDescription =>
      'Jak velký je kruh lupy při umísťování šípů dlouhým stiskem.';

  @override
  String get lensReadoutTitle => 'Náhled skóre';

  @override
  String get lensReadoutDescription =>
      'Při umísťování šípů lupou zobrazit skóre, které se po uvolnění započítá.';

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
  String get languageTitle => 'Jazyk';

  @override
  String get languageLabel => 'Jazyk';

  @override
  String get languageSystemDefault => 'Podle systému';

  @override
  String get recordRecognitionTitle => 'Zaznamenávat data rozpoznávání';

  @override
  String get recordRecognitionDescription =>
      'Ukládá každý průběh rozpoznávání — návrhy a vaše opravy — jako místní JSON vedle fotky, aby se rozpoznávání zlepšovalo. Nikdy se nenahrává; export z prohlížeče fotek. Ve výchozím nastavení vypnuto.';

  @override
  String get recognitionDataSectionTitle => 'Data rozpoznávání';

  @override
  String get settingsTooltip => 'Nastavení';

  @override
  String get newSessionTitle => 'Nová relace';

  @override
  String get newSessionSubtitle => 'Kola a volný trénink';

  @override
  String get equipmentTitle => 'Vybavení';

  @override
  String get equipmentEmpty => 'Zatím nic nenastaveno';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profilů',
      many: '$countString profilu',
      few: '$countString profily',
      one: '$countString profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statistiky';

  @override
  String get statsEmpty => 'Žádné bodované relace';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString relací',
      many: '$countString relace',
      few: '$countString relace',
      one: '$countString relace',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Historie';

  @override
  String get noSessions => 'Zatím žádné relace';

  @override
  String get emptyHistorySubtitle => 'Vaše výsledky a tréninky se objeví tady';

  @override
  String get lastSessionJustNow => 'poslední relace právě teď';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'poslední relace před $timeAgo';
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
    return '$count t';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count m';
  }

  @override
  String timeAgoYears(int count) {
    return '$count r';
  }

  @override
  String get firstRunHint =>
      'Začněte zde: vyberte kolo, nebo volný trénink a prostě střílejte.';

  @override
  String get firstRunHintTitle => 'Začněte svou první relaci';

  @override
  String get firstRunHintAction => 'Zahájit relaci';

  @override
  String get deleteSession => 'Smazat relaci';

  @override
  String get groupingStats => 'Statistiky soustředění';

  @override
  String get delete => 'Smazat';

  @override
  String get historyResume => 'pokračovat';

  @override
  String get historyIncomplete => 'Nedokončená';

  @override
  String get historyPracticeOnly => 'Jen trénink';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString šípů';
  }

  @override
  String get deleteDialogTitle => 'Smazat relaci?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" bude trvale odstraněna, včetně fotografií.';
  }

  @override
  String get deleteEquipmentTitle => 'Smazat vybavení?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" bude trvale odstraněno.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString relacích',
      many: '$countString relacích',
      few: '$countString relacích',
      one: '$countString relaci',
    );
    return '\"$name\" bylo použito v $_temp0. Tyto relace si zachovají skóre a data, budou zobrazeny bez štítku vybavení.';
  }

  @override
  String get cancel => 'Zrušit';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString b.';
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
    return 'prům. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString šípů';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 's $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Soustředění — celá relace';

  @override
  String get needPositions =>
      'Méně než dva šípy s pozicí. Získávejte pozice klepáním na terč (nebo na fotku série).';

  @override
  String get medianRadius => 'Mediánový poloměr';

  @override
  String get meanRadius => 'Průměrný poloměr';

  @override
  String get extremeSpread => 'Největší rozptyl';

  @override
  String get groupCenter => 'Střed skupiny';

  @override
  String offsetRight(String value) {
    return '$value cm vpravo';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm vlevo';
  }

  @override
  String offsetLow(String value) {
    return '$value cm níže';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm výš';
  }

  @override
  String get onCenter => 've středu';

  @override
  String get replaySession => 'Přehrát relaci';

  @override
  String get faceViewPoints => 'Zásahy';

  @override
  String get faceViewGrouping => 'Skupiny';

  @override
  String get faceViewDensity => 'Hustota';

  @override
  String get densitySemantics =>
      'Hustota zásahů podle terče: čím tmavší zlatá, tím víc šipů dopadá na dané místo';

  @override
  String get densityModeOverall => 'Celkově';

  @override
  String get densityModePerSpot => 'Po terčích';

  @override
  String get impactPatterns => 'Vzory zásahů';

  @override
  String get impactGroupByFaceDistance => 'Terč a vzdálenost';

  @override
  String get impactGroupByFace => 'Terč';

  @override
  String spotCountLabel(int count) {
    return '$count-terčový';
  }

  @override
  String get untaggedEquipment => 'Beze vybavení';

  @override
  String get impactFirstHalf => 'První polovina';

  @override
  String get impactSecondHalf => 'Druhá polovina';

  @override
  String get noEquipment => 'Beze vybavení';

  @override
  String get perEnd => 'Na sérii';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Série $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'medián $median cm · rozptyl $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Šíp $shownString z $totalString';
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

    return 'Terč $indexString';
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
      'Medián soustředění po sériích. Klepnutím přejdete na sérii.';

  @override
  String get pause => 'Pauza';

  @override
  String get play => 'Přehrát';

  @override
  String get replayPosition => 'Pozice přehrávání';

  @override
  String get targetFaceSemantics =>
      'Terč. Klepněte, kam šíp dopadl, a ohodnoťte ho.';

  @override
  String get statsNoSessions => 'Zatím žádné bodované relace';

  @override
  String get statSessions => 'Relace';

  @override
  String get statArrows => 'Šípy';

  @override
  String get statAvgArrow => 'Prům. / šíp';

  @override
  String get avgByDistance => 'Průměr na šíp podle vzdálenosti';

  @override
  String avgPerArrow(String value) {
    return 'prům. $value na šíp';
  }

  @override
  String get recognitionAccuracy => 'Přesnost rozpoznávání';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% ponecháno';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString ponecháno · $correctedString opraveno';
  }

  @override
  String get noArrowsYet => 'zatím žádné šípy';

  @override
  String get addEquipment => 'Přidat vybavení';

  @override
  String get editEquipment => 'Upravit vybavení';

  @override
  String get showArchived => 'Zobrazit archivované';

  @override
  String get noSpecs => 'Zatím žádné údaje';

  @override
  String archivedName(String name) {
    return '$name (archivováno)';
  }

  @override
  String copyName(String name) {
    return '$name (kopie)';
  }

  @override
  String get edit => 'Upravit';

  @override
  String get duplicate => 'Duplikovat';

  @override
  String get unarchive => 'Obnovit z archivu';

  @override
  String get archive => 'Archivovat';

  @override
  String get save => 'Uložit';

  @override
  String get fieldName => 'Název';

  @override
  String get fieldType => 'Typ';

  @override
  String get equipmentTypeRecurve => 'Klasický';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradiční';

  @override
  String get equipmentTypeLongbow => 'Dlouhý luk';

  @override
  String get equipmentTypeHistorical => 'Historický';

  @override
  String get equipmentTypeHorsebow => 'Mongolský jezdecký luk';

  @override
  String get equipmentTypeOther => 'Jiný';

  @override
  String get sectionBow => 'Luk';

  @override
  String get sectionAccessories => 'Příslušenství';

  @override
  String get sectionSightMarks => 'Značky mířidla';

  @override
  String get sectionArrows => 'Šípy';

  @override
  String get sectionNotes => 'Poznámky';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Ramena';

  @override
  String get fieldBow => 'Luk';

  @override
  String get fieldCamType => 'Typ camů';

  @override
  String get fieldLetOff => 'Let-off (snížení tahu)';

  @override
  String get fieldConstruction => 'Konstrukce';

  @override
  String get fieldMaterial => 'Materiál';

  @override
  String get fieldDrawWeight => 'Síla nátahu';

  @override
  String get fieldDrawLength => 'Délka nátahu';

  @override
  String get fieldBraceHeight => 'Výška tětivy';

  @override
  String get fieldTiller => 'Tiller (vyvážení)';

  @override
  String get fieldStringMaterial => 'Materiál tětivy';

  @override
  String get fieldStringStrands => 'Prameny tětivy';

  @override
  String get fieldNockingPoint => 'Nocking point';

  @override
  String get fieldSight => 'Mířidlo';

  @override
  String get fieldStabilizers => 'Stabilizátory';

  @override
  String get fieldClicker => 'Klikr';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Rest';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Release';

  @override
  String get fieldShaft => 'Hřídel';

  @override
  String get fieldSpine => 'Spine (tuhost)';

  @override
  String get fieldCutLength => 'Délka střihu';

  @override
  String get fieldPointType => 'Typ hrotu';

  @override
  String get fieldPointWeight => 'Váha hrotu';

  @override
  String get fieldFletching => 'Opeření';

  @override
  String get fieldNocks => 'Nocky';

  @override
  String get fieldNotes => 'Poznámky k ladění / nastavení';

  @override
  String get fieldDistanceM => 'Vzdálenost (m)';

  @override
  String get fieldElevation => 'Výška';

  @override
  String get fieldWindage => 'Boční korekce';

  @override
  String get fieldNote => 'Poznámka';

  @override
  String get removeSightMark => 'Odebrat značku mířidla';

  @override
  String get addSightMark => 'Přidat značku mířidla';

  @override
  String get handednessRight => 'Pravák';

  @override
  String get handednessLeft => 'Levák';

  @override
  String get equipmentNameRequired => 'Zadejte název';

  @override
  String get validationNumber => 'Zadejte číslo';

  @override
  String get validationWholeNumber => 'Zadejte celé číslo';

  @override
  String get validationPositive => 'Musí být větší než 0';

  @override
  String get validationLetOffRange => 'Zadejte hodnotu mezi 0 a 100';

  @override
  String get validationSightMarkDistance => 'Zadejte vzdálenost';

  @override
  String get validationSightMarkElevation => 'Zadejte výšku';

  @override
  String get sightMarkScaleHint => 'Odečet stupnice';

  @override
  String get manageEquipment => 'Spravovat vybavení';

  @override
  String get noneOption => 'Žádná';

  @override
  String get roundsTitle => 'Kola';

  @override
  String get outdoorGroup => 'Venku';

  @override
  String get indoorGroup => 'V hale';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString šípů · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total šípů · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 zón';

  @override
  String get roundScoringX => 'kruh X';

  @override
  String get roundScoringSixRing => '6 kruhů, X';

  @override
  String get roundScoringField => '6–1, bez X';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => 'vnitřní 10 = 10, vnější zlato 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Mezinárodní venkovní 720: kvalifikační kolo klasických luků na dlouhou vzdálenost.';

  @override
  String get roundFormatWa720Compound =>
      'Venkovní 720 pro compound s bodováním 10–5 na 80cm terči s šesti kruhy.';

  @override
  String get roundFormatWa720Barebow =>
      'Venkovní 720 pro barebow: desetizónové bodování na 122 cm z 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Halová runda na 18 m na svislých terčích se třemi spoty; každý spot se boduje 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'Halová runda pro compound: vnitřní desítka se počítá za 10, zbytek zlata za 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Kvalifikace Kings of Archery pro klasický luk: celá žlutá se počítá za 10, dva vnitřní kruhy se počítají jako X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Kvalifikace Kings of Archery pro barebow podle pravidel klasického luku.';

  @override
  String get roundFormatKoa30Compound =>
      'Kvalifikace Kings of Archery pro compound: X a kruh 10 se počítají za 10, vnější zlato za 9.';

  @override
  String get freePractice => 'Volný trénink';

  @override
  String get freePracticeHint =>
      'Libovolný terč i vzdálenost — série libovolné délky';

  @override
  String get blankBale => 'Prázdný bale';

  @override
  String get blankBaleHint =>
      'Ladění bez kruhů — označte zásahy a sledujte skupinu';

  @override
  String get baleDiameterLabel => 'Bale';

  @override
  String get nextEnd => 'Další série';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Volný trénink · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Tréninkové série před bodováním';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString šípů / tréninková série';
  }

  @override
  String get arrowsPerEndLabel => 'Šípů na sérii';

  @override
  String get lineBreakerTitle => 'Bodování při dotyku linky';

  @override
  String get lineBreakerDescription =>
      'Pravidla WA: shaft dotýkající se linky dostává vyšší hodnotu. Vypnuto: boduje se přísně podle hrotu šípu.';

  @override
  String get xRingTitle => 'Prstenec X (vnitřní desítka)';

  @override
  String get xRingDescription =>
      'Počítá šípy ve vnitřní desítce jako X. Ve výchozím stavu odpovídá terči: World Archery tiskne prstenec X jen na terčích 122/80 cm.';

  @override
  String get autoBeginTitle => 'Automatický start hodnocení';

  @override
  String get autoBeginDescription =>
      'Po nastavených tréninkových konci se otázka o výměně terčů sama objeví a zahájí kolo';

  @override
  String get start => 'Start';

  @override
  String get distanceLabel => 'Vzdálenost';

  @override
  String get faceLabel => 'Terč';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Tréninková série $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tréninková série $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — trénink';
  }

  @override
  String get notScored => 'nebodováno';

  @override
  String get practiceNote =>
      'Tréninkové šípy se zaznamenávají, ale nikdy se nepočítají do skóre kola.';

  @override
  String get beginScoring => 'Začít bodovat';

  @override
  String get keepPracticing => 'Pokračovat v tréninku';

  @override
  String get facesChangedTitle => 'Terče vyměněny po tréninku?';

  @override
  String get facesChangedBody =>
      'Tréninkové šípy zanechávají díry. Pokud byly terče vyměněny, tréninkové díry se zapomenou; pokud ne, počítají se jako známé díry pro bodování z fotky.';

  @override
  String get sameFaces => 'Stejné terče';

  @override
  String get changed => 'Vyměněny';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Série $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Přidat fotku série';

  @override
  String get photoAttachedTooltip =>
      'Fotka série (klepněte pro zobrazení nebo nový snímek)';

  @override
  String get photoReplacedNote => 'Foto nahrazeno — skóre série zůstává';

  @override
  String get cameraPermissionMessage =>
      'Fotografování konců vyžaduje přístup k fotoaparátu — povolte ho v Nastavení a vraťte se, nebo zrušte a vyberte fotku z galerie';

  @override
  String get captureInAppUnavailable =>
      'Vestavěný fotoaparát není dostupný — používá se systémový';

  @override
  String get switchToPad => 'Přepnout na číselnou klávesnici';

  @override
  String get switchToTarget => 'Přepnout na terč';

  @override
  String get captureFailedPlain =>
      'Tu fotku nešlo použít — nebylo nic uloženo.';

  @override
  String captureFailedHeic(String error) {
    return 'Tu fotku nelze použít: nepodporovaný formát — platforma ji nedokázala převést na JPEG (HEIC, které toto zařízení nedekóduje?). ($error)';
  }

  @override
  String get viewPhoto => 'Zobrazit fotku';

  @override
  String get scoreOnPhoto => 'Bodovat na této fotce';

  @override
  String get retakePhoto => 'Vyfotit znovu foťákem';

  @override
  String get takePhoto => 'Vyfotit';

  @override
  String get chooseFromGallery => 'Vybrat z galerie';

  @override
  String get noRunRecords =>
      'Pro tuto fotku nejsou zaznamenaná žádná data rozpoznávání';

  @override
  String get recognitionRuns => 'Průběhy rozpoznávání';

  @override
  String get shareRunRecords => 'Sdílet data rozpoznávání';

  @override
  String get close => 'Zavřít';

  @override
  String get newPaperFromNextEnd => 'Nový terč od příští série';

  @override
  String get newPaperDialogTitle => 'Nový terč od příští série?';

  @override
  String get newPaperDialogBody =>
      'Sledování děr se vynuluje: šípy na novém terči už neodpovídají dříve vystřeleným dírám. Šípy už v probíhající sérii zůstávají na starém terči.';

  @override
  String get markNewPaper => 'Označit nový terč';

  @override
  String get endSession => 'Ukončit relaci';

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
  String get sessionActionsTooltip => 'Možnosti relace';

  @override
  String get undoLastArrow => 'Zrušit poslední šíp';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Minutý kvůli dvojitému spotu: byl $notation, počítá se M';
  }

  @override
  String wasLabel(String notation) {
    return 'byl $notation';
  }

  @override
  String get statTotal => 'Celkem';

  @override
  String get statAvg => 'Prům.';

  @override
  String get statSpread => 'Rozptyl';

  @override
  String statSpreadCm(String value) {
    return 'rozptyl $value cm';
  }

  @override
  String get noEndsYet => 'Zatím žádné série';

  @override
  String get roundComplete => 'Kolo dokončeno';

  @override
  String avgGroupSpread(String value) {
    return 'prům. rozptyl skupiny $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 's $name';
  }

  @override
  String get arrowValues => 'Hodnoty šípů';

  @override
  String get restartRound => 'Kolo znovu';

  @override
  String get newPersonalBest => 'Nový osobní rekord';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Osobní rekord $totalString';
  }

  @override
  String get tiesAheadOnCountback => 'Shoda s rekordem — vpředu v rozhodování';

  @override
  String get tiesBehindOnCountback => 'Shoda s rekordem — vzadu v rozhodování';

  @override
  String get tiesEqualByCountback => 'Shoda s rekordem — rovně v rozhodování';

  @override
  String get autoCalibrationUnavailable =>
      'Automatická kalibrace není k dispozici';

  @override
  String get autoCalibrationFailed => 'Automatická kalibrace selhala';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — klepněte na čtyři krajní body kruhu';
  }

  @override
  String get calibrationInvalidPoints =>
      'Tyto body nedefinují terč — klepněte znovu na čtyři krajní body kruhu';

  @override
  String get recalibrate => 'překalibrovat';

  @override
  String get looksLikeSpotFace => 'Vypadá to na terč 3-spot';

  @override
  String get scoreWithoutPhoto => 'Skórujte bez fotky';

  @override
  String get ringsDontMatch => 'Kruhy neodpovídají tomuto terči';

  @override
  String get selectionQuestion => 'Který cíl? Klepněte na správný';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Vybrat terč $numberString';
  }

  @override
  String get recognizing => 'Rozpoznávání…';

  @override
  String get recognitionFailed =>
      'Rozpoznávání selhalo — klepněte pro bodování';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'chybí $countString šípů — klepněte, kam šly',
      few: 'chybí $countString šípy — klepněte, kam šly',
      one: 'chybí $countString šíp — klepněte, kam šel',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibruje se…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Klepněte na $edge okraj vnějšího kruhu ($indexString z $totalString)';
  }

  @override
  String get edgeTop => 'horní';

  @override
  String get edgeRight => 'pravý';

  @override
  String get edgeBottom => 'dolní';

  @override
  String get edgeLeft => 'levý';

  @override
  String get dataSectionTitle => 'Data';

  @override
  String get exportDataTitle => 'Exportovat data';

  @override
  String get exportDataDescription =>
      'Jeden archiv se všemi relacemi, fotkami a daty rozpoznávání, uložený přes sdílení. Nastavení aplikace nejsou zahrnuta.';

  @override
  String get importDataTitle => 'Importovat data';

  @override
  String get importDataDescription =>
      'Obnoví export a nahradí všechno uložené na tomto zařízení. Nastavení aplikace zůstávají nedotčená.';

  @override
  String get importConfirmTitle => 'Nahradit všechna data?';

  @override
  String get importConfirmBody =>
      'Záloha nahradí každou relaci, fotku a profil vybavení na tomto zařízení. Nelze to vrátit.';

  @override
  String get importConfirmAction => 'Nahradit';

  @override
  String get importSuccess => 'Záloha obnovena';

  @override
  String exportFailed(String error) {
    return 'Export se nezdařil: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import se nezdařil: $error';
  }

  @override
  String get importNotBackup => 'Ten soubor není záloha Upshot';

  @override
  String get importNewerSchema =>
      'Záloha je z novější verze aplikace — nejdřív aplikaci aktualizujte';

  @override
  String get importCorrupt => 'Záloha je poškozená';

  @override
  String get importSessionActive => 'Před importem ukončete probíhající relaci';

  @override
  String get adminTitle => 'Správa';

  @override
  String get adminDescription =>
      'Nástroje operátora služby: registrační kódy, čekající žádosti, povyšování zařízení';

  @override
  String adminPendingCount(Object count) {
    return '$count žádostí o registraci čeká';
  }

  @override
  String get adminConnectionTitle => 'Připojení ke službě';

  @override
  String get adminEndpointLabel => 'Koncový bod služby';

  @override
  String get adminTokenLabel => 'Token správce';

  @override
  String get adminSecretLabel => 'Tajemství povýšení';

  @override
  String get adminSecretHint =>
      'Z povýšení tohoto zařízení — jeho podpis a toto tajemství otevřou správcovskou sekci';

  @override
  String get adminCheckConnection => 'Ověřit připojení';

  @override
  String adminServiceVersion(String version) {
    return 'Verze služby: $version';
  }

  @override
  String get adminNotConfigured =>
      'Nejprve nastavte endpoint a přihlašovací údaj správce — token nebo tajemství povýšení tohoto zařízení';

  @override
  String get adminBadEndpoint => 'Koncový bod není platná adresa URL';

  @override
  String get endpointInsecure =>
      'Koncový bod musí používat https — prosté http jen pro localhost';

  @override
  String get adminCodesTitle => 'Registrační kódy';

  @override
  String get adminMintCodes => 'Vygenerovat kódy';

  @override
  String adminCodeExpires(String date) {
    return 'Platný do $date';
  }

  @override
  String get adminCopyCode => 'Zkopírovat kód';

  @override
  String get adminCodeCopied => 'Kód zkopírován';

  @override
  String get adminPendingTitle => 'Čekající žádosti';

  @override
  String get adminPendingEmpty =>
      'Žádné čekající žádosti. Obnovte a ověřte znovu.';

  @override
  String adminPendingSince(String date) {
    return 'Podáno $date';
  }

  @override
  String get adminRefresh => 'Obnovit';

  @override
  String get adminApprove => 'Schválit';

  @override
  String get adminReject => 'Zamítnout';

  @override
  String get adminPromoteTitle => 'Povýšit zařízení';

  @override
  String get adminPromoteDescription =>
      'Dat registrovanému zařízení práva správce podle jeho id zařízení';

  @override
  String get adminPromoteDeviceIdLabel => 'Id zařízení';

  @override
  String get adminPromoteAction => 'Povýšit';

  @override
  String adminPromoted(String adminId) {
    return 'Povýšeno; id správce $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Tajemství povýšení';

  @override
  String get adminPromotedSecretBody =>
      'Předejte vlastníkovi povýšeného zařízení: patří do pole Tajemství povýšení na jeho obrazovce správce a zobrazí se právě jednou.';

  @override
  String get adminPromotedSecretCopy => 'Zkopírovat tajemství';

  @override
  String get adminSecretCopied => 'Tajemství zkopírováno';

  @override
  String adminActionFailed(String error) {
    return 'Akce se nezdařila: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Sdílet data rozpoznávání';

  @override
  String get recognitionDataToggleDescription =>
      'Volitelné — obrazovka souhlasu ukáže přesně, co by bylo odesláno';

  @override
  String get consentPolicyLink => 'Úplné zásady soukromí';

  @override
  String get consentEnable => 'Povolit';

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
  String get aboutAuthorsTitle => 'Autoři';

  @override
  String get aboutAcknowledgement => 'Za podpory Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licence';

  @override
  String get aboutSupportTitle => 'Podpořte projekt';

  @override
  String get enrollmentTitle => 'Registrace';

  @override
  String get enrollmentDescription =>
      'Zaregistrovat toto zařízení do programu dat rozpoznávání';

  @override
  String get enrollmentAppTokenLabel => 'Token aplikace';

  @override
  String get enrollmentStatusTitle => 'Stav';

  @override
  String get enrollmentUnknown => 'Zatím neregistrováno';

  @override
  String get enrollmentEnrolled =>
      'Zaregistrováno — toto zařízení může přispívat';

  @override
  String get enrollmentPending => 'Čeká na schválení — rozhoduje provozovatel';

  @override
  String get enrollmentRejected =>
      'Zamítnuto — požádejte znovu nebo použijte kód';

  @override
  String get enrollmentExpired => 'Žádost vypršela — zkuste to znovu';

  @override
  String get enrollmentDead =>
      'Tato identita byla ve službě smazána. Mazání je trvalé: čerstvý začátek je jediná cesta zpět.';

  @override
  String get enrollmentStartFresh => 'Začít znovu';

  @override
  String get enrollmentCodeLabel => 'Registrační kód';

  @override
  String get enrollmentEnroll => 'Zaregistrovat';

  @override
  String get enrollmentScan => 'Naskenovat kód';

  @override
  String get enrollmentRequest => 'Vyžádat přístup';

  @override
  String get enrollmentCheck => 'Zkontrolovat stav';

  @override
  String get enrollmentContact => 'Kontaktovat provozovatele';

  @override
  String get enrollmentPendingHint =>
      'Žádosti se kontrolují ručně. Osobní údaje se neshromažďují a nejsou potřeba — provozovatel vidí jen výše uvedené ID zařízení.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Nejprve nastavte endpoint (obrazovka správy)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Nejprve zadejte token aplikace';

  @override
  String get enrollmentCodeRequired => 'Nejprve zadejte registrační kód';

  @override
  String get qrScanTitle => 'Naskenovat registrační kód';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Připojit k $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Tento registrační kód pochází z $host. Záznamy běhů a fotky, které přispějete, se tam pošlou.';
  }

  @override
  String get enrollmentConfirmAction => 'Připojit';

  @override
  String get enrollmentQrUnsupported =>
      'Tento kód QR vyžaduje novější verzi aplikace.';

  @override
  String get enrollmentAppTokenRefused =>
      'Služba odmítla token této aplikace. Pokud jste ho zadali ručně, zkontrolujte ho; jinak je tato verze aplikace příliš stará — aktualizujte ji.';

  @override
  String get dismissProposal => 'Odmítnout tento návrh';

  @override
  String proposalSemantics(String value) {
    return 'Návrh šípu, hodnota $value — klepnutím potvrdíte';
  }

  @override
  String promotableSemantics(String value) {
    return 'Známý otvor, hodnota $value — klepnutím ho započítáte do této série';
  }

  @override
  String get enrollmentDeleteData => 'Smazat vaše data ze služby';

  @override
  String get enrollmentDeleteDataDescription =>
      'Každý nahraný záznam běhu a fotka ze služby nadobro zmizí; na tomto telefonu se nic nedotkne';

  @override
  String get enrollmentDeleteConfirmTitle => 'Smazat vše?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Všechny záznamy běhů a fotky, které toto zařízení nahrálo, se ze služby trvale smažou. Toto se netýká ničeho uloženého v tomto telefonu.';

  @override
  String get enrollmentDeleteConfirmAction => 'Smazat';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Ze služby smazáno objektů: $countString';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Klepněte na $edge okraj vnějšího kruhu $spot ($index z $total)';
  }

  @override
  String get sheetSpotTop => 'horního terče';

  @override
  String get sheetSpotMiddle => 'prostředního terče';

  @override
  String get sheetSpotBottom => 'dolního terče';

  @override
  String get sheetSpotBottomLeft => 'dolního levého terče';

  @override
  String get sheetSpotBottomRight => 'dolního pravého terče';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString terčů rozmístěných podle rozvržení listu',
      many: '$countString terčů rozmístěných podle rozvržení listu',
      few: '$countString terče rozmístěné podle rozvržení listu',
      one: '$countString terč rozmístěný podle rozvržení listu',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Detekce zásahů';

  @override
  String get sessionReflectionTitle => 'Reflexe relace';

  @override
  String get sessionReflectionAddButton => 'Přidat reflexi';

  @override
  String get sessionReflectionEditButton => 'Upravit reflexi';

  @override
  String get sessionReflectionViewButton => 'Zobrazit reflexi';

  @override
  String get sessionReflectionOptionalNote =>
      'Všechna textová pole jsou nepovinná.';

  @override
  String get reflectionFeelingTitle => 'Jak jste se dnes cítili?';

  @override
  String get reflectionFeelingGreat => 'Skvěle';

  @override
  String get reflectionFeelingGood => 'Dobře';

  @override
  String get reflectionFeelingOkay => 'Ujde to';

  @override
  String get reflectionFeelingBad => 'Špatně';

  @override
  String get reflectionFitnessTitle => 'Jaká byla vaše kondice / energie?';

  @override
  String get reflectionFitnessHigh => 'Vysoká';

  @override
  String get reflectionFitnessGood => 'Dobrá';

  @override
  String get reflectionFitnessLow => 'Nízká';

  @override
  String get reflectionFitnessExhausted => 'Vyčerpání';

  @override
  String get reflectionFocusTitle => 'Na co jste se dnes hlavně soustředili?';

  @override
  String get reflectionFocusTechnique => 'Technika';

  @override
  String get reflectionFocusConsistency => 'Konzistence';

  @override
  String get reflectionFocusMental => 'Duševní soustředění';

  @override
  String get reflectionFocusScoring => 'Bodování / výkon';

  @override
  String get reflectionFocusPhysical => 'Fyzický trénink';

  @override
  String get reflectionFocusOther => 'Jiné';

  @override
  String get reflectionFocusDetailsLabel => 'Podrobnosti zaměření';

  @override
  String get reflectionProgressTitle => 'Udělali jste pokrok?';

  @override
  String get reflectionProgressYes => 'Ano';

  @override
  String get reflectionProgressSome => 'Částečně';

  @override
  String get reflectionProgressNo => 'Ne';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Pokrok: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Co se povedlo?';

  @override
  String get reflectionImprovedTitle => 'Co by šlo zlepšit?';

  @override
  String get reflectionNotesTitle => 'Poznámky';

  @override
  String get saveReflection => 'Uložit reflexi';

  @override
  String get sessionReflectionLoadFailed => 'Reflexi se nepodařilo načíst.';

  @override
  String get sessionReflectionSaveFailed => 'Reflexi se nepodařilo uložit.';

  @override
  String get retry => 'Zkusit znovu';
}
