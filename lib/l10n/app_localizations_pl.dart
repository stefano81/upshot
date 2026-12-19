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
  String get recognitionEngineTitle => 'Silnik rozpoznawania';

  @override
  String get engineDescription =>
      'Peak: dopasowanie szablonu dysku (domyślny, najlepszy na prawdziwych zdjęciach). Dart i OpenCV: silniki blob, zostawione do porównania.';

  @override
  String get engineOpenCvUnavailable =>
      'OpenCV nie jest dostępne na tym urządzeniu — w zamian używany jest silnik Dart.';

  @override
  String get calibrationTitle => 'Kalibracja tarczy';

  @override
  String get calibrationManual => 'Ręczna';

  @override
  String get calibrationAutomatic => 'Automatyczna';

  @override
  String get calibrationDescription =>
      'Ręczna: dotknij czterech skrajnych punktów zewnętrznego pierścienia. Automatyczna: wykrywa pierścienie ze zdjęcia; wraca do dotknięć ręcznych, gdy wykrycie nie jest wystarczająco pewne.';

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
  String get languageTitle => 'Język';

  @override
  String get languageLabel => 'Język';

  @override
  String get languageSystemDefault => 'Domyślny systemu';

  @override
  String get developerModeTitle => 'Tryb dewelopera';

  @override
  String get developerModeDescription =>
      'Błędy pokazują swoją techniczną przyczynę w aplikacji i zapisują ślady stosu w konsoli, a progi detektora poniżej stają się regulowane. Domyślnie włączony w buildach debug.';

  @override
  String get keepPhotosTitle => 'Keep photos on device';

  @override
  String get keepPhotosDescription =>
      'Captured photos are written to disk so they can be inspected and pulled for recognition debugging. Without this switch — and without data-sharing consent — photos stay in memory only and are discarded when the app closes.';

  @override
  String get recordRecognitionTitle => 'Zapisuj dane rozpoznawania';

  @override
  String get recordRecognitionDescription =>
      'Zapisuje każdy przebieg rozpoznawania — propozycje i Twoje poprawki — jako lokalny JSON obok zdjęcia, aby poprawiać rozpoznawanie. Nigdy nie jest przesyłane; eksport z przeglądarki zdjęć. Domyślnie wyłączone.';

  @override
  String contrastThresholdLabel(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return 'Próg kontrastu dziur: $valueString';
  }

  @override
  String scoreThresholdLabel(String value) {
    return 'Próg wyniku kształtu Peak: $value';
  }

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
  String get noEquipment => 'Jeszcze brak sprzętu';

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
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Ramiona';

  @override
  String get fieldBow => 'Łuk';

  @override
  String get fieldCamType => 'Typ camów';

  @override
  String get fieldLetOff => 'Let-off';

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
  String get fieldTiller => 'Tiller';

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
  String get fieldClicker => 'Clicker';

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
  String get fieldShaft => 'Shaft';

  @override
  String get fieldSpine => 'Spine';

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
  String get freePractice => 'Swobodny trening';

  @override
  String get freePracticeHint => 'Serie po 3 lub 6 strzał, dowolny dystans';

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
  String get lineBreakerTitle => 'Punktowanie przy dotknięciu linii';

  @override
  String get lineBreakerDescription =>
      'Zasady WA: drzecik dotykający linii dostaje wyższą wartość. Wyłączone: punktowanie ściśle wg końca strzały.';

  @override
  String get start => 'Start';

  @override
  String get distanceLabel => 'Dystans';

  @override
  String get faceLabel => 'Tarcza';

  @override
  String arrowsPerEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString strzał / seria';
  }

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
  String get switchToPad => 'Przełącz na klawiaturę wartości';

  @override
  String get switchToTarget => 'Przełącz na tarczę';

  @override
  String get captureFailedPlain =>
      'Nie udało się użyć tego zdjęcia — nic nie zapisano.';

  @override
  String captureFailedHeic(String error) {
    return 'Nie udało się użyć tego zdjęcia: nieobsługiwany format — czy aparat zapisuje HEIC? Przełącz na JPEG. ($error)';
  }

  @override
  String captureFailedDetail(String error) {
    return 'Nie udało się użyć tego zdjęcia: $error';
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
  String autoCalibrationFailedReason(String reason) {
    return 'Kalibracja automatyczna nie powiodła się ($reason)';
  }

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
  String get recognizing => 'Rozpoznawanie…';

  @override
  String get recognitionFailed =>
      'Rozpoznanie nie powiodło się — dotknij, aby punktować';

  @override
  String recognitionFailedDetail(String error) {
    return 'Rozpoznanie nie powiodło się — $error (dotknij, aby punktować)';
  }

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
  String get adminConnectionTitle => 'Połączenie z usługą';

  @override
  String get adminEndpointLabel => 'Punkt końcowy usługi';

  @override
  String get adminTokenLabel => 'Token administratora';

  @override
  String get adminCheckConnection => 'Sprawdź połączenie';

  @override
  String adminServiceVersion(String version) {
    return 'Wersja usługi: $version';
  }

  @override
  String get adminNotConfigured =>
      'Najpierw ustaw punkt końcowy i token administratora';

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
  String adminActionFailed(String error) {
    return 'Działanie nie powiodło się: $error';
  }

  @override
  String get recognitionDataTitle => 'Dane rozpoznawania';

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
