// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Irish (`ga`).
class AppLocalizationsGa extends AppLocalizations {
  AppLocalizationsGa([String locale = 'ga']) : super(locale);

  @override
  String get settingsTitle => 'Socruithe';

  @override
  String get aboutTitle => 'Maidir';

  @override
  String get versionTitle => 'Leagan';

  @override
  String get sourceCodeTitle => 'Cód foinse';

  @override
  String get engineDescription =>
      'Hibrid (réamhshocraithe): ritheann sé Peak agus IS le chéile agus cumascann sé tionchair dhúblacha, ag neartú comhaontaithe. Peak: meaitseáil teimpléid diosca. Holes: OpenCV nuair atá an leabharlann dhúchasach ar fáil, an t-inneall Dart íon in áiteanna eile.';

  @override
  String get engineAiLabel => 'IS';

  @override
  String get engineAiDescription =>
      'IS: an t-inneall néarach dlúth a mhúin AnyUp — turgnamhach. Oilte ar aghaidheanna sintéiseacha; ar fhíorghrianghraif tá sé taobh thiar den inneall reatha sa mheastóireacht seachfhreastalaí reatha, mar sin ní mór gach moladh a dheimhniú.';

  @override
  String get photoHelpTitle => 'Cabhair scórála grianghraf';

  @override
  String get photoHelpIntro =>
      'Tá scóráil ghrianghraf roghnach. Oibríonn scóráil láimhe ar an mbealach céanna le grianghraf nó gan é.';

  @override
  String get photoHelpAlignmentTitle => 'Ailíniú aghaidhe';

  @override
  String get photoHelpAlignmentBody =>
      'Aimsíonn sé fáinní na sprice sa ghrianghraf ionas go bhfreagraíonn do thapanna agus na tionchair a aimsítear don scór ceart. Mura bhfuil an t-ailíniú uathoibríoch muiníneach go leor, tapáil na ceithre fhoirceann de na fáinní tú féin. Is féidir leat athchalabrú am ar bith.';

  @override
  String get photoHelpImpactTitle => 'Brath tionchair';

  @override
  String get photoHelpImpactBody =>
      'Molann sé poill saighead sa ghrianghraf ailínithe. Deimhníonn tú, bogann tú nó diúltaíonn tú gach moladh; ní scóráiltear tada gan do dheimhniú. Má theipeann ar an mbrath, lean ort ag scóráil de láimh.';

  @override
  String get photoHelpManualTitle => 'Cosáin láimhe';

  @override
  String get photoHelpManualBody =>
      'Is cosáin tacaithe iad scóráil láimhe, calabrú láimhe agus ceartú moltaí, ní stáit earráide.';

  @override
  String get photoHelpTechnicalTitle => 'Innill agus modhanna ailínithe';

  @override
  String get helpTooltip => 'Cabhair';

  @override
  String get unitsTitle => 'Aonaid';

  @override
  String get unitsImperial => 'Impiriúla';

  @override
  String get unitsMetric => 'Méadracha';

  @override
  String get unitsDescription =>
      'Conas a thaispeántar na beanna (trealamh: fórsa, fad tarraingthe, …). Ní athraíonn na luachanna sábháilte riamh nuair a athraíonn tú.';

  @override
  String get themeTitle => 'Téama';

  @override
  String get themeSystem => 'Córas';

  @override
  String get themeLight => 'Geal';

  @override
  String get themeDark => 'Dorcha';

  @override
  String get themeDescription =>
      'Cuma na haipe: geal, dorcha, nó socraithe ag an gcóras.';

  @override
  String get lensSizeTitle => 'Gloine mhéadaithe';

  @override
  String get lensSizeSmall => 'Beag';

  @override
  String get lensSizeMedium => 'Measartha';

  @override
  String get lensSizeLarge => 'Mór';

  @override
  String get lensSizeExtraLarge => 'An-mhór';

  @override
  String get lensSizeDescription =>
      'Cé chomh mór is atá ciorcal na gloine méadaithe nuair a chuirtear saigheada le brú fada.';

  @override
  String get lensReadoutTitle => 'Réamhamharc an scóir';

  @override
  String get lensReadoutDescription =>
      'Le linn saigheada a chur leis an ngloine mhéadaithe, taispeáin an scór a dhéanfaidh an scaoileadh.';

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
  String get languageTitle => 'Teanga';

  @override
  String get languageLabel => 'Teanga';

  @override
  String get languageSystemDefault => 'Réamhshocrú an chórais';

  @override
  String get recordRecognitionTitle => 'Taifead sonraí aithinte';

  @override
  String get recordRecognitionDescription =>
      'Sábhálann sé gach rith aithinte — na moltaí agus do cheartúcháin — mar chomhpháirt JSON áitiúil in aice leis an ngrianghraf, chun an aithint a fheabhsú. Ní uaslódáiltear riamh; onnmhairiú ón amharcóir grianghraf. As de réir réamhshocraithe.';

