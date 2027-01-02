// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Polish (`pl`).
class AppLocalizationsPl extends AppLocalizations {
  AppLocalizationsPl([String locale = 'pl']) : super(locale);

  @override
  String get settingsTitle => 'Ustawienia';

  @override
  String get aboutTitle => 'Informacje';

  @override
  String get versionTitle => 'Wersja';

  @override
  String get sourceCodeTitle => 'Kod źródłowy';

  @override
  String get engineDescription =>
      'Hybryda (domyślnie): uruchamia Peak i AI razem i scala zduplikowane trafienia, wzmacniając zgodność. Peak: dopasowanie szablonu dysku. Holes: OpenCV tam, gdzie dostępna jest biblioteka natywna, a w pozostałych przypadkach silnik czystego Darta.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: kompaktowy silnik neuronowy nauczony przez AnyUp — eksperymentalny. Wytrenowany na syntetycznych tarczach; na prawdziwych zdjęciach wypada gorzej od obecnego silnika w bieżącej ocenie proxy, więc każda propozycja wymaga potwierdzenia.';

  @override
  String get photoHelpTitle => 'Pomoc punktacji na zdjęciu';

  @override
  String get photoHelpIntro =>
      'Punktacja na zdjęciu jest opcjonalna. Punktacja ręczna działa tak samo, niezależnie od użycia zdjęcia.';

  @override
  String get photoHelpAlignmentTitle => 'Wyrównanie tarczy';

  @override
  String get photoHelpAlignmentBody =>
      'Wyszukuje pierścienie tarczy na zdjęciu, aby Twoje dotknięcia i wykryte trafienia odpowiadały właściwemu wynikowi. Jeśli automatyczne wyrównanie nie jest wystarczająco pewne, sam dotknij czterech skrajnych punktów pierścieni. Możesz ponownie skalibrować w dowolnym momencie.';

  @override
  String get photoHelpImpactTitle => 'Wykrywanie trafień';

  @override
  String get photoHelpImpactBody =>
      'Proponuje otwory po strzałach na wyrównanym zdjęciu. Każdą propozycję możesz potwierdzić, przesunąć lub odrzucić; nic nie jest punktowane bez Twojego potwierdzenia. Jeśli wykrywanie się nie powiedzie, kontynuuj punktację ręczną.';

  @override
  String get photoHelpManualTitle => 'Ścieżki ręczne';

  @override
  String get photoHelpManualBody =>
      'Punktacja ręczna, kalibracja ręczna i poprawianie propozycji są obsługiwanymi ścieżkami, a nie stanami błędu.';

  @override
  String get photoHelpTechnicalTitle => 'Silniki i tryby wyrównania';

  @override
  String get helpTooltip => 'Pomoc';

  @override
  String get unitsTitle => 'Jednostki';

  @override
  String get unitsImperial => 'Imperialne';

  @override
  String get unitsMetric => 'Metryczne';

  @override
  String get unitsDescription =>
      'Jak wyświetlane są pomiary (sprzęt: siła naciągu, długość naciągu, …). Zapisane wartości nigdy nie zmieniają się przy przełączaniu.';

  @override
  String get themeTitle => 'Motyw';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Jasny';

  @override
  String get themeDark => 'Ciemny';

  @override
  String get themeDescription =>
      'Wygląd aplikacji: jasny, ciemny albo zgodny z systemem.';

  @override
  String get lensSizeTitle => 'Lupa';

  @override
  String get lensSizeSmall => 'Mała';

  @override
  String get lensSizeMedium => 'Średnia';

  @override
  String get lensSizeLarge => 'Duża';

  @override
  String get lensSizeExtraLarge => 'Bardzo duża';

  @override
  String get lensSizeDescription =>
      'Rozmiar koła lupy przy umieszczaniu strzał długim naciśnięciem.';

  @override
  String get lensReadoutTitle => 'Podgląd wyniku';

  @override
  String get lensReadoutDescription =>
      'Podczas umieszczania strzał lupą pokazuj wynik, jaki zostanie zapisany po puszczeniu.';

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
  String get languageTitle => 'Język';

  @override
  String get languageLabel => 'Język';

  @override
  String get languageSystemDefault => 'Domyślny systemu';

  @override
  String get recordRecognitionTitle => 'Zapisuj dane rozpoznawania';

  @override
  String get recordRecognitionDescription =>
      'Zapisuje każdy przebieg rozpoznawania — propozycje i Twoje poprawki — jako lokalny JSON obok zdjęcia, aby poprawiać rozpoznawanie. Nigdy nie jest przesyłane; eksport z przeglądarki zdjęć. Domyślnie wyłączone.';

