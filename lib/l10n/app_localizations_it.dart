// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get settingsTitle => 'Impostazioni';

  @override
  String get aboutTitle => 'Informazioni';

  @override
  String get versionTitle => 'Versione';

  @override
  String get sourceCodeTitle => 'Codice sorgente';

  @override
  String get engineDescription =>
      'Ibrido (predefinito): esegue Peak e IA insieme e unisce gli impatti duplicati, premiando il consenso. Peak: corrispondenza con disco-campione. Holes: OpenCV dove è disponibile la libreria nativa, il motore Dart puro altrove.';

  @override
  String get engineAiLabel => 'IA';

  @override
  String get engineAiDescription =>
      'IA: il compatto motore neurale addestrato con AnyUp — sperimentale. Addestrato su facce sintetiche; sulle foto reali è indietro rispetto al motore principale nella valutazione proxy attuale, quindi ogni proposta richiede conferma.';

  @override
  String get photoHelpTitle => 'Guida al punteggio su foto';

  @override
  String get photoHelpIntro =>
      'Il punteggio su foto è facoltativo. Il punteggio manuale funziona allo stesso modo, con o senza foto.';

  @override
  String get photoHelpAlignmentTitle => 'Allineamento della faccia';

  @override
  String get photoHelpAlignmentBody =>
      'Trova gli anelli del bersaglio nella foto, così i tocchi e gli impatti rilevati corrispondono al punteggio corretto. Se l\'allineamento automatico non è affidabile, tocca tu i quattro estremi degli anelli. Puoi ricalibrare in qualsiasi momento.';

  @override
  String get photoHelpImpactTitle => 'Rilevamento degli impatti';

  @override
  String get photoHelpImpactBody =>
      'Propone i fori delle frecce nella foto allineata. Confermi, sposti o ignori ogni proposta; nessun punteggio viene assegnato senza la tua conferma. Se il rilevamento non riesce, continua a segnare manualmente.';

  @override
  String get photoHelpManualTitle => 'Percorsi manuali';

  @override
  String get photoHelpManualBody =>
      'Il punteggio manuale, la calibrazione manuale e la correzione delle proposte sono percorsi supportati, non stati di errore.';

  @override
  String get photoHelpTechnicalTitle => 'Motori e modalità di allineamento';

  @override
  String get helpTooltip => 'Aiuto';

  @override
  String get unitsTitle => 'Unità';

  @override
  String get unitsImperial => 'Imperiali';

  @override
  String get unitsMetric => 'Metriche';

  @override
  String get unitsDescription =>
      'Come vengono mostrate le misure (attrezzatura: potenza, allungamento, …). I valori salvati non cambiano quando cambi sistema.';

  @override
  String get themeTitle => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Chiaro';

  @override
  String get themeDark => 'Scuro';

  @override
  String get themeDescription =>
      'L\'aspetto dell\'app: chiaro, scuro, o come da impostazione di sistema.';

  @override
  String get lensSizeTitle => 'Lente d\'ingrandimento';

  @override
  String get lensSizeSmall => 'Piccola';

  @override
  String get lensSizeMedium => 'Media';

  @override
  String get lensSizeLarge => 'Grande';

  @override
  String get lensSizeExtraLarge => 'Molto grande';

  @override
  String get lensSizeDescription =>
      'Quanto è grande il cerchio della lente quando piazzi le frecce con una pressione prolungata.';

  @override
  String get lensReadoutTitle => 'Anteprima punteggio';

  @override
  String get lensReadoutDescription =>
      'Mentre piazzi le frecce con la lente, mostra il punteggio che verrà registrato al rilascio.';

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
  String get languageTitle => 'Lingua';

  @override
  String get languageLabel => 'Lingua';

  @override
  String get languageSystemDefault => 'Predefinita di sistema';

  @override
  String get recordRecognitionTitle => 'Registra dati di riconoscimento';

  @override
  String get recordRecognitionDescription =>
      'Salva ogni sessione di riconoscimento — le proposte e le tue correzioni — in un file JSON locale accanto alla foto, per migliorare il riconoscimento. Mai caricato online; esportazione dal visualizzatore foto. Disattivato di default.';

  @override
  String get recognitionDataSectionTitle => 'Dati di riconoscimento';

  @override
  String get settingsTooltip => 'Impostazioni';

  @override
  String get newSessionTitle => 'Nuova sessione';

  @override
  String get newSessionSubtitle => 'Turni e allenamento libero';

  @override
  String get equipmentTitle => 'Attrezzatura';

  @override
  String get equipmentEmpty => 'Ancora nulla configurato';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profili',
      one: '$countString profilo',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statistiche';

  @override
  String get statsEmpty => 'Nessuna sessione valutata';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessioni',
      one: '$countString sessione',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Cronologia';

  @override
  String get noSessions => 'Ancora nessuna sessione';

  @override
  String get emptyHistorySubtitle =>
      'I tuoi turni e le tue sessioni di allenamento appariranno qui';

  @override
  String get lastSessionJustNow => 'ultima sessione adesso';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'ultima sessione $timeAgo fa';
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
    return '$count g';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count sett';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count m';
  }

  @override
  String timeAgoYears(int count) {
    return '$count a';
  }

  @override
  String get firstRunHint =>
      'Inizia qui: scegli un turno, o l\'allenamento libero per tirare e basta.';

  @override
  String get firstRunHintTitle => 'Inizia la tua prima sessione';

  @override
  String get firstRunHintAction => 'Inizia una sessione';

  @override
  String get deleteSession => 'Elimina sessione';

  @override
  String get groupingStats => 'Statistiche di raggruppamento';

  @override
  String get delete => 'Elimina';

  @override
  String get historyResume => 'riprendi';

  @override
  String get historyIncomplete => 'Incompleta';

  @override
  String get historyPracticeOnly => 'Solo pratica';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString frecce';
  }

  @override
  String get deleteDialogTitle => 'Eliminare la sessione?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" verrà rimossa definitivamente, foto incluse.';
  }

  @override
  String get deleteEquipmentTitle => 'Eliminare l\'attrezzatura?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" verrà rimossa definitivamente.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessioni',
      one: '$countString sessione',
    );
    return '\"$name\" è stata usata in $_temp0. Quelle sessioni mantengono punteggi e date, mostrate senza tag di attrezzatura.';
  }

  @override
  String get cancel => 'Annulla';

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
    return 'media $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString frecce';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'con $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Raggruppamento — intera sessione';

  @override
  String get needPositions =>
      'Meno di due frecce posizionate. Segna toccando il bersaglio (o sulla foto della volée) per raccogliere le posizioni.';

  @override
  String get medianRadius => 'Raggio mediano';

  @override
  String get meanRadius => 'Raggio medio';

  @override
  String get extremeSpread => 'Apertura massima';

  @override
  String get groupCenter => 'Centro del gruppo';

  @override
  String offsetRight(String value) {
    return '$value cm a destra';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm a sinistra';
  }

  @override
  String offsetLow(String value) {
    return '$value cm in basso';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm in alto';
  }

  @override
  String get onCenter => 'sul centro';

  @override
  String get replaySession => 'Rivedi la sessione';

  @override
  String get faceViewPoints => 'Impatti';

  @override
  String get faceViewGrouping => 'Gruppo';

  @override
  String get faceViewDensity => 'Densità';

  @override
  String get densitySemantics =>
      'Densità degli impatti per bersaglio: più intenso l\'oro, più frecce cadono lì';

  @override
  String get densityModeOverall => 'Complessivo';

  @override
  String get densityModePerSpot => 'Per bersaglio';

  @override
  String get impactPatterns => 'Pattern di impatto';

  @override
  String get impactGroupByFaceDistance => 'Bersaglio e distanza';

  @override
  String get impactGroupByFace => 'Bersaglio';

  @override
  String spotCountLabel(int count) {
    return '$count bersagli';
  }

  @override
  String get untaggedEquipment => 'Senza attrezzatura';

  @override
  String get impactFirstHalf => 'Prima metà';

  @override
  String get impactSecondHalf => 'Seconda metà';

  @override
  String get noEquipment => 'Senza attrezzatura';

  @override
  String get perEnd => 'Per volée';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Volée $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediana $median cm · apertura $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Freccia $shownString di $totalString';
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
      'Raggruppamento mediano per volée. Tocca per saltare a una volée.';

  @override
  String get pause => 'Pausa';

  @override
  String get play => 'Riproduci';

  @override
  String get replayPosition => 'Posizione di riproduzione';

  @override
  String get targetFaceSemantics =>
      'Bersaglio. Tocca dove è arrivata la freccia per segnare il punteggio.';

  @override
  String get statsNoSessions => 'Ancora nessuna sessione valutata';

  @override
  String get statSessions => 'Sessioni';

  @override
  String get statArrows => 'Frecce';

  @override
  String get statAvgArrow => 'Media / freccia';

  @override
  String get avgByDistance => 'Media per freccia per distanza';

  @override
  String avgPerArrow(String value) {
    return 'media $value per freccia';
  }

  @override
  String get recognitionAccuracy => 'Precisione del riconoscimento';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% mantenute';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString mantenute · $correctedString corrette';
  }

  @override
  String get noArrowsYet => 'ancora nessuna freccia';

  @override
  String get addEquipment => 'Aggiungi attrezzatura';

  @override
  String get editEquipment => 'Modifica attrezzatura';

  @override
  String get showArchived => 'Mostra archiviate';

  @override
  String get noSpecs => 'Ancora nessuna specifica';

  @override
  String archivedName(String name) {
    return '$name (archiviata)';
  }

  @override
  String copyName(String name) {
    return '$name (copia)';
  }

  @override
  String get edit => 'Modifica';

  @override
  String get duplicate => 'Duplica';

  @override
  String get unarchive => 'Ripristina';

  @override
  String get archive => 'Archivia';

  @override
  String get save => 'Salva';

  @override
  String get fieldName => 'Nome';

  @override
  String get fieldType => 'Tipo';

  @override
  String get equipmentTypeRecurve => 'Ricurvo';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradizionale';

  @override
  String get equipmentTypeLongbow => 'Arco lungo';

  @override
  String get equipmentTypeHistorical => 'Storico';

  @override
  String get equipmentTypeHorsebow => 'Arco mongolo';

  @override
  String get equipmentTypeOther => 'Altro';

  @override
  String get sectionBow => 'Arco';

  @override
  String get sectionAccessories => 'Accessori';

  @override
  String get sectionSightMarks => 'Riferimenti di mira';

  @override
  String get sectionArrows => 'Frecce';

  @override
  String get sectionNotes => 'Note';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Fianchi';

  @override
  String get fieldBow => 'Arco';

  @override
  String get fieldCamType => 'Tipo di cam';

  @override
  String get fieldLetOff => 'Riduzione di carico';

  @override
  String get fieldConstruction => 'Costruzione';

  @override
  String get fieldMaterial => 'Materiale';

  @override
  String get fieldDrawWeight => 'Potenza';

  @override
  String get fieldDrawLength => 'Allungamento';

  @override
  String get fieldBraceHeight => 'Altezza corda (brace)';

  @override
  String get fieldTiller => 'Bilanciamento (tiller)';

  @override
  String get fieldStringMaterial => 'Materiale della corda';

  @override
  String get fieldStringStrands => 'Fili della corda';

  @override
  String get fieldNockingPoint => 'Punto di incocco';

  @override
  String get fieldSight => 'Mira';

  @override
  String get fieldStabilizers => 'Stabilizzatori';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Rest';

  @override
  String get fieldScope => 'Mirino';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Rilascio';

  @override
  String get fieldShaft => 'Asta';

  @override
  String get fieldSpine => 'Flessibilità (spine)';

  @override
  String get fieldCutLength => 'Lunghezza tagliata';

  @override
  String get fieldPointType => 'Tipo di punta';

  @override
  String get fieldPointWeight => 'Peso punta';

  @override
  String get fieldFletching => 'Impennaggio';

  @override
  String get fieldNocks => 'Nocche';

  @override
  String get fieldNotes => 'Note di messa a punto';

  @override
  String get fieldDistanceM => 'Distanza (m)';

  @override
  String get fieldElevation => 'Elevazione';

  @override
  String get fieldWindage => 'Deriva';

  @override
  String get fieldNote => 'Nota';

  @override
  String get removeSightMark => 'Rimuovi riferimento di mira';

  @override
  String get addSightMark => 'Aggiungi riferimento di mira';

  @override
  String get handednessRight => 'Destrorso';

  @override
  String get handednessLeft => 'Mancino';

  @override
  String get equipmentNameRequired => 'Inserisci un nome';

  @override
  String get validationNumber => 'Inserisci un numero';

  @override
  String get validationWholeNumber => 'Inserisci un numero intero';

  @override
  String get validationPositive => 'Deve essere maggiore di 0';

  @override
  String get validationLetOffRange => 'Inserisci un valore tra 0 e 100';

  @override
  String get validationSightMarkDistance => 'Inserisci la distanza';

  @override
  String get validationSightMarkElevation => 'Inserisci l’elevazione';

  @override
  String get sightMarkScaleHint => 'Lettura della scala';

  @override
  String get manageEquipment => 'Gestisci attrezzatura';

  @override
  String get noneOption => 'Nessuna';

  @override
  String get roundsTitle => 'Turni';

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

    return '$arrowsString frecce · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total frecce · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 zone';

  @override
  String get roundScoringX => 'anello X';

  @override
  String get roundScoringSixRing => '6 anelli, X';

  @override
  String get roundScoringField => '6–1, senza X';

  @override
  String get roundScoringThreeSpot => '3 spot, 10–6';

  @override
  String get roundScoringInnerTen => '10 interno = 10, oro esterno 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Il 720 all\'aperto internazionale: la prova di qualificazione sulle lunghe distanze del ricurvo.';

  @override
  String get roundFormatWa720Compound =>
      'Il 720 all\'aperto compound, con punteggi da 10 a 5 sulla faccia da 80 cm a sei anelli.';

  @override
  String get roundFormatWa720Barebow =>
      'Il 720 all\'aperto barebow: punteggi a dieci zone su 122 cm a 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Il round indoor da 18 m su facce verticali a tre spot; ogni spot vale da 10 a 6.';

  @override
  String get roundFormatWa18mCompound =>
      'Il round indoor compound: il 10 interno vale 10, il resto dell\'oro 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Qualificazione Kings of Archery per il ricurvo: tutto il giallo vale 10, con i due anelli interni che contano come X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Qualificazione Kings of Archery per il barebow, con il regolamento del ricurvo.';

  @override
  String get roundFormatKoa30Compound =>
      'Qualificazione Kings of Archery per il compound: X e anello del 10 valgono 10, l\'oro esterno 9.';

  @override
  String get freePractice => 'Allenamento libero';

  @override
  String get freePracticeHint =>
      'Qualsiasi faccia e distanza — volée di qualsiasi lunghezza';

  @override
  String get blankBale => 'Paglione vuoto';

  @override
  String get blankBaleHint =>
      'Messa a punto senza anelli — tocca gli impatti, osserva il gruppo';

  @override
  String get baleDiameterLabel => 'Paglione';

  @override
  String get nextEnd => 'Volée successiva';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Allenamento libero · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Volée di pratica prima del punteggio';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString frecce / volée di pratica';
  }

  @override
  String get arrowsPerEndLabel => 'Frecce per volée';

  @override
  String get lineBreakerTitle => 'Punteggio a tocco di linea';

  @override
  String get lineBreakerDescription =>
      'Regole WA: un\'asta che tocca una linea riceve il punteggio superiore. Disattivato, si punteggia strettamente per la punta della freccia.';

  @override
  String get xRingTitle => 'Anello X (dieci interno)';

  @override
  String get xRingDescription =>
      'Conta le frecce nel dieci interno come X. Segue la faccia: la World Archery stampa l\'anello X solo sulle facce da 122/80 cm.';

  @override
  String get autoBeginTitle => 'Avvia il punteggio automaticamente';

  @override
  String get autoBeginDescription =>
      'Dopo le serie di allenamento previste, la domanda del cambio bersagli avvia il turno da sola';

  @override
  String get start => 'Avvia';

  @override
  String get distanceLabel => 'Distanza';

  @override
  String get faceLabel => 'Faccia';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Volée di pratica $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Volée di pratica $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — pratica';
  }

  @override
  String get notScored => 'non valutata';

  @override
  String get practiceNote =>
      'Le frecce di pratica vengono registrate ma non contano mai nel punteggio del turno.';

  @override
  String get beginScoring => 'Inizia il punteggio';

  @override
  String get keepPracticing => 'Continua ad allenarti';

  @override
  String get facesChangedTitle => 'Facce cambiate dopo la pratica?';

  @override
  String get facesChangedBody =>
      'Le frecce di pratica lasciano fori. Se le facce sono state cambiate, i fori della pratica vengono dimenticati; altrimenti contano come fori noti per il punteggio su foto.';

  @override
  String get sameFaces => 'Stesse facce';

  @override
  String get changed => 'Cambiate';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Volée $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Aggiungi foto della volée';

  @override
  String get photoAttachedTooltip =>
      'Foto della volée (tocca per vedere o rifare)';

  @override
  String get photoReplacedNote =>
      'Foto sostituita — i punti della volata restano';

  @override
  String get cameraPermissionMessage =>
      'Per fotografare le volate serve l\'accesso alla fotocamera — consentilo nelle Impostazioni e torna, oppure annulla e scegli una foto dalla galleria';

  @override
  String get captureInAppUnavailable =>
      'Fotocamera integrata non disponibile — si usa quella di sistema';

  @override
  String get switchToPad => 'Passa alla tastiera';

  @override
  String get switchToTarget => 'Passa al bersaglio';

  @override
  String get captureFailedPlain =>
      'Impossibile usare quella foto — non è stato salvato nulla.';

  @override
  String captureFailedHeic(String error) {
    return 'Impossibile usare quella foto: formato non supportato — la piattaforma non ha potuto convertirla in JPEG (un HEIC che questo dispositivo non sa decodificare?). ($error)';
  }

  @override
  String get viewPhoto => 'Vedi foto';

  @override
  String get scoreOnPhoto => 'Segna su questa foto';

  @override
  String get retakePhoto => 'Rifai con la fotocamera';

  @override
  String get takePhoto => 'Scatta foto';

  @override
  String get chooseFromGallery => 'Scegli dalla galleria';

  @override
  String get noRunRecords =>
      'Nessun dato di riconoscimento registrato per questa foto';

  @override
  String get recognitionRuns => 'Sessioni di riconoscimento';

  @override
  String get shareRunRecords => 'Condividi dati di riconoscimento';

  @override
  String get close => 'Chiudi';

  @override
  String get newPaperFromNextEnd => 'Nuovo foglio dalla prossima volée';

  @override
  String get newPaperDialogTitle => 'Nuovo foglio dalla prossima volée?';

  @override
  String get newPaperDialogBody =>
      'Il tracciamento dei fori si azzera: le frecce sul foglio nuovo non corrispondono più ai fori precedenti. Le frecce già nella volée in corso restano sul foglio vecchio.';

  @override
  String get markNewPaper => 'Segna foglio nuovo';

  @override
  String get endSession => 'Termina sessione';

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
  String get sessionActionsTooltip => 'Azioni della sessione';

  @override
  String get undoLastArrow => 'Annulla ultima freccia';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Fallo per doppio spot: era $notation, vale M';
  }

  @override
  String wasLabel(String notation) {
    return 'era $notation';
  }

  @override
  String get statTotal => 'Totale';

  @override
  String get statAvg => 'Media';

  @override
  String get statSpread => 'Apertura';

  @override
  String statSpreadCm(String value) {
    return 'apertura $value cm';
  }

  @override
  String get noEndsYet => 'Ancora nessuna volée';

  @override
  String get roundComplete => 'Turno completato';

  @override
  String avgGroupSpread(String value) {
    return 'apertura media del gruppo $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'con $name';
  }

  @override
  String get arrowValues => 'Valori delle frecce';

  @override
  String get restartRound => 'Ricomincia il turno';

  @override
  String get newPersonalBest => 'Nuovo record personale';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Record personale $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Pareggia il tuo record — avanti allo spareggio';

  @override
  String get tiesBehindOnCountback =>
      'Pareggia il tuo record — indietro allo spareggio';

  @override
  String get tiesEqualByCountback =>
      'Pareggia il tuo record — pari allo spareggio';

  @override
  String get autoCalibrationUnavailable =>
      'Calibrazione automatica non disponibile';

  @override
  String get autoCalibrationFailed => 'Calibrazione automatica non riuscita';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — tocca i quattro estremi degli anelli';
  }

  @override
  String get calibrationInvalidPoints =>
      'Quei punti non definiscono una faccia — tocca di nuovo i quattro estremi degli anelli';

  @override
  String get recalibrate => 'ricalibra';

  @override
  String get looksLikeSpotFace => 'Sembra un bersaglio tri-spot';

  @override
  String get scoreWithoutPhoto => 'Segna senza la foto';

  @override
  String get ringsDontMatch =>
      'Gli anelli non corrispondono a questo bersaglio';

  @override
  String get selectionQuestion => 'Quale bersaglio? Tocca quello giusto';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Seleziona il bersaglio $numberString';
  }

  @override
  String get recognizing => 'Riconoscimento…';

  @override
  String get recognitionFailed => 'Riconoscimento non riuscito — segna a mano';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString frecce mancanti — tocca dove sono andate',
      one: '$countString freccia mancante — tocca dove è andata',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Calibrazione…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tocca il bordo $edge dell\'anello esterno ($indexString di $totalString)';
  }

  @override
  String get edgeTop => 'superiore';

  @override
  String get edgeRight => 'destro';

  @override
  String get edgeBottom => 'inferiore';

  @override
  String get edgeLeft => 'sinistro';

  @override
  String get dataSectionTitle => 'Dati';

  @override
  String get exportDataTitle => 'Esporta dati';

  @override
  String get exportDataDescription =>
      'Un archivio con tutte le sessioni, foto e registrazioni di riconoscimento, salvato tramite la condivisione. Le impostazioni dell\'app non sono incluse.';

  @override
  String get importDataTitle => 'Importa dati';

  @override
  String get importDataDescription =>
      'Ripristina un\'esportazione, sostituendo tutto ciò che è salvato su questo dispositivo. Le impostazioni dell\'app non vengono toccate.';

  @override
  String get importConfirmTitle => 'Sostituire tutti i dati?';

  @override
  String get importConfirmBody =>
      'Il backup sostituisce ogni sessione, foto e profilo attrezzatura su questo dispositivo. Non si può annullare.';

  @override
  String get importConfirmAction => 'Sostituisci';

  @override
  String get importSuccess => 'Backup ripristinato';

  @override
  String exportFailed(String error) {
    return 'Esportazione non riuscita: $error';
  }

  @override
  String importFailed(String error) {
    return 'Importazione non riuscita: $error';
  }

  @override
  String get importNotBackup => 'Quel file non è un backup di Upshot';

  @override
  String get importNewerSchema =>
      'Il backup viene da una versione più recente dell\'app — aggiorna prima l\'app';

  @override
  String get importCorrupt => 'Il backup è danneggiato';

  @override
  String get importSessionActive =>
      'Termina la sessione in corso prima di importare';

  @override
  String get adminTitle => 'Amministrazione';

  @override
  String get adminDescription =>
      'Strumenti dell\'operatore del servizio di raccolta: codici di registrazione, richieste in attesa, promozione dei dispositivi';

  @override
  String adminPendingCount(Object count) {
    return '$count richieste di registrazione in attesa';
  }

  @override
  String get adminConnectionTitle => 'Connessione al servizio';

  @override
  String get adminEndpointLabel => 'Endpoint del servizio';

  @override
  String get adminTokenLabel => 'Token amministratore';

  @override
  String get adminSecretLabel => 'Segreto di promozione';

  @override
  String get adminSecretHint =>
      'Dalla promozione di questo dispositivo — la sua firma più questo segreto aprono l\'interfaccia admin';

  @override
  String get adminCheckConnection => 'Verifica connessione';

  @override
  String adminServiceVersion(String version) {
    return 'Versione del servizio: $version';
  }

  @override
  String get adminNotConfigured =>
      'Imposta prima l\'endpoint e una credenziale admin — il token o il segreto di promozione di questo dispositivo';

  @override
  String get adminBadEndpoint => 'L\'endpoint non è un URL valido';

  @override
  String get endpointInsecure =>
      'L\'endpoint deve usare https — http semplice solo per localhost';

  @override
  String get adminCodesTitle => 'Codici di registrazione';

  @override
  String get adminMintCodes => 'Genera codici';

  @override
  String adminCodeExpires(String date) {
    return 'Valido fino al $date';
  }

  @override
  String get adminCopyCode => 'Copia codice';

  @override
  String get adminCodeCopied => 'Codice copiato';

  @override
  String get adminPendingTitle => 'Richieste in attesa';

  @override
  String get adminPendingEmpty =>
      'Nessuna richiesta in attesa. Aggiorna per ricontrollare.';

  @override
  String adminPendingSince(String date) {
    return 'Richiesta il $date';
  }

  @override
  String get adminRefresh => 'Aggiorna';

  @override
  String get adminApprove => 'Approva';

  @override
  String get adminReject => 'Rifiuta';

  @override
  String get adminPromoteTitle => 'Promuovi un dispositivo';

  @override
  String get adminPromoteDescription =>
      'Dai i diritti di amministratore a un dispositivo registrato tramite il suo device id';

  @override
  String get adminPromoteDeviceIdLabel => 'ID dispositivo';

  @override
  String get adminPromoteAction => 'Promuovi';

  @override
  String adminPromoted(String adminId) {
    return 'Promosso; id amministratore $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Segreto di promozione';

  @override
  String get adminPromotedSecretBody =>
      'Consegnalo al proprietario del dispositivo promosso: va nel campo Segreto di promozione della sua schermata admin e viene mostrato solo questa volta.';

  @override
  String get adminPromotedSecretCopy => 'Copia segreto';

  @override
  String get adminSecretCopied => 'Segreto copiato';

  @override
  String adminActionFailed(String error) {
    return 'Azione non riuscita: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Condividi i dati di riconoscimento';

  @override
  String get recognitionDataToggleDescription =>
      'Facoltativo — la schermata di consenso mostra esattamente cosa verrebbe inviato';

  @override
  String get consentPolicyLink => 'Informativa privacy completa';

  @override
  String get consentEnable => 'Attiva';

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
  String get aboutAuthorsTitle => 'Autori';

  @override
  String get aboutAcknowledgement => 'Con il supporto di Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licenza';

  @override
  String get aboutSupportTitle => 'Sostieni il progetto';

  @override
  String get enrollmentTitle => 'Registrazione';

  @override
  String get enrollmentDescription =>
      'Registra questo dispositivo nel programma dati di riconoscimento';

  @override
  String get enrollmentAppTokenLabel => 'Token dell\'app';

  @override
  String get enrollmentStatusTitle => 'Stato';

  @override
  String get enrollmentUnknown => 'Non ancora registrato';

  @override
  String get enrollmentEnrolled =>
      'Registrato — questo dispositivo può contribuire';

  @override
  String get enrollmentPending =>
      'In attesa di approvazione — decide l\'operatore';

  @override
  String get enrollmentRejected =>
      'Rifiutata — richiedi di nuovo o usa un codice';

  @override
  String get enrollmentExpired => 'Richiesta scaduta — riprova';

  @override
  String get enrollmentDead =>
      'Questa identità è stata eliminata dal servizio. L\'eliminazione è permanente: una nuova identità è l\'unica via d\'uscita.';

  @override
  String get enrollmentStartFresh => 'Ricomincia da zero';

  @override
  String get enrollmentCodeLabel => 'Codice di registrazione';

  @override
  String get enrollmentEnroll => 'Registra';

  @override
  String get enrollmentScan => 'Scansiona codice';

  @override
  String get enrollmentRequest => 'Richiedi accesso';

  @override
  String get enrollmentCheck => 'Verifica stato';

  @override
  String get enrollmentContact => 'Contatta l\'operatore';

  @override
  String get enrollmentPendingHint =>
      'Le richieste vengono esaminate a mano. Non viene raccolto né serve nulla di personale — l\'operatore vede solo l\'ID del dispositivo qui sopra.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Imposta prima l\'endpoint (schermata admin)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Inserisci prima il token dell\'app';

  @override
  String get enrollmentCodeRequired =>
      'Inserisci prima un codice di registrazione';

  @override
  String get qrScanTitle => 'Scansiona il codice di registrazione';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Connettersi a $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Questo codice di registrazione proviene da $host. I dati di tiro e le foto che contribuirai verranno inviati lì.';
  }

  @override
  String get enrollmentConfirmAction => 'Connetti';

  @override
  String get enrollmentQrUnsupported =>
      'Questo codice QR richiede una versione più recente dell\'app.';

  @override
  String get enrollmentAppTokenRefused =>
      'Il servizio ha rifiutato il token dell\'app. Se l\'hai inserito a mano, controllalo; altrimenti questa versione dell\'app è troppo vecchia — aggiornala.';

  @override
  String get dismissProposal => 'Scarta questa proposta';

  @override
  String proposalSemantics(String value) {
    return 'Proposta di freccia, valore $value — tocca per confermare';
  }

  @override
  String promotableSemantics(String value) {
    return 'Foro noto, valore $value — tocca per conteggiarlo in questa volata';
  }

  @override
  String get enrollmentDeleteData => 'Elimina i tuoi dati dal servizio';

  @override
  String get enrollmentDeleteDataDescription =>
      'Ogni dato di tiro e ogni foto caricata lascia il servizio per sempre; nulla su questo telefono viene toccato';

  @override
  String get enrollmentDeleteConfirmTitle => 'Eliminare tutto?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Tutti i dati di tiro e le foto caricati da questo dispositivo vengono eliminati dal servizio in modo permanente. Questo non afecta nulla di ciò che è salvato su questo telefono.';

  @override
  String get enrollmentDeleteConfirmAction => 'Elimina';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString oggetti eliminati dal servizio';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Tocca il bordo $edge dell\'anello esterno del bersaglio $spot ($index di $total)';
  }

  @override
  String get sheetSpotTop => 'in alto';

  @override
  String get sheetSpotMiddle => 'centrale';

  @override
  String get sheetSpotBottom => 'in basso';

  @override
  String get sheetSpotBottomLeft => 'in basso a sinistra';

  @override
  String get sheetSpotBottomRight => 'in basso a destra';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString bersagli posizionati dalla disposizione del foglio',
      one: '$countString bersaglio posizionato dalla disposizione del foglio',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Rilevamento degli impatti';

  @override
  String get sessionReflectionTitle => 'Riflessione sessione';

  @override
  String get sessionReflectionAddButton => 'Aggiungi riflessione';

  @override
  String get sessionReflectionEditButton => 'Modifica riflessione';

  @override
  String get sessionReflectionViewButton => 'Visualizza riflessione';

  @override
  String get sessionReflectionOptionalNote =>
      'Tutti i campi di testo sono facoltativi.';

  @override
  String get reflectionFeelingTitle => 'Come ti sei sentito oggi?';

  @override
  String get reflectionFeelingGreat => 'Ottimo';

  @override
  String get reflectionFeelingGood => 'Bene';

  @override
  String get reflectionFeelingOkay => 'Nella media';

  @override
  String get reflectionFeelingBad => 'Male';

  @override
  String get reflectionFitnessTitle => 'Com’era la tua condizione / energia?';

  @override
  String get reflectionFitnessHigh => 'Alta';

  @override
  String get reflectionFitnessGood => 'Buona';

  @override
  String get reflectionFitnessLow => 'Bassa';

  @override
  String get reflectionFitnessExhausted => 'Esausto/a';

  @override
  String get reflectionFocusTitle =>
      'Su cosa ti sei concentrato principalmente?';

  @override
  String get reflectionFocusTechnique => 'Tecnica';

  @override
  String get reflectionFocusConsistency => 'Costanza';

  @override
  String get reflectionFocusMental => 'Concentrazione mentale';

  @override
  String get reflectionFocusScoring => 'Punteggio / prestazione';

  @override
  String get reflectionFocusPhysical => 'Allenamento fisico';

  @override
  String get reflectionFocusOther => 'Altro';

  @override
  String get reflectionFocusDetailsLabel => 'Dettagli del focus';

  @override
  String get reflectionProgressTitle => 'Hai fatto progressi?';

  @override
  String get reflectionProgressYes => 'Sì';

  @override
  String get reflectionProgressSome => 'In parte';

  @override
  String get reflectionProgressNo => 'No';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progresso: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Cosa è andato bene?';

  @override
  String get reflectionImprovedTitle => 'Cosa si potrebbe migliorare?';

  @override
  String get reflectionNotesTitle => 'Note';

  @override
  String get saveReflection => 'Salva riflessione';

  @override
  String get sessionReflectionLoadFailed =>
      'Impossibile caricare la riflessione.';

  @override
  String get sessionReflectionSaveFailed =>
      'Impossibile salvare la riflessione.';

  @override
  String get retry => 'Riprova';
}
