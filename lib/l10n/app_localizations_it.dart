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
      'Hybrid (default): runs Peak and AI together and merges duplicate impacts, boosting consensus. Peak: disk-template matching. Holes: OpenCV where the native library is available, the pure-Dart engine elsewhere.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: the compact AnyUp-taught neural engine — experimental. Trained on synthetic faces; on real photos it trails the incumbent in the current proxy eval, so every proposal needs confirmation.';

  @override
  String get calibrationManual => 'Manuale';

  @override
  String get calibrationAuto => 'Auto';

  @override
  String get calibrationContour => 'Automatica';

  @override
  String get calibrationNeural => 'Neural';

  @override
  String get calibrationDescription =>
      'Manuale: tocca i quattro estremi dell\'anello esterno. Automatica: rileva gli anelli dalla foto; torna ai tocchi manuali quando il rilevamento non è abbastanza affidabile.';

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
  String get languageTitle => 'Lingua';

  @override
  String get languageLabel => 'Lingua';

  @override
  String get languageSystemDefault => 'Predefinita di sistema';

  @override
  String get developerModeTitle => 'Modalità sviluppatore';

  @override
  String get developerModeDescription =>
      'Gli errori mostrano la causa tecnica nell\'app e registrano le tracce nello stack nella console, e le soglie del rilevatore qui sotto diventano regolabili.';

  @override
  String get keepPhotosTitle => 'Mantieni le foto sul dispositivo';

  @override
  String get keepPhotosDescription =>
      'Le foto scattate vengono salvate su disco così da poterle esaminare e prelevare per il debug del riconoscimento. Senza questo interruttore — e senza il consenso alla condivisione dei dati — le foto restano solo in memoria e vengono eliminate alla chiusura dell\'app.';

  @override
  String get recordRecognitionTitle => 'Registra dati di riconoscimento';

  @override
  String get recordRecognitionDescription =>
      'Salva ogni sessione di riconoscimento — le proposte e le tue correzioni — in un file JSON locale accanto alla foto, per migliorare il riconoscimento. Mai caricato online; esportazione dal visualizzatore foto. Disattivato di default.';

  @override
  String contrastThresholdLabel(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return 'Soglia di contrasto dei fori: $valueString';
  }

  @override
  String scoreThresholdLabel(String value) {
    return 'Soglia punteggio forma Peak: $value';
  }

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
  String get firstRunHintTitle => 'Start your first session';

  @override
  String get firstRunHintAction => 'Start a session';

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
  String get fieldLetOff => 'Let-off';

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
  String get fieldTiller => 'Tiller';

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
  String get fieldSpine => 'Spine';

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
  String get freePractice => 'Allenamento libero';

  @override
  String get freePracticeHint =>
      'Qualsiasi faccia e distanza — volée di qualsiasi lunghezza';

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
  String captureFailedDetail(String error) {
    return 'Impossibile usare quella foto: $error';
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
  String autoCalibrationFailedReason(String reason) {
    return 'Calibrazione automatica non riuscita ($reason)';
  }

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
  String recognitionFailedDetail(String error) {
    return 'Riconoscimento non riuscito — $error (segna a mano)';
  }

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
  String get aboutAcknowledgement => 'With the support of Millennium Archers';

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
  String get taskASectionTitle => 'Impact detection';

  @override
  String get taskBSectionTitle => 'Face alignment';
}