  @override
  String get recognitionDataSectionTitle => 'Dane rozpoznawania';

  @override
  String get settingsTooltip => 'Ustawienia';

  @override
  String get newSessionTitle => 'Nowa sesja';

  @override
  String get newSessionSubtitle => 'Rundy i swobodny trening';

  @override
  String get equipmentTitle => 'Sprzęt';

  @override
  String get equipmentEmpty => 'Jeszcze nic nie skonfigurowano';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profili',
      many: '$countString profili',
      few: '$countString profile',
      one: '$countString profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statystyki';

  @override
  String get statsEmpty => 'Brak punktowanych sesji';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sesji',
      many: '$countString sesji',
      few: '$countString sesje',
      one: '$countString sesja',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Historia';

  @override
  String get noSessions => 'Jeszcze nie ma sesji';

  @override
  String get emptyHistorySubtitle => 'Twoje rundy i treningi pojawią się tutaj';

  @override
  String get lastSessionJustNow => 'ostatnia sesja przed chwilą';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'ostatnia sesja $timeAgo temu';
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
    return '$count tydz.';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count mies.';
  }

  @override
  String timeAgoYears(int count) {
    return '$count r.';
  }

  @override
  String get firstRunHint =>
      'Zacznij tutaj: wybierz rundę albo swobodny trening i po prostu strzelaj.';

  @override
  String get firstRunHintTitle => 'Rozpocznij swoją pierwszą sesję';

  @override
  String get firstRunHintAction => 'Rozpocznij sesję';

  @override
  String get deleteSession => 'Usuń sesję';

  @override
  String get groupingStats => 'Statystyki skupień';

  @override
  String get delete => 'Usuń';

  @override
  String get historyResume => 'wznów';

  @override
  String get historyIncomplete => 'Niekompletna';

  @override
  String get historyPracticeOnly => 'Tylko trening';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString strzał';
  }

  @override
  String get deleteDialogTitle => 'Usunąć sesję?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" zostanie trwale usunięta, razem ze zdjęciami.';
  }

  @override
  String get deleteEquipmentTitle => 'Usunąć sprzęt?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" zostanie trwale usunięty.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sesjach',
      many: '$countString sesjach',
      few: '$countString sesjach',
      one: '$countString sesji',
    );
    return '\"$name\" był używany w $_temp0. Te sesje zachowują swoje wyniki i daty, i są wyświetlane bez etykiety sprzętu.';
  }

  @override
  String get cancel => 'Anuluj';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString pkt';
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
    return 'śr. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString strzał';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'z $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Skupienie — cała sesja';

  @override
  String get needPositions =>
      'Mniej niż dwie strzały z pozycją. Zdobywaj pozycje, klikając w tarczę (lub na zdjęciu serii).';

  @override
  String get medianRadius => 'Promień mediany';

  @override
  String get meanRadius => 'Promień średni';

  @override
  String get extremeSpread => 'Maksymalny rozrzut';

  @override
  String get groupCenter => 'Środek grupy';

  @override
  String offsetRight(String value) {
    return '$value cm w prawo';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm w lewo';
  }

  @override
  String offsetLow(String value) {
    return '$value cm nisko';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm wysoko';
  }

  @override
  String get onCenter => 'w środku';

  @override
  String get replaySession => 'Odtwórz sesję';

  @override
  String get faceViewPoints => 'Trafienia';

  @override
  String get faceViewGrouping => 'Grupowanie';

  @override
  String get faceViewDensity => 'Gęstość';

  @override
  String get densitySemantics =>
      'Gęstość trafień na tarczy: im głębsze złoto, tym więcej strzał tam trafia';

  @override
  String get densityModeOverall => 'Ogólnie';

  @override
  String get densityModePerSpot => 'Na tarczę';

  @override
  String get impactPatterns => 'Wzorce trafień';

  @override
  String get impactGroupByFaceDistance => 'Tarcza i dystans';

  @override
  String get impactGroupByFace => 'Tarcza';

  @override
  String spotCountLabel(int count) {
    return '$count-tarczowy';
  }

  @override
  String get untaggedEquipment => 'Bez sprzętu';

  @override
  String get impactFirstHalf => 'Pierwsza połowa';

  @override
  String get impactSecondHalf => 'Druga połowa';

  @override
  String get noEquipment => 'Bez sprzętu';

  @override
  String get perEnd => 'Na serię';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Seria $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediana $median cm · rozrzut $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Strzała $shownString z $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'mediana $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Tarcza $indexString';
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
      'Mediana skupień na serię. Dotknij, aby przejść do serii.';

  @override
  String get pause => 'Pauza';

  @override
  String get play => 'Odtwórz';

  @override
  String get replayPosition => 'Pozycja odtwarzania';

  @override
  String get targetFaceSemantics =>
      'Tarcza. Dotknij, gdzie trafiła strzała, aby ją punktować.';

  @override
  String get statsNoSessions => 'Jeszcze nie ma punktowanych sesji';

  @override
  String get statSessions => 'Sesje';

  @override
  String get statArrows => 'Strzały';

  @override
  String get statAvgArrow => 'Śr. / strzałę';

  @override
  String get avgByDistance => 'Średnia na strzałę według dystansu';

  @override
  String avgPerArrow(String value) {
    return 'śr. $value na strzałę';
  }

  @override
  String get recognitionAccuracy => 'Dokładność rozpoznawania';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% zachowanych';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString zachowanych · $correctedString poprawionych';
  }

  @override
  String get noArrowsYet => 'jeszcze brak strzał';

  @override
  String get addEquipment => 'Dodaj sprzęt';

  @override
  String get editEquipment => 'Edytuj sprzęt';

  @override
  String get showArchived => 'Pokaż zarchiwizowane';

  @override
  String get noSpecs => 'Jeszcze brak danych';

  @override
  String archivedName(String name) {
    return '$name (zarchiwizowany)';
  }

  @override
  String copyName(String name) {
    return '$name (kopia)';
  }

  @override
  String get edit => 'Edytuj';

  @override
  String get duplicate => 'Duplikuj';

  @override
  String get unarchive => 'Przywróć z archiwum';

  @override
  String get archive => 'Zarchiwizuj';

  @override
  String get save => 'Zapisz';

  @override
  String get fieldName => 'Nazwa';

  @override
  String get fieldType => 'Typ';

  @override
  String get equipmentTypeRecurve => 'Klasyczny';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradycyjny';

  @override
  String get equipmentTypeLongbow => 'Długi łuk';

  @override
  String get equipmentTypeHistorical => 'Historyczny';

  @override
  String get equipmentTypeHorsebow => 'Mongolski łuk jeździecki';

  @override
  String get equipmentTypeOther => 'Inny';

  @override
  String get sectionBow => 'Łuk';

  @override
  String get sectionAccessories => 'Akcesoria';

  @override
  String get sectionSightMarks => 'Znaki celownika';

  @override
  String get sectionArrows => 'Strzały';

  @override
  String get sectionNotes => 'Notatki';

  @override
  String get fieldRiser => 'Majdan';

  @override
  String get fieldLimbs => 'Ramiona';

  @override
  String get fieldBow => 'Łuk';

  @override
  String get fieldCamType => 'Typ camów';

  @override
  String get fieldLetOff => 'Let-off (redukcja)';

  @override
  String get fieldConstruction => 'Konstrukcja';

  @override
  String get fieldMaterial => 'Materiał';

  @override
  String get fieldDrawWeight => 'Siła naciągu';

  @override
  String get fieldDrawLength => 'Długość naciągu';

  @override
  String get fieldBraceHeight => 'Wysokość cięciwy';

  @override
  String get fieldTiller => 'Tiller (wyważenie)';

  @override
  String get fieldStringMaterial => 'Materiał cięciwy';

  @override
  String get fieldStringStrands => 'Włókna cięciwy';

  @override
  String get fieldNockingPoint => 'Punkt nockingowy';

  @override
  String get fieldSight => 'Celownik';

  @override
  String get fieldStabilizers => 'Stabilizatory';

  @override
  String get fieldClicker => 'Kliker';

  @override
  String get fieldPlunger => 'Button';

  @override
  String get fieldArrowRest => 'Rest';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Release';

  @override
  String get fieldShaft => 'Promień strzały';

  @override
  String get fieldSpine => 'Spine (sztywność)';

  @override
  String get fieldCutLength => 'Długość cięcia';

  @override
  String get fieldPointType => 'Typ grota';

  @override
  String get fieldPointWeight => 'Waga grota';

  @override
  String get fieldFletching => 'Opierzenie';

  @override
  String get fieldNocks => 'Nocki';

  @override
  String get fieldNotes => 'Notatki strojenia / ustawień';

  @override
  String get fieldDistanceM => 'Dystans (m)';

  @override
  String get fieldElevation => 'Wysokość';

  @override
  String get fieldWindage => 'Boczna korekta';

  @override
  String get fieldNote => 'Notatka';

  @override
  String get removeSightMark => 'Usuń znak celownika';

  @override
  String get addSightMark => 'Dodaj znak celownika';

  @override
  String get handednessRight => 'Praworęczny';

  @override
  String get handednessLeft => 'Leworęczny';

  @override
  String get equipmentNameRequired => 'Wpisz nazwę';

  @override
  String get validationNumber => 'Wpisz liczbę';

  @override
  String get validationWholeNumber => 'Wpisz liczbę całkowitą';

  @override
  String get validationPositive => 'Musi być większa niż 0';

  @override
  String get validationLetOffRange => 'Wpisz wartość między 0 a 100';

  @override
  String get validationSightMarkDistance => 'Wpisz odległość';

  @override
  String get validationSightMarkElevation => 'Wpisz wysokość';

  @override
  String get sightMarkScaleHint => 'Odczyt skali';

  @override
  String get manageEquipment => 'Zarządzaj sprzętem';

  @override
  String get noneOption => 'Brak';

  @override
  String get roundsTitle => 'Rundy';

  @override
  String get outdoorGroup => 'Na zewnątrz';

  @override
  String get indoorGroup => 'W hali';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString strzał · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total strzał · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10-strefowa';

  @override
  String get roundScoringX => 'pierścień X';

  @override
  String get roundScoringSixRing => '6-pierścieniowa, X';

  @override
  String get roundScoringField => '6–1, bez X';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => 'wewnętrzna 10 = 10, zewnętrzne złoto 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Międzynarodowa 720 na otwartym terenie: runda kwalifikacyjna klasyczna na długi dystans.';

  @override
  String get roundFormatWa720Compound =>
      '720 na otwartym terenie dla compound, z punktacją 10–5 na 80 cm tarczy sześciopierścieniowej.';

  @override
  String get roundFormatWa720Barebow =>
      '720 na otwartym terenie dla barebow: punktacja dziesięciostrefowa na 122 cm z 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Halowa runda 18 m na pionowych tarczach trzyspotowych; każdy spot punktuje 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'Halowa runda compound: wewnętrzna dziesiątka liczy się jako 10, pozostałe złoto jako 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Kwalifikacja Kings of Archery dla klasycznego: cała żółta strefa liczy się jako 10, a dwa wewnętrzne pierścienie jako X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Kwalifikacja Kings of Archery dla barebow według przepisów klasycznych.';

  @override
  String get roundFormatKoa30Compound =>
      'Kwalifikacja Kings of Archery dla compound: X i pierścień 10 liczą się jako 10, zewnętrzne złoto jako 9.';

  @override
  String get freePractice => 'Swobodny trening';

  @override
  String get freePracticeHint =>
      'Dowolna tarcza i dystans — serie dowolnej długości';

  @override
  String get blankBale => 'Pusta bela';

  @override
  String get blankBaleHint =>
      'Strojenie bez pierścieni — zaznacz trafienia i oceń grupę';

  @override
  String get baleDiameterLabel => 'Bela';

  @override
  String get nextEnd => 'Następna seria';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Swobodny trening · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Serie treningowe przed punktacją';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString strzał / seria treningowa';
  }

  @override
  String get arrowsPerEndLabel => 'Strzały na serię';

  @override
  String get lineBreakerTitle => 'Punktowanie przy dotknięciu linii';

  @override
  String get lineBreakerDescription =>
      'Zasady WA: drzecik dotykający linii dostaje wyższą wartość. Wyłączone: punktowanie ściśle wg końca strzały.';

  @override
  String get xRingTitle => 'Pierścień X (dziesiątka wewnętrzna)';

  @override
  String get xRingDescription =>
      'Liczy strzały w wewnętrzną dziesiątkę jako X. Domyślnie zgodnie z tarczą: World Archery drukuje pierścień X tylko na tarczach 122/80 cm.';

  @override
  String get autoBeginTitle => 'Automatyczny start punktacji';

  @override
  String get autoBeginDescription =>
      'Po ustawionych końcach treningowych pytanie o zmianę tarcz samo rozpoczyna rundę';

  @override
  String get start => 'Start';

  @override
  String get distanceLabel => 'Dystans';

  @override
  String get faceLabel => 'Tarcza';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Seria treningowa $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Seria treningowa $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — trening';
  }

  @override
  String get notScored => 'niepunktowane';

  @override
  String get practiceNote =>
      'Strzały treningowe są zapisywane, ale nigdy nie liczą się do wyniku rundy.';

  @override
  String get beginScoring => 'Rozpocznij punktację';

  @override
  String get keepPracticing => 'Ćwicz dalej';

  @override
  String get facesChangedTitle => 'Tarcze zmienione po treningu?';

  @override
  String get facesChangedBody =>
      'Strzały treningowe zostawiają dziury. Jeśli tarcze zmieniono, dziury treningowe są zapominane; jeśli nie, liczą się jako znane dziury do punktacji na zdjęciu.';

  @override
  String get sameFaces => 'Te same tarcze';

  @override
  String get changed => 'Zmienione';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Seria $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Dodaj zdjęcie serii';

  @override
  String get photoAttachedTooltip =>
      'Zdjęcie serii (dotknij, aby obejrzeć lub zrobić ponownie)';

  @override
  String get photoReplacedNote => 'Zdjęcie zastąpione — punkty serii zostają';

  @override
  String get cameraPermissionMessage =>
      'Fotografowanie serii wymaga dostępu do aparatu — zezwól na to w Ustawieniach i wróć, albo anuluj i wybierz zdjęcie z galerii';

  @override
  String get captureInAppUnavailable =>
      'Aparat w aplikacji niedostępny — użyty zostanie systemowy';

  @override
  String get switchToPad => 'Przełącz na klawiaturę wartości';

  @override
  String get switchToTarget => 'Przełącz na tarczę';

  @override
  String get captureFailedPlain =>
      'Nie udało się użyć tego zdjęcia — nic nie zapisano.';

  @override
  String captureFailedHeic(String error) {
    return 'Nie można użyć tego zdjęcia: nieobsługiwany format — platforma nie mogła przekonwertować go na JPEG (HEIC, którego to urządzenie nie zdekoduje?). ($error)';
  }

  @override
  String get viewPhoto => 'Zobacz zdjęcie';

  @override
  String get scoreOnPhoto => 'Punktuj na tym zdjęciu';

  @override
  String get retakePhoto => 'Zrób ponownie aparatem';

  @override
  String get takePhoto => 'Zrób zdjęcie';

  @override
  String get chooseFromGallery => 'Wybierz z galerii';

  @override
  String get noRunRecords =>
      'Brak zapisanych danych rozpoznawania dla tego zdjęcia';

  @override
  String get recognitionRuns => 'Przebiegi rozpoznawania';

  @override
  String get shareRunRecords => 'Udostępnij dane rozpoznawania';

  @override
  String get close => 'Zamknij';

  @override
  String get newPaperFromNextEnd => 'Nowa tarcza od następnej serii';

  @override
  String get newPaperDialogTitle => 'Nowa tarcza od następnej serii?';

  @override
  String get newPaperDialogBody =>
      'Śledzenie dziur startuje od nowa: strzały na nowej tarczy nie pasują już do wcześniejszych dziur. Strzały już w bieżącej serii zostają na starej tarczy.';

  @override
  String get markNewPaper => 'Oznacz nową tarczę';

  @override
  String get endSession => 'Zakończ sesję';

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
  String get sessionActionsTooltip => 'Akcje sesji';

  @override
  String get undoLastArrow => 'Cofnij ostatnią strzałę';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Pudło za podwójny spot: było $notation, liczy się M';
  }

  @override
  String wasLabel(String notation) {
    return 'było $notation';
  }

  @override
  String get statTotal => 'Suma';

  @override
  String get statAvg => 'Śr.';

  @override
  String get statSpread => 'Rozrzut';

  @override
  String statSpreadCm(String value) {
    return 'rozrzut $value cm';
  }

  @override
  String get noEndsYet => 'Jeszcze brak serii';

  @override
  String get roundComplete => 'Runda ukończona';

  @override
  String avgGroupSpread(String value) {
    return 'śr. rozrzut grupy $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'z $name';
  }

  @override
  String get arrowValues => 'Wartości strzał';

  @override
  String get restartRound => 'Zacznij rundę od nowa';

  @override
  String get newPersonalBest => 'Nowy rekord osobisty';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Rekord osobisty $totalString';
  }

  @override
  String get tiesAheadOnCountback => 'Remis z rekordem — wyżej w dogrywce';

  @override
  String get tiesBehindOnCountback => 'Remis z rekordem — niżej w dogrywce';

  @override
  String get tiesEqualByCountback => 'Remis z rekordem — równo w dogrywce';

  @override
  String get autoCalibrationUnavailable =>
      'Kalibracja automatyczna niedostępna';

  @override
  String get autoCalibrationFailed =>
      'Kalibracja automatyczna nie powiodła się';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — dotknij czterech skrajnych punktów pierścienia';
  }

  @override
  String get calibrationInvalidPoints =>
      'Te punkty nie definiują tarczy — dotknij ponownie czterech skrajnych punktów pierścienia';

  @override
  String get recalibrate => 'skalibruj ponownie';

  @override
  String get looksLikeSpotFace => 'To wygląda na tarczę 3-spot';

  @override
  String get scoreWithoutPhoto => 'Punktuj bez zdjęcia';

  @override
  String get ringsDontMatch => 'Pierścienie nie pasują do tej tarczy';

  @override
  String get selectionQuestion => 'Który cel? Dotknij właściwego';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Wybierz tarczę $numberString';
  }

  @override
  String get recognizing => 'Rozpoznawanie…';

  @override
  String get recognitionFailed =>
      'Rozpoznanie nie powiodło się — dotknij, aby punktować';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'brakuje $countString strzał — dotknij, gdzie poszły',
      many: 'brakuje $countString strzał — dotknij, gdzie poszły',
      few: 'brakuje $countString strzał — dotknij, gdzie poszły',
      one: 'brakuje $countString strzały — dotknij, gdzie poszła',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibracja…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Dotknij $edge krawędzi zewnętrznego pierścienia ($indexString z $totalString)';
  }

  @override
  String get edgeTop => 'górnej';

  @override
  String get edgeRight => 'prawej';

  @override
  String get edgeBottom => 'dolnej';

  @override
  String get edgeLeft => 'lewej';

  @override
  String get dataSectionTitle => 'Dane';

  @override
  String get exportDataTitle => 'Eksportuj dane';

  @override
  String get exportDataDescription =>
      'Jedno archiwum ze wszystkimi sesjami, zdjęciami i danymi rozpoznawania, zapisane przez udostępnianie. Ustawienia aplikacji nie są uwzględnione.';

  @override
  String get importDataTitle => 'Importuj dane';

  @override
  String get importDataDescription =>
      'Przywraca eksport, zastępując wszystko zapisane na tym urządzeniu. Ustawienia aplikacji pozostają nietknięte.';

  @override
  String get importConfirmTitle => 'Zastąpić wszystkie dane?';

  @override
  String get importConfirmBody =>
      'Kopia zastępuje każdą sesję, zdjęcie i profil sprzętu na tym urządzeniu. Nie można tego cofnąć.';

  @override
  String get importConfirmAction => 'Zastąp';

  @override
  String get importSuccess => 'Kopia przywrócona';

  @override
  String exportFailed(String error) {
    return 'Eksport nie powiódł się: $error';
  }

  @override
  String importFailed(String error) {
    return 'Import nie powiódł się: $error';
  }

  @override
  String get importNotBackup => 'Ten plik nie jest kopią Upshot';

  @override
  String get importNewerSchema =>
      'Kopia pochodzi z nowszej wersji aplikacji — najpierw zaktualizuj aplikację';

  @override
  String get importCorrupt => 'Kopia jest uszkodzona';

  @override
  String get importSessionActive => 'Zakończ bieżącą sesję przed importem';

  @override
  String get adminTitle => 'Administracja';

  @override
  String get adminDescription =>
      'Narzędzia operatora usługi: kody rejestracji, oczekujące zgłoszenia, awansowanie urządzeń';

  @override
  String adminPendingCount(Object count) {
    return '$count próśb o rejestrację czeka';
  }

  @override
  String get adminConnectionTitle => 'Połączenie z usługą';

  @override
  String get adminEndpointLabel => 'Punkt końcowy usługi';

  @override
  String get adminTokenLabel => 'Token administratora';

  @override
  String get adminSecretLabel => 'Sekret promocji';

  @override
  String get adminSecretHint =>
      'Z promocji tego urządzenia — jego podpis plus ten sekret otwierają panel administratora';

  @override
  String get adminCheckConnection => 'Sprawdź połączenie';

  @override
  String adminServiceVersion(String version) {
    return 'Wersja usługi: $version';
  }

  @override
  String get adminNotConfigured =>
      'Najpierw ustaw punkt końcowy i dane administratora — token albo sekret promocji tego urządzenia';

  @override
  String get adminBadEndpoint =>
      'Punkt końcowy nie jest prawidłowym adresem URL';

  @override
  String get endpointInsecure =>
      'Punkt końcowy musi używać https — zwykły http tylko dla localhost';

  @override
  String get adminCodesTitle => 'Kody rejestracji';

  @override
  String get adminMintCodes => 'Wygeneruj kody';

  @override
  String adminCodeExpires(String date) {
    return 'Ważny do $date';
  }

  @override
  String get adminCopyCode => 'Kopiuj kod';

  @override
  String get adminCodeCopied => 'Kod skopiowany';

  @override
  String get adminPendingTitle => 'Oczekujące zgłoszenia';

  @override
  String get adminPendingEmpty =>
      'Brak oczekujących zgłoszeń. Odśwież, aby sprawdzić ponownie.';

  @override
  String adminPendingSince(String date) {
    return 'Zgłoszono $date';
  }

  @override
  String get adminRefresh => 'Odśwież';

  @override
  String get adminApprove => 'Zatwierdź';

  @override
  String get adminReject => 'Odrzuć';

  @override
  String get adminPromoteTitle => 'Awansuj urządzenie';

  @override
  String get adminPromoteDescription =>
      'Nadaj uprawnienia administratora zarejestrowanemu urządzeniu przez jego identyfikator';

  @override
  String get adminPromoteDeviceIdLabel => 'Identyfikator urządzenia';

  @override
  String get adminPromoteAction => 'Awansuj';

  @override
  String adminPromoted(String adminId) {
    return 'Awansowano; identyfikator administratora $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Sekret promocji';

  @override
  String get adminPromotedSecretBody =>
      'Przekaż go właścicielowi awansowanego urządzenia: trafia w pole Sekret promocji na jego ekranie administratora i pokazuje się dokładnie ten jeden raz.';

  @override
  String get adminPromotedSecretCopy => 'Skopiuj sekret';

  @override
  String get adminSecretCopied => 'Sekret skopiowany';

  @override
  String adminActionFailed(String error) {
    return 'Działanie nie powiodło się: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Udostępnij dane rozpoznawania';

  @override
  String get recognitionDataToggleDescription =>
      'Opcjonalne — ekran zgody pokazuje dokładnie, co zostałoby wysłane';

  @override
  String get consentPolicyLink => 'Pełna polityka prywatności';

  @override
  String get consentEnable => 'Włącz';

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
  String get aboutAuthorsTitle => 'Autorzy';

  @override
  String get aboutAcknowledgement => 'Przy wsparciu Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licencja';

  @override
  String get aboutSupportTitle => 'Wesprzyj projekt';

  @override
  String get enrollmentTitle => 'Rejestracja';

  @override
  String get enrollmentDescription =>
      'Zarejestruj to urządzenie w programie danych rozpoznawania';

  @override
  String get enrollmentAppTokenLabel => 'Token aplikacji';

  @override
  String get enrollmentStatusTitle => 'Status';

  @override
  String get enrollmentUnknown => 'Jeszcze niezarejestrowane';

  @override
  String get enrollmentEnrolled =>
      'Zarejestrowane — to urządzenie może współtworzyć';

  @override
  String get enrollmentPending =>
      'Oczekiwanie na zatwierdzenie — decyduje operator';

  @override
  String get enrollmentRejected => 'Odrzucone — poproś ponownie lub użyj kodu';

  @override
  String get enrollmentExpired => 'Wniosek wygasł — spróbuj ponownie';

  @override
  String get enrollmentDead =>
      'Ta tożsamość została usunięta w usłudze. Usuwanie jest trwałe: jedyną drogą powrotu jest rozpoczęcie od nowa.';

  @override
  String get enrollmentStartFresh => 'Zacznij od nowa';

  @override
  String get enrollmentCodeLabel => 'Kod rejestracji';

  @override
  String get enrollmentEnroll => 'Zarejestruj';

  @override
  String get enrollmentScan => 'Zeskanuj kod';

  @override
  String get enrollmentRequest => 'Poproś o dostęp';

  @override
  String get enrollmentCheck => 'Sprawdź status';

  @override
  String get enrollmentContact => 'Skontaktuj się z operatorem';

  @override
  String get enrollmentPendingHint =>
      'Prośby są sprawdzane ręcznie. Żadne dane osobowe nie są zbierane ani potrzebne — operator widzi tylko identyfikator urządzenia powyżej.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Najpierw ustaw punkt końcowy (ekran administracji)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Najpierw wprowadź token aplikacji';

  @override
  String get enrollmentCodeRequired => 'Najpierw wprowadź kod rejestracji';

  @override
  String get qrScanTitle => 'Zeskanuj kod rejestracji';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Połączyć z $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Ten kod rejestracji pochodzi z $host. Wysłane tam zostaną rejestry przebiegów i zdjęcia, które udostępniasz.';
  }

  @override
  String get enrollmentConfirmAction => 'Połącz';

  @override
  String get enrollmentQrUnsupported =>
      'Ten kod QR wymaga nowszej wersji aplikacji.';

  @override
  String get enrollmentAppTokenRefused =>
      'Usługa odrzuciła token tej aplikacji. Jeśli wpisałeś go ręcznie, sprawdź go; w przeciwnym razie ta wersja aplikacji jest zbyt stara — zaktualizuj ją.';

  @override
  String get dismissProposal => 'Odrzuć tę propozycję';

  @override
  String proposalSemantics(String value) {
    return 'Propozycja strzały, wartość $value — dotknij, aby potwierdzić';
  }

  @override
  String promotableSemantics(String value) {
    return 'Znane trafienie, wartość $value — dotknij, aby doliczyć je do tej serii';
  }

  @override
  String get enrollmentDeleteData => 'Usuń swoje dane z usługi';

  @override
  String get enrollmentDeleteDataDescription =>
      'Każdy wysłany rejestr przebiegu i zdjęcie opuszczają usługę na zawsze; nic na tym telefonie nie jest dotykane';

  @override
  String get enrollmentDeleteConfirmTitle => 'Usunąć wszystko?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Wszystkie rejestry przebiegów i zdjęcia wysłane przez to urządzenie zostaną trwale usunięte z usługi. Nie wpływa to na nic zapisane na tym telefonie.';

  @override
  String get enrollmentDeleteConfirmAction => 'Usuń';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Obiektów usuniętych z usługi: $countString';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Dotknij $edge krawędzi zewnętrznego pierścienia tarczy $spot ($index z $total)';
  }

  @override
  String get sheetSpotTop => 'górnej';

  @override
  String get sheetSpotMiddle => 'środkowej';

  @override
  String get sheetSpotBottom => 'dolnej';

  @override
  String get sheetSpotBottomLeft => 'dolnej lewej';

  @override
  String get sheetSpotBottomRight => 'dolnej prawej';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString tarcz rozmieszczonych według układu arkusza',
      many: '$countString tarcz rozmieszczonych według układu arkusza',
      few: '$countString tarcze rozmieszczone według układu arkusza',
      one: '$countString tarcza rozmieszczona według układu arkusza',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Wykrywanie trafień';

  @override
  String get sessionReflectionTitle => 'Refleksja sesji';

  @override
  String get sessionReflectionAddButton => 'Dodaj refleksję';

  @override
  String get sessionReflectionEditButton => 'Edytuj refleksję';

  @override
  String get sessionReflectionViewButton => 'Zobacz refleksję';

  @override
  String get sessionReflectionOptionalNote =>
      'Wszystkie pola tekstowe są opcjonalne.';

  @override
  String get reflectionFeelingTitle => 'Jak się dziś czułeś?';

  @override
  String get reflectionFeelingGreat => 'Świetnie';

  @override
  String get reflectionFeelingGood => 'Dobrze';

  @override
  String get reflectionFeelingOkay => 'Tak sobie';

  @override
  String get reflectionFeelingBad => 'Źle';

  @override
  String get reflectionFitnessTitle => 'Jak była twoja kondycja / energia?';

  @override
  String get reflectionFitnessHigh => 'Wysoka';

  @override
  String get reflectionFitnessGood => 'Dobra';

  @override
  String get reflectionFitnessLow => 'Niska';

  @override
  String get reflectionFitnessExhausted => 'Wyczerpany';

  @override
  String get reflectionFocusTitle => 'Na czym skupiłeś się najbardziej?';

  @override
  String get reflectionFocusTechnique => 'Technika';

  @override
  String get reflectionFocusConsistency => 'Konsekwencja';

  @override
  String get reflectionFocusMental => 'Koncentracja mentalna';

  @override
  String get reflectionFocusScoring => 'Punktacja / wyniki';

  @override
  String get reflectionFocusPhysical => 'Trening fizyczny';

  @override
  String get reflectionFocusOther => 'Inne';

  @override
  String get reflectionFocusDetailsLabel => 'Szczegóły skupienia';

  @override
  String get reflectionProgressTitle => 'Czy zrobiłeś postęp?';

  @override
  String get reflectionProgressYes => 'Tak';

  @override
  String get reflectionProgressSome => 'Częściowo';

  @override
  String get reflectionProgressNo => 'Nie';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Postęp: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Co poszło dobrze?';

  @override
  String get reflectionImprovedTitle => 'Co można poprawić?';

  @override
  String get reflectionNotesTitle => 'Notatki';

  @override
  String get saveReflection => 'Zapisz refleksję';

  @override
  String get sessionReflectionLoadFailed => 'Nie udało się wczytać refleksji.';

  @override
  String get sessionReflectionSaveFailed => 'Nie udało się zapisać refleksji.';

  @override
  String get retry => 'Spróbuj ponownie';
}