  @override
  String get recognitionDataSectionTitle => 'Sonraí aitheantais';

  @override
  String get settingsTooltip => 'Socruithe';

  @override
  String get newSessionTitle => 'Seisiún nua';

  @override
  String get newSessionSubtitle => 'Babhtaí agus cleachtadh saor';

  @override
  String get equipmentTitle => 'Trealamh';

  @override
  String get equipmentEmpty => 'Níl aon rud socraithe fós';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString próifíl',
      many: '$countString bpróifíl',
      few: '$countString bpróifíl',
      two: '$countString phróifíl',
      one: '$countString phróifíl',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Staitisticí';

  @override
  String get statsEmpty => 'Níl aon seisiún scóráilte';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString seisiún',
      many: '$countString seisiún',
      few: '$countString seisiún',
      two: '$countString sheisiún',
      one: '$countString sheisiún',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Stair';

  @override
  String get noSessions => 'Níl aon seisiún fós';

  @override
  String get emptyHistorySubtitle =>
      'Beidh do bhabhtaí scóráilte agus do logaí traenála le feiceáil anseo';

  @override
  String get lastSessionJustNow => 'seisiún deireanach díreach anois';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'seisiún deireanach $timeAgo ó shin';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count nóim';
  }

  @override
  String timeAgoHours(int count) {
    return '$count u';
  }

  @override
  String timeAgoDays(int count) {
    return '$count l';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count scht';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count m';
  }

  @override
  String timeAgoYears(int count) {
    return '$count bl';
  }

  @override
  String get firstRunHint =>
      'Tosaigh anseo: roghnaigh babhta, nó cleachtadh saor chun bheith ag lámhach.';

  @override
  String get firstRunHintTitle => 'Tosaigh do chéad seisiún';

  @override
  String get firstRunHintAction => 'Tosaigh seisiún';

  @override
  String get deleteSession => 'Scrios an seisiún';

  @override
  String get groupingStats => 'Staitisticí grúpála';

  @override
  String get delete => 'Scrios';

  @override
  String get historyResume => 'lean ar aghaidh';

  @override
  String get historyIncomplete => 'Neamhiomlán';

  @override
  String get historyPracticeOnly => 'Cleachtadh amháin';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString saighead';
  }

  @override
  String get deleteDialogTitle => 'Scrios an seisiún?';

  @override
  String deleteDialogBody(String title) {
    return 'Bainfear \"$title\" go buan, grianghraif san áireamh.';
  }

  @override
  String get deleteEquipmentTitle => 'An trealamh a scriosadh?';

  @override
  String deleteEquipmentBody(String name) {
    return 'Bainfear \"$name\" go buan.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString seisiún',
      many: '$countString seisiún',
      few: '$countString seisiún',
      two: '$countString sheisiún',
      one: '$countString sheisiún',
    );
    return 'Úsáideadh \"$name\" i $_temp0. Coinneoidh na seisiúin sin a scóirí agus a ndátaí, agus taispeánfar iad gan lipéad trealamh.';
  }

  @override
  String get cancel => 'Cealaigh';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString pt';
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
    return 'meán $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString saighead';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'le $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Grúpáil — an seisiún ar fad';

  @override
  String get needPositions =>
      'Níos lú ná dhá shaighead suite. Scóraigh tríd an sprioc a thapáil (nó ar ghrianghraf an deiridh) chun suíomhanna a bhailiú.';

  @override
  String get medianRadius => 'Ga meánach';

  @override
  String get meanRadius => 'Ga meán';

  @override
  String get extremeSpread => 'Leathnú uasta';

  @override
  String get groupCenter => 'Lár an ghrúpa';

  @override
  String offsetRight(String value) {
    return '$value cm ar dheis';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm ar chlé';
  }

  @override
  String offsetLow(String value) {
    return '$value cm íochtair';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm uachtair';
  }

  @override
  String get onCenter => 'ar an lár';

  @override
  String get replaySession => 'Atsheinm an tseisiúin';

  @override
  String get faceViewPoints => 'Buillí';

  @override
  String get faceViewGrouping => 'Grúpáil';

  @override
  String get faceViewDensity => 'Dlús';

  @override
  String get densitySemantics =>
      'Dlús buillí de réir sprioce: dá doimhne an t-ór, is ea is mó saighead a thitínn ann';

  @override
  String get densityModeOverall => 'Fhoriomlán';

  @override
  String get densityModePerSpot => 'De réir sprioce';

  @override
  String get impactPatterns => 'Patrúin bhuillí';

  @override
  String get impactGroupByFaceDistance => 'Sprioc agus fad';

  @override
  String get impactGroupByFace => 'Sprioc';

  @override
  String spotCountLabel(int count) {
    return '$count-sprioc';
  }

  @override
  String get untaggedEquipment => 'Gan trealamh';

  @override
  String get impactFirstHalf => 'An chéad leath';

  @override
  String get impactSecondHalf => 'An dara leath';

  @override
  String get noEquipment => 'Gan trealamh';

  @override
  String get perEnd => 'In aghaidh an deiridh';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Deireadh $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'meánach $median cm · leathnú $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Saighead $shownString as $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'meánach $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Spóta $indexString';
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
      'Grúpáil mheánach in aghaidh an deiridh. Tapáil chun léim go deireadh.';

  @override
  String get pause => 'Stad';

  @override
  String get play => 'Seinn';

  @override
  String get replayPosition => 'Suíomh athsheinm';

  @override
  String get targetFaceSemantics =>
      'Sprioc. Tapáil áit a bhuail an tsaoighead chun í a scóráil.';

  @override
  String get statsNoSessions => 'Níl aon seisiún scóráilte fós';

  @override
  String get statSessions => 'Seisiúin';

  @override
  String get statArrows => 'Saighde';

  @override
  String get statAvgArrow => 'Meán / saighead';

  @override
  String get avgByDistance => 'Meán in aghaidh na saighead de réir fad';

  @override
  String avgPerArrow(String value) {
    return 'meán $value in aghaidh na saighead';
  }

  @override
  String get recognitionAccuracy => 'Cruinneas na haithinte';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% coinnithe';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString coinnithe · $correctedString ceartaithe';
  }

  @override
  String get noArrowsYet => 'níl aon saighead fós';

  @override
  String get addEquipment => 'Cuir trealamh leis';

  @override
  String get editEquipment => 'Cuir trealamh in eagar';

  @override
  String get showArchived => 'Taispeáin cinn chartlannaithe';

  @override
  String get noSpecs => 'Níl aon shonrú fós';

  @override
  String archivedName(String name) {
    return '$name (cartlannaithe)';
  }

  @override
  String copyName(String name) {
    return '$name (cóip)';
  }

  @override
  String get edit => 'Cuir in eagar';

  @override
  String get duplicate => 'Dúblaigh';

  @override
  String get unarchive => 'Bain as an chartlann';

  @override
  String get archive => 'Cuir sa chartlann';

  @override
  String get save => 'Sábháil';

  @override
  String get fieldName => 'Ainm';

  @override
  String get fieldType => 'Cineál';

  @override
  String get equipmentTypeRecurve => 'Droimfillte';

  @override
  String get equipmentTypeCompound => 'Comhdhéanta';

  @override
  String get equipmentTypeBarebow => 'Cosnochta';

  @override
  String get equipmentTypeTraditional => 'Traidisiúnta';

  @override
  String get equipmentTypeLongbow => 'Bogha fada';

  @override
  String get equipmentTypeHistorical => 'Stairiúil';

  @override
  String get equipmentTypeHorsebow => 'Bogha capaill Mongólach';

  @override
  String get equipmentTypeOther => 'Eile';

  @override
  String get sectionBow => 'Bogha';

  @override
  String get sectionAccessories => 'Breiseáin';

  @override
  String get sectionSightMarks => 'Marcanna radhairc';

  @override
  String get sectionArrows => 'Saighde';

  @override
  String get sectionNotes => 'Nótaí';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Géaga';

  @override
  String get fieldBow => 'Bogha';

  @override
  String get fieldCamType => 'Cineál cam';

  @override
  String get fieldLetOff => 'Ligean-scaoilte';

  @override
  String get fieldConstruction => 'Tógáil';

  @override
  String get fieldMaterial => 'Ábhar';

  @override
  String get fieldDrawWeight => 'Fórsa tarraingthe';

  @override
  String get fieldDrawLength => 'Fad tarraingthe';

  @override
  String get fieldBraceHeight => 'Airde an bhráis';

  @override
  String get fieldTiller => 'Tiller';

  @override
  String get fieldStringMaterial => 'Ábhar an téad';

  @override
  String get fieldStringStrands => 'Snáithíní an téad';

  @override
  String get fieldNockingPoint => 'Pointe ineachta';

  @override
  String get fieldSight => 'Radharc';

  @override
  String get fieldStabilizers => 'Cobhsóirí';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Suíomh na saighead';

  @override
  String get fieldScope => 'Scóip';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Cúnamh scaoile';

  @override
  String get fieldShaft => 'Colún';

  @override
  String get fieldSpine => 'Dolúbthacht (spine)';

  @override
  String get fieldCutLength => 'Fad gearrtha';

  @override
  String get fieldPointType => 'Cineál binn';

  @override
  String get fieldPointWeight => 'Meáchan binn';

  @override
  String get fieldFletching => 'Eitilt';

  @override
  String get fieldNocks => 'Neocaí';

  @override
  String get fieldNotes => 'Nótaí tuneála / socraithe';

  @override
  String get fieldDistanceM => 'Fad (m)';

  @override
  String get fieldElevation => 'Airde';

  @override
  String get fieldWindage => 'Díon';

  @override
  String get fieldNote => 'Nóta';

  @override
  String get removeSightMark => 'Bain marc radhairc';

  @override
  String get addSightMark => 'Cuir marc radhairc leis';

  @override
  String get handednessRight => 'Deaslámhach';

  @override
  String get handednessLeft => 'Ciotóg';

  @override
  String get equipmentNameRequired => 'Cuir isteach ainm';

  @override
  String get validationNumber => 'Cuir isteach uimhir';

  @override
  String get validationWholeNumber => 'Cuir isteach slánuimhir';

  @override
  String get validationPositive => 'Caithfidh sé a bheith níos mó ná 0';

  @override
  String get validationLetOffRange => 'Cuir isteach luach idir 0 agus 100';

  @override
  String get validationSightMarkDistance => 'Cuir isteach an fad';

  @override
  String get validationSightMarkElevation => 'Cuir isteach an airde';

  @override
  String get sightMarkScaleHint => 'Léamh scála';

  @override
  String get manageEquipment => 'Bainistigh trealamh';

  @override
  String get noneOption => 'Neamhní';

  @override
  String get roundsTitle => 'Babhtaí';

  @override
  String get outdoorGroup => 'Lasmuigh';

  @override
  String get indoorGroup => 'Istigh';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString saighead · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total saighead · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 gcrios';

  @override
  String get roundScoringX => 'fáinne X';

  @override
  String get roundScoringSixRing => '6 fháinne, X';

  @override
  String get roundScoringField => '6–1, gan X';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => '10 inmheánach = 10, ór seachtrach 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'An 720 faoin aer idirnáisiúnta: babhta cáilíochta an bhogha dhroimfillte thar achar fada.';

  @override
  String get roundFormatWa720Compound =>
      'An 720 faoin aer comhdhéanta, le scóráil 10–5 ar an aghaidh 80 cm sé fháinne.';

  @override
  String get roundFormatWa720Barebow =>
      'An 720 faoin aer cosnochta: scóráil deich gcrios ar 122 cm ag 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'An babhta 18 m faoi dhíon ar aghaidheanna ingearacha trí-spot; scórálann gach spot 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'An babhta 18 m faoi dhíon comhdhéanta: an 10 inmheánach is fiú 10, an chuid eile den ór 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Cáiliú Kings of Archery don bhogha dhroimfillte: an buí go léir is fiú 10, agus an dá fháinne inmheánacha ag comhaireamh mar X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Cáiliú Kings of Archery don bhogha chosnochta, ag baint úsáide as rialacha an bhogha dhroimfillte.';

  @override
  String get roundFormatKoa30Compound =>
      'Cáiliú Kings of Archery don bhogha chomhdhéanta: X agus fáinne an 10 is fiú 10, an t-ór seachtrach 9.';

  @override
  String get freePractice => 'Cleachtadh saor';

  @override
  String get freePracticeHint => 'Aon aghaidh, aon fad — deireadh ar bheothaí';

  @override
  String get blankBale => 'Bála bán';

  @override
  String get blankBaleHint =>
      'Tiúnadh gan fháinní — tapáil na himirce, léigh an grúpa';

  @override
  String get baleDiameterLabel => 'Bála';

  @override
  String get nextEnd => 'An chéad deireadh eile';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Cleachtadh saor · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Deirí cleachtaidh roimh an scóráil';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString saighead / deireadh cleachtaidh';
  }

  @override
  String get arrowsPerEndLabel => 'Saighead in aghaidh an deiridh';

  @override
  String get lineBreakerTitle => 'Scóráil líne-bhristhe';

  @override
  String get lineBreakerDescription =>
      'Rialacha WA: faigheann slat a bhriseann líne an luach is airde. As, scóráiltear go docht de réir binn na saighead.';

  @override
  String get xRingTitle => 'Fáinne X (deich lár)';

  @override
  String get xRingDescription =>
      'Áiríonn saigheada sa deich lár mar X. Leanann an sprioc de réir réamhshocraithe: ní chlódhann World Archery an fáinne X ach ar spriocanna 122/80 cm.';

  @override
  String get autoBeginTitle => 'Tosaigh an scóráil go huathoibríoch';

  @override
  String get autoBeginDescription =>
      'Tar éis na gcríoch cleachtaidh socraithe, cuirfidh cheist athraithe na spriocanna tús leis an bhfearthuras beagán beag ar a haon';

  @override
  String get start => 'Tosaigh';

  @override
  String get distanceLabel => 'Fad';

  @override
  String get faceLabel => 'Aghaidh';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Deireadh cleachtaidh $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Deireadh cleachtaidh $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — cleachtadh';
  }

  @override
  String get notScored => 'gan scóráil';

  @override
  String get practiceNote =>
      'Taifeadtar saighde cleachtaidh ach ní chuirtear i gcomhaireamh scór an bhabhta riamh iad.';

  @override
  String get beginScoring => 'Tosaigh an scóráil';

  @override
  String get keepPracticing => 'Lean ort ag cleachtadh';

  @override
  String get facesChangedTitle =>
      'Aghaidheanna athraithe tar éis an chleachtaidh?';

  @override
  String get facesChangedBody =>
      'Fágann saighde cleachtaidh toill. Má athraíodh na haghaidheanna, déantar dearmad ar thoill an chleachtaidh; mura n-athraíodh, comhairtear iad mar thoill aitheanta don scóráil grianghraf.';

  @override
  String get sameFaces => 'Na haghaidheanna céanna';

  @override
  String get changed => 'Athraithe';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Deireadh $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Cuir grianghraf an deiridh leis';

  @override
  String get photoAttachedTooltip =>
      'Grianghraf an deiridh (tapáil chun féachaint nó athghlacadh)';

  @override
  String get photoReplacedNote =>
      'Athsholáthraíodh an grianghraf — fanann scór an deiridh';

  @override
  String get cameraPermissionMessage =>
      'Teastaíonn rochtain ar an gceamara chun deireanna a ghrianghrafú — ceadaigh é sna Socruití agus tar ar ais, nó cealaigh agus roghnaigh grianghraf ón ghailearaí';

  @override
  String get captureInAppUnavailable =>
      'Níl an ceamara in-ap ar fáil — úsáidfear ceamara an chórais';

  @override
  String get switchToPad => 'Athraigh go dtí an painéal luachanna';

  @override
  String get switchToTarget => 'Athraigh go dtí an sprioc';

  @override
  String get captureFailedPlain =>
      'Níorbh fhéidir an grianghraf sin a úsáid — níor sábháladh rud ar bith.';

  @override
  String captureFailedHeic(String error) {
    return 'Ní féidir an grianghraf sin a úsáid: formáid gan tacaíocht — níorbh fhéidir leis an ardán é a thiontú go JPEG (HEIC nach féidir leis an ghléas seo a dhíchódú?). ($error)';
  }

  @override
  String get viewPhoto => 'Féach ar an ngrianghraf';

  @override
  String get scoreOnPhoto => 'Scóraigh ar an ngrianghraf seo';

  @override
  String get retakePhoto => 'Athghlac leis an gceamara';

  @override
  String get takePhoto => 'Tóg grianghraf';

  @override
  String get chooseFromGallery => 'Roghnaigh ón ghailearaid';

  @override
  String get noRunRecords =>
      'Níl aon sonraí aithinte taifeadta don ghrianghraf seo';

  @override
  String get recognitionRuns => 'Ritheanna aithinte';

  @override
  String get shareRunRecords => 'Comhroinn sonraí aithinte';

  @override
  String get close => 'Dún';

  @override
  String get newPaperFromNextEnd => 'Páipéar nua ón gcéad deireadh eile';

  @override
  String get newPaperDialogTitle => 'Páipéar nua ón gcéad deireadh eile?';

  @override
  String get newPaperDialogBody =>
      'Athshocraíonn rianú na dtoll: ní mheaitseálann saighde ar an bpáipéar nua le toill a scaoileadh roimhe. Fanann saighde atá sa deireadh reatha ar an seanchaipéar.';

  @override
  String get markNewPaper => 'Marcáil páipéar nua';

  @override
  String get endSession => 'Cuir deireadh leis an seisiún';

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
  String get sessionActionsTooltip => 'Gníomhartha seisiúin';

  @override
  String get undoLastArrow => 'Cealaigh an tsaoighead dheireanach';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Doite de bharr spóta dúbailte: bhí $notation, scórann M';
  }

  @override
  String wasLabel(String notation) {
    return 'bhí $notation';
  }

  @override
  String get statTotal => 'Iomlán';

  @override
  String get statAvg => 'Meán';

  @override
  String get statSpread => 'Leathnú';

  @override
  String statSpreadCm(String value) {
    return 'leathnú $value cm';
  }

  @override
  String get noEndsYet => 'Níl aon deireadh fós';

  @override
  String get roundComplete => 'Babhta críochnaithe';

  @override
  String avgGroupSpread(String value) {
    return 'leathnú meánach an ghrúpa $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'le $name';
  }

  @override
  String get arrowValues => 'Luachanna na saighead';

  @override
  String get restartRound => 'Atosaigh an babhta';

  @override
  String get newPersonalBest => 'Scór pearsanta nua is fearr';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Scór pearsanta is fearr $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Comhionann le do scór is fearr — chun tosaigh ar an athrí';

  @override
  String get tiesBehindOnCountback =>
      'Comhionann le do scór is fearr — thiar ar an athrí';

  @override
  String get tiesEqualByCountback =>
      'Comhionann le do scór is fearr — cothrom ar an athrí';

  @override
  String get autoCalibrationUnavailable => 'Calabrú uathoibríoch gan fáil';

  @override
  String get autoCalibrationFailed => 'Theip ar an gcalabrú uathoibríoch';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — tapáil na ceithre fhoirceann fáinne';
  }

  @override
  String get calibrationInvalidPoints =>
      'Ní aghaidh a shainmhíníonn na pointí sin — tapáil na ceithre fhoirceann fáinne arís';

  @override
  String get recalibrate => 'athchalabraigh';

  @override
  String get looksLikeSpotFace => 'Is cosúil gur sprioc 3-spot í seo';

  @override
  String get scoreWithoutPhoto => 'Scór gan an ghrianghraf';

  @override
  String get ringsDontMatch => 'Ní hionann na fáinní agus an sprioc seo';

  @override
  String get selectionQuestion => 'Cén sprioc? Tapáil an ceann ceart';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Roghnaigh sprioc $numberString';
  }

  @override
  String get recognizing => 'Ag aithint…';

  @override
  String get recognitionFailed => 'Theip ar an aithint — tapáil chun scóráil';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString saighead ar iarraidh — tapáil cá raibh siad',
      many: '$countString saighead ar iarraidh — tapáil cá raibh siad',
      few: '$countString saighead ar iarraidh — tapáil cá raibh siad',
      two: '$countString shaighead ar iarraidh — tapáil cá raibh siad',
      one: '$countString shaighead ar iarraidh — tapáil cá raibh siad',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Ag calabrú…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tapáil imeall $edge an fháinne sheachtrach ($indexString as $totalString)';
  }

  @override
  String get edgeTop => 'uachtair';

  @override
  String get edgeRight => 'deas';

  @override
  String get edgeBottom => 'íochtair';

  @override
  String get edgeLeft => 'clé';

  @override
  String get dataSectionTitle => 'Sonraí';

  @override
  String get exportDataTitle => 'Easpórtáil sonraí';

  @override
  String get exportDataDescription =>
      'Cartlann amháin le gach seisiún, grianghraf agus taifead aithinte, sábháilte trí roinnt. Ní chuirtear socruithe na haipe san áireamh.';

  @override
  String get importDataTitle => 'Iompórtáil sonraí';

  @override
  String get importDataDescription =>
      'Athchuireann sé easpórtáil, ag cuir gach rud atá stóráilte ar an ngléas ina ionad. Ní thuairteáir socruithe na haipe.';

  @override
  String get importConfirmTitle => 'Gach sonraí a athsholáthar?';

  @override
  String get importConfirmBody =>
      'Cuireann an cúltaca gach seisiún, grianghraf agus próifíl trealaimh ar an ngléas ina ionad. Ní féidir é a chealú.';

  @override
  String get importConfirmAction => 'Athsholáthar';

  @override
  String get importSuccess => 'Cúltaca curtha ar ais';

  @override
  String exportFailed(String error) {
    return 'Theip ar an easpórtáil: $error';
  }

  @override
  String importFailed(String error) {
    return 'Theip ar an iompórtáil: $error';
  }

  @override
  String get importNotBackup => 'Ní cúltaca Upshot é an comhad sin';

  @override
  String get importNewerSchema =>
      'Tá an cúltaca ó leagan níos déanaí den aip — nuashonraigh an aip ar dtús';

  @override
  String get importCorrupt => 'Tá an cúltaca lofa';

  @override
  String get importSessionActive =>
      'Cuir deireadh leis an seisiún reatha sula n-iompórtálann tú';

  @override
  String get adminTitle => 'Riarachán';

  @override
  String get adminDescription =>
      'Uirlisí oibreora na seirbhíse: códanna clárúcháin, iarratais ar feitheamh, gléasanna a chun cinn';

  @override
  String adminPendingCount(Object count) {
    return '$count iarratas cláraithe ag fanacht';
  }

  @override
  String get adminConnectionTitle => 'Nasc leis an seirbhís';

  @override
  String get adminEndpointLabel => 'Críochphointe na seirbhíse';

  @override
  String get adminTokenLabel => 'Tógan riarthóra';

  @override
  String get adminSecretLabel => 'Rún na hardaithe';

  @override
  String get adminSecretHint =>
      'Ó ardú an ghléis seo — a shíniú agus an rún seo a osclaíonn an comhéadan riaracháin';

  @override
  String get adminCheckConnection => 'Deimhnigh an nasc';

  @override
  String adminServiceVersion(String version) {
    return 'Leagan na seirbhíse: $version';
  }

  @override
  String get adminNotConfigured =>
      'Socraigh an t-endpoint agus dintiúir riarthóra ar dtús — an tógan nó rún na hardaithe den ghléas seo';

  @override
  String get adminBadEndpoint => 'Ní URL bailí é an críochphointe';

  @override
  String get endpointInsecure =>
      'Ní mór don chríochphointe https a úsáid — http simplí do localhost amháin';

  @override
  String get adminCodesTitle => 'Códanna clárúcháin';

  @override
  String get adminMintCodes => 'Cruthaigh códanna';

  @override
  String adminCodeExpires(String date) {
    return 'Bailí go dtí $date';
  }

  @override
  String get adminCopyCode => 'Cóipeáil an cód';

  @override
  String get adminCodeCopied => 'Cóipeáladh an cód';

  @override
  String get adminPendingTitle => 'Iarratais ar feitheamh';

  @override
  String get adminPendingEmpty =>
      'Níl aon iarratas ar feitheamh. Athnuaigh chun seiceáil arís.';

  @override
  String adminPendingSince(String date) {
    return 'Iarrtha ar $date';
  }

  @override
  String get adminRefresh => 'Athnuaigh';

  @override
  String get adminApprove => 'Faomh';

  @override
  String get adminReject => 'Diúlt';

  @override
  String get adminPromoteTitle => 'Déan riarthóir de ghléas';

  @override
  String get adminPromoteDescription =>
      'Tabhair cearta riarthóra do ghléas cláraithe trí a aitheantas gléis';

  @override
  String get adminPromoteDeviceIdLabel => 'Aitheantas an ghléis';

  @override
  String get adminPromoteAction => 'Déan riarthóir de';

  @override
  String adminPromoted(String adminId) {
    return 'Déanta; aitheantas riarthóra $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Rún na hardaithe';

  @override
  String get adminPromotedSecretBody =>
      'Tabhair don úinéir an ghléis ardaighte é: téann sé isteach i réimse Rún na hardaithe ar a scáileán riaracháin, agus taispeántar uair amháin é.';

  @override
  String get adminPromotedSecretCopy => 'Cóipeáil an rún';

  @override
  String get adminSecretCopied => 'Rún cóipeáilte';

  @override
  String adminActionFailed(String error) {
    return 'Theip ar an ngníomh: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Comhroinn sonraí na haithne';

  @override
  String get recognitionDataToggleDescription =>
      'Roghnach — taispeánann scáileán an chuidithe go díreach a seolfadh';

  @override
  String get consentPolicyLink => 'An polasaí príobháideachta iomlán';

  @override
  String get consentEnable => 'Cuir ar siúl';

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
  String get aboutAuthorsTitle => 'Údair';

  @override
  String get aboutAcknowledgement => 'Le tacaíocht ó Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Ceadúnas';

  @override
  String get aboutSupportTitle => 'Tacaigh leis an tionscadal';

  @override
  String get enrollmentTitle => 'Clárú';

  @override
  String get enrollmentDescription =>
      'Cláraigh an gléas seo i gclár sonraí na haithnithe';

  @override
  String get enrollmentAppTokenLabel => 'Tógan na haipe';

  @override
  String get enrollmentStatusTitle => 'Stádas';

  @override
  String get enrollmentUnknown => 'Gan clárú fós';

  @override
  String get enrollmentEnrolled =>
      'Cláraithe — is féidir leis an ngléas seo ranníoc';

  @override
  String get enrollmentPending =>
      'Ag fanacht le ceadú — cinneann an t-oibreoir';

  @override
  String get enrollmentRejected =>
      'Diúltaithe — iarr arís nó bain úsáid as cód';

  @override
  String get enrollmentExpired =>
      'Chuaigh an iarratas in éag — bain triail eile as';

  @override
  String get enrollmentDead =>
      'Scriosadh an aitheantas seo ar an tseirbhís. Tá an scriosadh buan: níl aon bhealach ar ais ach aitheantas nua.';

  @override
  String get enrollmentStartFresh => 'Tosaigh as an nua';

  @override
  String get enrollmentCodeLabel => 'Cód clárúcháin';

  @override
  String get enrollmentEnroll => 'Cláraigh';

  @override
  String get enrollmentScan => 'Scan an cód';

  @override
  String get enrollmentRequest => 'Iarr rochtain';

  @override
  String get enrollmentCheck => 'Seiceáil an stádas';

  @override
  String get enrollmentContact => 'Déan teagmháil leis an oibreoir';

  @override
  String get enrollmentPendingHint =>
      'Déantar iarratais a athbhreithniú de láimh. Ní bhailítear aon ní pearsanta agus níl aon ghá leis — níl aon fheiceann an t-oibreoir ach aitheantas an ghléis thuas.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Socraigh an críochphointe (scáileán riaracháin) ar dtús';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Cuir isteach tógan na haipe ar dtús';

  @override
  String get enrollmentCodeRequired => 'Cuir isteach cód clárúcháin ar dtús';

  @override
  String get qrScanTitle => 'Scan cód an chlárúcháin';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Ceangal le $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Is ó $host a tháinig an cód clárúcháin seo. Seolfar na taifed imeartha agus na grianghraif a rannóidh tú ansin.';
  }

  @override
  String get enrollmentConfirmAction => 'Ceangail';

  @override
  String get enrollmentQrUnsupported =>
      'Teastaíonn leagan níos nuaí den aip ón gcód QR seo.';

  @override
  String get enrollmentAppTokenRefused =>
      'Dhiúltaigh an seirbhís comhartha na haipe. Má chuir tú isteach de láimh é, seiceáil é; murar sin, tá an leagan seo den aip ró-shean — nuashonraigh é.';

  @override
  String get dismissProposal => 'Diúltaigh don mholadh seo';

  @override
  String proposalSemantics(String value) {
    return 'Togra saighead, luach $value — tapáil le deimhniú';
  }

  @override
  String promotableSemantics(String value) {
    return 'Poll aitheanta, luach $value — tapáil chun é a chur sa deireadh seo';
  }

  @override
  String get enrollmentDeleteData => 'Scrios do chuid sonraí ón tseirbhís';

  @override
  String get enrollmentDeleteDataDescription =>
      'Fágann gach taifead imeartha agus grianghraf a uaslódáladh an tseirbhís go deo; ní dhéanfaíodh aon rud ar an bhfón seo';

  @override
  String get enrollmentDeleteConfirmTitle => 'Scrios gach rud?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Scriostar gach taifead imeartha agus grianghraf a uaslódáil an gléas seo ón tseirbhís go buan. Ní dhéanann sé seo dochar ar bith do rud ar bith atá stóráilte ar an bhfón seo.';

  @override
  String get enrollmentDeleteConfirmAction => 'Scrios';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Scriosadh $countString réad ón tseirbhís';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Tapáil imeall $edge an fháinne sheachtrach den spóta $spot ($index as $total)';
  }

  @override
  String get sheetSpotTop => 'is airde';

  @override
  String get sheetSpotMiddle => 'láir';

  @override
  String get sheetSpotBottom => 'is ísle';

  @override
  String get sheetSpotBottomLeft => 'bun ar chlé';

  @override
  String get sheetSpotBottomRight => 'bun ar dheis';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString spóta curtha in áit de réir leagain an bhileog',
      many: '$countString spóta curtha in áit de réir leagain an bhileog',
      few: '$countString spóta curtha in áit de réir leagain an bhileog',
      two: '$countString spóta curtha in áit de réir leagain an bhileog',
      one: '$countString spóta curtha in áit de réir leagain an bhileog',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Brath tionchair';

  @override
  String get sessionReflectionTitle => 'Machnamh seisiúin';

  @override
  String get sessionReflectionAddButton => 'Cuir machnamh leis';

  @override
  String get sessionReflectionEditButton => 'Cuir machnamh in eagar';

  @override
  String get sessionReflectionViewButton => 'Féach ar an machnamh';

  @override
  String get sessionReflectionOptionalNote => 'Tá gach réimse téacs roghnach.';

  @override
  String get reflectionFeelingTitle => 'Conas a mhothaigh tú inniu?';

  @override
  String get reflectionFeelingGreat => 'Ar fheabhas';

  @override
  String get reflectionFeelingGood => 'Go maith';

  @override
  String get reflectionFeelingOkay => 'Ceart go leor';

  @override
  String get reflectionFeelingBad => 'Go dona';

  @override
  String get reflectionFitnessTitle => 'Conas a bhí do aclú / do fhuinneamh?';

  @override
  String get reflectionFitnessHigh => 'Ard';

  @override
  String get reflectionFitnessGood => 'Maith';

  @override
  String get reflectionFitnessLow => 'Íseal';

  @override
  String get reflectionFitnessExhausted => 'Traochta';

  @override
  String get reflectionFocusTitle => 'Cad a bhí mar phríomhdhíriú ort?';

  @override
  String get reflectionFocusTechnique => 'Teicníc';

  @override
  String get reflectionFocusConsistency => 'Comhsheasmhacht';

  @override
  String get reflectionFocusMental => 'Díriú intinne';

  @override
  String get reflectionFocusScoring => 'Scóráil / feidhmíocht';

  @override
  String get reflectionFocusPhysical => 'Oiliúint choirp';

  @override
  String get reflectionFocusOther => 'Eile';

  @override
  String get reflectionFocusDetailsLabel => 'Sonraí an dírithe';

  @override
  String get reflectionProgressTitle => 'Ar dhein tú dul chun cinn?';

  @override
  String get reflectionProgressYes => 'Tá';

  @override
  String get reflectionProgressSome => 'Roinnt';

  @override
  String get reflectionProgressNo => 'Níl';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Dul chun cinn: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Cad a chuaigh go maith?';

  @override
  String get reflectionImprovedTitle => 'Cad a d’fhéadfaí a fheabhsú?';

  @override
  String get reflectionNotesTitle => 'Nótaí';

  @override
  String get saveReflection => 'Sábháil an machnamh';

  @override
  String get sessionReflectionLoadFailed =>
      'Níorbh fhéidir an machnamh a lódáil.';

  @override
  String get sessionReflectionSaveFailed =>
      'Níorbh fhéidir an machnamh a shábháil.';

  @override
  String get retry => 'Bain triail eile as';
}
