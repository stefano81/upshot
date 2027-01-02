// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get settingsTitle => 'Réglages';

  @override
  String get aboutTitle => 'À propos';

  @override
  String get versionTitle => 'Version';

  @override
  String get sourceCodeTitle => 'Code source';

  @override
  String get engineDescription =>
      'Hybride (par défaut) : exécute Peak et l’IA ensemble et fusionne les impacts en double, en renforçant le consensus. Peak : correspondance par disque-modèle. Holes : OpenCV lorsque la bibliothèque native est disponible, sinon le moteur Dart pur.';

  @override
  String get engineAiLabel => 'IA';

  @override
  String get engineAiDescription =>
      'IA : le moteur neuronal compact entraîné avec AnyUp — expérimental. Entraîné sur des blasons synthétiques ; sur les photos réelles, il reste derrière le moteur actuel dans l’évaluation proxy en cours, chaque proposition doit donc être confirmée.';

  @override
  String get photoHelpTitle => 'Aide au marquage photo';

  @override
  String get photoHelpIntro =>
      'Le marquage photo est facultatif. Le marquage manuel fonctionne de la même façon, avec ou sans photo.';

  @override
  String get photoHelpAlignmentTitle => 'Alignement du blason';

  @override
  String get photoHelpAlignmentBody =>
      'Repère les anneaux de la cible sur la photo afin que vos touchers et les impacts détectés correspondent au bon score. Si l’alignement automatique n’est pas assez fiable, touchez vous-même les quatre extrémités des anneaux. Vous pouvez recalibrer à tout moment.';

  @override
  String get photoHelpImpactTitle => 'Détection des impacts';

  @override
  String get photoHelpImpactBody =>
      'Propose les trous de flèches sur la photo alignée. Vous confirmez, déplacez ou écartez chaque proposition ; aucun score n’est enregistré sans votre confirmation. Si la détection échoue, continuez à marquer manuellement.';

  @override
  String get photoHelpManualTitle => 'Modes manuels';

  @override
  String get photoHelpManualBody =>
      'Le marquage manuel, le calibrage manuel et la correction des propositions sont des modes pris en charge, pas des états d’erreur.';

  @override
  String get photoHelpTechnicalTitle => 'Moteurs et modes d’alignement';

  @override
  String get helpTooltip => 'Aide';

  @override
  String get unitsTitle => 'Unités';

  @override
  String get unitsImperial => 'Impériales';

  @override
  String get unitsMetric => 'Métriques';

  @override
  String get unitsDescription =>
      'Comment les mesures sont affichées (matériel : puissance, allonge, …). Les valeurs enregistrées ne changent jamais quand vous basculez.';

  @override
  String get themeTitle => 'Thème';

  @override
  String get themeSystem => 'Système';

  @override
  String get themeLight => 'Clair';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeDescription =>
      'L\'apparence de l\'application : claire, sombre, ou selon le réglage du système.';

  @override
  String get lensSizeTitle => 'Loupe';

  @override
  String get lensSizeSmall => 'Petite';

  @override
  String get lensSizeMedium => 'Moyenne';

  @override
  String get lensSizeLarge => 'Grande';

  @override
  String get lensSizeExtraLarge => 'Très grande';

  @override
  String get lensSizeDescription =>
      'La taille du cercle de la loupe lorsque vous placez des flèches avec un appui long.';

  @override
  String get lensReadoutTitle => 'Aperçu du score';

  @override
  String get lensReadoutDescription =>
      'Lorsque vous placez des flèches avec la loupe, affiche le score qui sera enregistré au relâchement.';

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
  String get languageTitle => 'Langue';

  @override
  String get languageLabel => 'Langue';

  @override
  String get languageSystemDefault => 'Langue du système';

  @override
  String get recordRecognitionTitle =>
      'Enregistrer les données de reconnaissance';

  @override
  String get recordRecognitionDescription =>
      'Enregistre chaque passe de reconnaissance — les propositions et vos corrections — dans un fichier JSON local à côté de la photo, pour améliorer la reconnaissance. Jamais envoyé en ligne ; export depuis la visionneuse photos. Désactivé par défaut.';

  @override
  String get recognitionDataSectionTitle => 'Données de reconnaissance';

  @override
  String get settingsTooltip => 'Réglages';

  @override
  String get newSessionTitle => 'Nouvelle session';

  @override
  String get newSessionSubtitle => 'Tours et entraînement libre';

  @override
  String get equipmentTitle => 'Matériel';

  @override
  String get equipmentEmpty => 'Rien de configuré pour l\'instant';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profils',
      one: '$countString profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Statistiques';

  @override
  String get statsEmpty => 'Aucune session notée';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '$countString session',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Historique';

  @override
  String get noSessions => 'Aucune session pour l\'instant';

  @override
  String get emptyHistorySubtitle =>
      'Vos tours notés et vos séances d\'entraînement apparaîtront ici';

  @override
  String get lastSessionJustNow => 'dernière session à l\'instant';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'dernière session il y a $timeAgo';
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
    return '$count j';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count sem';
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
      'Commencez ici : choisissez un tour, ou l\'entraînement libre pour simplement tirer.';

  @override
  String get firstRunHintTitle => 'Commencez votre première session';

  @override
  String get firstRunHintAction => 'Commencer une session';

  @override
  String get deleteSession => 'Supprimer la session';

  @override
  String get groupingStats => 'Statistiques de groupement';

  @override
  String get delete => 'Supprimer';

  @override
  String get historyResume => 'reprendre';

  @override
  String get historyIncomplete => 'Incomplète';

  @override
  String get historyPracticeOnly => 'Pratique seule';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString flèches';
  }

  @override
  String get deleteDialogTitle => 'Supprimer la session ?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" sera supprimée définitivement, photos comprises.';
  }

  @override
  String get deleteEquipmentTitle => 'Supprimer le matériel ?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" sera supprimé définitivement.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessions',
      one: '$countString session',
    );
    return '\"$name\" a été utilisé dans $_temp0. Ces sessions conservent leurs scores et leurs dates, affichées sans étiquette de matériel.';
  }

  @override
  String get cancel => 'Annuler';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString pts';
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
    return 'moy. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flèches';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'avec $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Groupement — session entière';

  @override
  String get needPositions =>
      'Moins de deux flèches positionnées. Marquez en touchant la cible (ou sur la photo de la volée) pour collecter les positions.';

  @override
  String get medianRadius => 'Rayon médian';

  @override
  String get meanRadius => 'Rayon moyen';

  @override
  String get extremeSpread => 'Écart maximal';

  @override
  String get groupCenter => 'Centre du groupe';

  @override
  String offsetRight(String value) {
    return '$value cm à droite';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm à gauche';
  }

  @override
  String offsetLow(String value) {
    return '$value cm en bas';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm en haut';
  }

  @override
  String get onCenter => 'au centre';

  @override
  String get replaySession => 'Revoir la session';

  @override
  String get faceViewPoints => 'Impacts';

  @override
  String get faceViewGrouping => 'Regroupement';

  @override
  String get faceViewDensity => 'Densité';

  @override
  String get densitySemantics =>
      'Densité d\'impacts par blason : plus l\'or est soutenu, plus de flèches s\'y groupent';

  @override
  String get densityModeOverall => 'Global';

  @override
  String get densityModePerSpot => 'Par blason';

  @override
  String get impactPatterns => 'Répartition des impacts';

  @override
  String get impactGroupByFaceDistance => 'Blason et distance';

  @override
  String get impactGroupByFace => 'Blason';

  @override
  String spotCountLabel(int count) {
    return '$count blasons';
  }

  @override
  String get untaggedEquipment => 'Sans équipement';

  @override
  String get impactFirstHalf => 'Première moitié';

  @override
  String get impactSecondHalf => 'Seconde moitié';

  @override
  String get noEquipment => 'Sans équipement';

  @override
  String get perEnd => 'Par volée';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Volée $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'médiane $median cm · écart $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Flèche $shownString sur $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'médiane $value cm';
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
      'Groupement médian par volée. Touchez pour sauter à une volée.';

  @override
  String get pause => 'Pause';

  @override
  String get play => 'Lecture';

  @override
  String get replayPosition => 'Position de lecture';

  @override
  String get targetFaceSemantics =>
      'Cible. Touchez là où la flèche a touché pour la noter.';

  @override
  String get statsNoSessions => 'Aucune session notée pour l\'instant';

  @override
  String get statSessions => 'Sessions';

  @override
  String get statArrows => 'Flèches';

  @override
  String get statAvgArrow => 'Moy. / flèche';

  @override
  String get avgByDistance => 'Moyenne par flèche selon la distance';

  @override
  String avgPerArrow(String value) {
    return 'moy. $value par flèche';
  }

  @override
  String get recognitionAccuracy => 'Précision de la reconnaissance';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% gardées';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString gardées · $correctedString corrigées';
  }

  @override
  String get noArrowsYet => 'aucune flèche pour l\'instant';

  @override
  String get addEquipment => 'Ajouter du matériel';

  @override
  String get editEquipment => 'Modifier le matériel';

  @override
  String get showArchived => 'Montrer les archivés';

  @override
  String get noSpecs => 'Aucune fiche technique pour l\'instant';

  @override
  String archivedName(String name) {
    return '$name (archivé)';
  }

  @override
  String copyName(String name) {
    return '$name (copie)';
  }

  @override
  String get edit => 'Modifier';

  @override
  String get duplicate => 'Dupliquer';

  @override
  String get unarchive => 'Désarchiver';

  @override
  String get archive => 'Archiver';

  @override
  String get save => 'Enregistrer';

  @override
  String get fieldName => 'Nom';

  @override
  String get fieldType => 'Type';

  @override
  String get equipmentTypeRecurve => 'Recurve';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Arc nu';

  @override
  String get equipmentTypeTraditional => 'Traditionnel';

  @override
  String get equipmentTypeLongbow => 'Arc long';

  @override
  String get equipmentTypeHistorical => 'Historique';

  @override
  String get equipmentTypeHorsebow => 'Arc mongol';

  @override
  String get equipmentTypeOther => 'Autre';

  @override
  String get sectionBow => 'Arc';

  @override
  String get sectionAccessories => 'Accessoires';

  @override
  String get sectionSightMarks => 'Repères de visée';

  @override
  String get sectionArrows => 'Flèches';

  @override
  String get sectionNotes => 'Notes';

  @override
  String get fieldRiser => 'Poignée';

  @override
  String get fieldLimbs => 'Branches';

  @override
  String get fieldBow => 'Arc';

  @override
  String get fieldCamType => 'Type de poulies';

  @override
  String get fieldLetOff => 'Let-off (réduction)';

  @override
  String get fieldConstruction => 'Construction';

  @override
  String get fieldMaterial => 'Matériau';

  @override
  String get fieldDrawWeight => 'Puissance';

  @override
  String get fieldDrawLength => 'Allonge';

  @override
  String get fieldBraceHeight => 'Band';

  @override
  String get fieldTiller => 'Tiller (réglage)';

  @override
  String get fieldStringMaterial => 'Matériau de la corde';

  @override
  String get fieldStringStrands => 'Brins de la corde';

  @override
  String get fieldNockingPoint => 'Point d\'encochage';

  @override
  String get fieldSight => 'Viseur';

  @override
  String get fieldStabilizers => 'Stabilisateurs';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Bouton Berger';

  @override
  String get fieldArrowRest => 'Repose-flèche';

  @override
  String get fieldScope => 'Lunette';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Décocheur';

  @override
  String get fieldShaft => 'Tube';

  @override
  String get fieldSpine => 'Spine (rigidité)';

  @override
  String get fieldCutLength => 'Longueur coupée';

  @override
  String get fieldPointType => 'Type de pointe';

  @override
  String get fieldPointWeight => 'Poids de pointe';

  @override
  String get fieldFletching => 'Empennage';

  @override
  String get fieldNocks => 'Encoches';

  @override
  String get fieldNotes => 'Notes de réglage';

  @override
  String get fieldDistanceM => 'Distance (m)';

  @override
  String get fieldElevation => 'Élévation';

  @override
  String get fieldWindage => 'Dérive';

  @override
  String get fieldNote => 'Note';

  @override
  String get removeSightMark => 'Supprimer le repère de visée';

  @override
  String get addSightMark => 'Ajouter un repère de visée';

  @override
  String get handednessRight => 'Droitier';

  @override
  String get handednessLeft => 'Gaucher';

  @override
  String get equipmentNameRequired => 'Entrez un nom';

  @override
  String get validationNumber => 'Entrez un nombre';

  @override
  String get validationWholeNumber => 'Entrez un nombre entier';

  @override
  String get validationPositive => 'Doit être supérieur à 0';

  @override
  String get validationLetOffRange => 'Entrez une valeur entre 0 et 100';

  @override
  String get validationSightMarkDistance => 'Entrez la distance';

  @override
  String get validationSightMarkElevation => 'Entrez l’élévation';

  @override
  String get sightMarkScaleHint => 'Lecture de l’échelle';

  @override
  String get manageEquipment => 'Gérer le matériel';

  @override
  String get noneOption => 'Aucun';

  @override
  String get roundsTitle => 'Tours';

  @override
  String get outdoorGroup => 'Extérieur';

  @override
  String get indoorGroup => 'Intérieur';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString flèches · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total flèches · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 zones';

  @override
  String get roundScoringX => 'anneau X';

  @override
  String get roundScoringSixRing => '6 anneaux, X';

  @override
  String get roundScoringField => '6–1, sans X';

  @override
  String get roundScoringThreeSpot => '3 spots, 10–6';

  @override
  String get roundScoringInnerTen => '10 intérieur = 10, or extérieur 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Le 720 extérieur international : l’épreuve de qualification longue distance en recurve.';

  @override
  String get roundFormatWa720Compound =>
      'Le 720 extérieur en compound, avec un score de 10 à 5 sur le blason de 80 cm à six anneaux.';

  @override
  String get roundFormatWa720Barebow =>
      'Le 720 extérieur en barebow : score à dix zones sur 122 cm à 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Le tour en salle de 18 m sur blasons verticaux à trois spots ; chaque spot compte de 10 à 6.';

  @override
  String get roundFormatWa18mCompound =>
      'Le tour en salle compound : le 10 intérieur vaut 10, le reste de l’or 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Qualification Kings of Archery en recurve : tout le jaune compte 10, les deux anneaux intérieurs comptant comme X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Qualification Kings of Archery en barebow, avec le règlement recurve.';

  @override
  String get roundFormatKoa30Compound =>
      'Qualification Kings of Archery en compound : X et l’anneau des 10 valent 10, l’or extérieur 9.';

  @override
  String get freePractice => 'Entraînement libre';

  @override
  String get freePracticeHint =>
      'N\'importe quel blason et distance — volées de toute taille';

  @override
  String get blankBale => 'Blank bale';

  @override
  String get blankBaleHint =>
      'Réglage sans anneaux — touchez les impacts, observez le groupement';

  @override
  String get baleDiameterLabel => 'Paille';

  @override
  String get nextEnd => 'Volée suivante';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Entraînement libre · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Volées d\'échauffement avant le score';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flèches / volée d\'échauffement';
  }

  @override
  String get arrowsPerEndLabel => 'Flèches par volée';

  @override
  String get lineBreakerTitle => 'Comptage ligne touchée';

  @override
  String get lineBreakerDescription =>
      'Règles WA : un tube touchant une ligne reçoit la valeur supérieure. Désactivé, on compte strictement sur la pointe de la flèche.';

  @override
  String get xRingTitle => 'Anneau X (dix central)';

  @override
  String get xRingDescription =>
      'Compte les flèches dans le dix central comme X. Suit la cible par défaut : la World Archery n\'imprime l\'anneau X que sur les cibles de 122/80 cm.';

  @override
  String get autoBeginTitle => 'Démarrer le score automatiquement';

  @override
  String get autoBeginDescription =>
      'Après les volées d\'échauffement prévues, la question du changement de blason lance la série toute seule';

  @override
  String get start => 'Démarrer';

  @override
  String get distanceLabel => 'Distance';

  @override
  String get faceLabel => 'Blason';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Volée d\'échauffement $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Volée d\'échauffement $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — échauffement';
  }

  @override
  String get notScored => 'non comptée';

  @override
  String get practiceNote =>
      'Les flèches d\'échauffement sont enregistrées mais ne comptent jamais dans le score du tour.';

  @override
  String get beginScoring => 'Commencer le score';

  @override
  String get keepPracticing => 'Continuer l\'échauffement';

  @override
  String get facesChangedTitle => 'Blasons changés après l\'échauffement ?';

  @override
  String get facesChangedBody =>
      'Les flèches d\'échauffement laissent des trous. Si les blasons ont été changés, les trous d\'échauffement sont oubliés ; sinon ils comptent comme trous connus pour le score sur photo.';

  @override
  String get sameFaces => 'Mêmes blasons';

  @override
  String get changed => 'Changés';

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
  String get addPhotoTooltip => 'Ajouter la photo de la volée';

  @override
  String get photoAttachedTooltip =>
      'Photo de la volée (touchez pour voir ou reprendre)';

  @override
  String get photoReplacedNote =>
      'Photo remplacée — les points de la volée sont conservés';

  @override
  String get cameraPermissionMessage =>
      'Photographier les volées nécessite l\'accès à l’appareil photo — autorisez-le dans Réglages et revenez, ou annulez et choisissez une photo dans la galerie';

  @override
  String get captureInAppUnavailable =>
      'Appareil photo intégré indisponible — utilisation de l’appareil du système';

  @override
  String get switchToPad => 'Passer au pavé de saisie';

  @override
  String get switchToTarget => 'Passer à la cible';

  @override
  String get captureFailedPlain =>
      'Impossible d\'utiliser cette photo — rien n\'a été enregistré.';

  @override
  String captureFailedHeic(String error) {
    return 'Impossible d\'utiliser cette photo : format non pris en charge — la plateforme n\'a pas pu la convertir en JPEG (un HEIC que cet appareil ne peut pas décoder ?). ($error)';
  }

  @override
  String get viewPhoto => 'Voir la photo';

  @override
  String get scoreOnPhoto => 'Marquer sur cette photo';

  @override
  String get retakePhoto => 'Reprendre avec l\'appareil photo';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get chooseFromGallery => 'Choisir dans la galerie';

  @override
  String get noRunRecords =>
      'Aucune donnée de reconnaissance enregistrée pour cette photo';

  @override
  String get recognitionRuns => 'Passes de reconnaissance';

  @override
  String get shareRunRecords => 'Partager les données de reconnaissance';

  @override
  String get close => 'Fermer';

  @override
  String get newPaperFromNextEnd => 'Nouveau blason à la prochaine volée';

  @override
  String get newPaperDialogTitle => 'Nouveau blason à la prochaine volée ?';

  @override
  String get newPaperDialogBody =>
      'Le suivi des trous repart de zéro : les flèches sur le blason neuf ne correspondent plus aux trous d\'avant. Les flèches déjà dans la volée en cours restent sur l\'ancien blason.';

  @override
  String get markNewPaper => 'Marquer le blason neuf';

  @override
  String get endSession => 'Terminer la session';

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
  String get sessionActionsTooltip => 'Actions de session';

  @override
  String get undoLastArrow => 'Annuler la dernière flèche';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Manqué pour spot doublé : était $notation, vaut M';
  }

  @override
  String wasLabel(String notation) {
    return 'était $notation';
  }

  @override
  String get statTotal => 'Total';

  @override
  String get statAvg => 'Moy.';

  @override
  String get statSpread => 'Écart';

  @override
  String statSpreadCm(String value) {
    return 'écart $value cm';
  }

  @override
  String get noEndsYet => 'Aucune volée pour l\'instant';

  @override
  String get roundComplete => 'Tour terminé';

  @override
  String avgGroupSpread(String value) {
    return 'écart moyen du groupe $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'avec $name';
  }

  @override
  String get arrowValues => 'Valeurs des flèches';

  @override
  String get restartRound => 'Recommencer le tour';

  @override
  String get newPersonalBest => 'Nouveau record personnel';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Record personnel $totalString';
  }

  @override
  String get tiesAheadOnCountback => 'Égale votre record — devant au départage';

  @override
  String get tiesBehindOnCountback =>
      'Égale votre record — derrière au départage';

  @override
  String get tiesEqualByCountback =>
      'Égale votre record — égalité au départage';

  @override
  String get autoCalibrationUnavailable => 'Calibrage automatique indisponible';

  @override
  String get autoCalibrationFailed => 'Calibrage automatique échoué';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — touchez les quatre extrémités des anneaux';
  }

  @override
  String get calibrationInvalidPoints =>
      'Ces points ne définissent pas un blason — touchez à nouveau les quatre extrémités des anneaux';

  @override
  String get recalibrate => 'recalibrer';

  @override
  String get looksLikeSpotFace => 'Cela ressemble à une cible trispot';

  @override
  String get scoreWithoutPhoto => 'Compter sans la photo';

  @override
  String get ringsDontMatch => 'Les anneaux ne correspondent pas à cette cible';

  @override
  String get selectionQuestion => 'Quelle cible ? Touchez celle qui correspond';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Sélectionner la cible $numberString';
  }

  @override
  String get recognizing => 'Reconnaissance…';

  @override
  String get recognitionFailed => 'Reconnaissance échouée — marquez à la main';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString flèches manquantes — touchez où elles sont allées',
      one: '$countString flèche manquante — touchez où elle est allée',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Calibrage…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Touchez le bord $edge de l\'anneau extérieur ($indexString sur $totalString)';
  }

  @override
  String get edgeTop => 'supérieur';

  @override
  String get edgeRight => 'droit';

  @override
  String get edgeBottom => 'inférieur';

  @override
  String get edgeLeft => 'gauche';

  @override
  String get dataSectionTitle => 'Données';

  @override
  String get exportDataTitle => 'Exporter les données';

  @override
  String get exportDataDescription =>
      'Une archive avec toutes les sessions, photos et enregistrements de reconnaissance, enregistrée via le partage. Les réglages de l\'app ne sont pas inclus.';

  @override
  String get importDataTitle => 'Importer des données';

  @override
  String get importDataDescription =>
      'Restaure un export, en remplaçant tout ce qui est stocké sur cet appareil. Les réglages de l\'app restent intacts.';

  @override
  String get importConfirmTitle => 'Remplacer toutes les données ?';

  @override
  String get importConfirmBody =>
      'La sauvegarde remplace chaque session, photo et profil de matériel sur cet appareil. Impossible d\'annuler.';

  @override
  String get importConfirmAction => 'Remplacer';

  @override
  String get importSuccess => 'Sauvegarde restaurée';

  @override
  String exportFailed(String error) {
    return 'Échec de l\'export : $error';
  }

  @override
  String importFailed(String error) {
    return 'Échec de l\'import : $error';
  }

  @override
  String get importNotBackup => 'Ce fichier n\'est pas une sauvegarde Upshot';

  @override
  String get importNewerSchema =>
      'La sauvegarde vient d\'une version plus récente de l\'app — mettez l\'app à jour d\'abord';

  @override
  String get importCorrupt => 'La sauvegarde est endommagée';

  @override
  String get importSessionActive =>
      'Terminez la session en cours avant d\'importer';

  @override
  String get adminTitle => 'Administration';

  @override
  String get adminDescription =>
      'Outils de l\'opérateur du service de collecte : codes d\'inscription, demandes en attente, promotion des appareils';

  @override
  String adminPendingCount(Object count) {
    return '$count demandes d\'inscription en attente';
  }

  @override
  String get adminConnectionTitle => 'Connexion au service';

  @override
  String get adminEndpointLabel => 'Point de terminaison du service';

  @override
  String get adminTokenLabel => 'Jeton d\'administrateur';

  @override
  String get adminSecretLabel => 'Secret de promotion';

  @override
  String get adminSecretHint =>
      'De la promotion de cet appareil — sa signature plus ce secret ouvrent l\'interface d\'administration';

  @override
  String get adminCheckConnection => 'Vérifier la connexion';

  @override
  String adminServiceVersion(String version) {
    return 'Version du service : $version';
  }

  @override
  String get adminNotConfigured =>
      'D\'abord l\'endpoint et un identifiant d\'administration — le jeton ou le secret de promotion de cet appareil';

  @override
  String get adminBadEndpoint =>
      'Le point de terminaison n\'est pas une URL valide';

  @override
  String get endpointInsecure =>
      'Le point de terminaison doit utiliser https — http simple uniquement pour localhost';

  @override
  String get adminCodesTitle => 'Codes d\'inscription';

  @override
  String get adminMintCodes => 'Générer des codes';

  @override
  String adminCodeExpires(String date) {
    return 'Valable jusqu\'au $date';
  }

  @override
  String get adminCopyCode => 'Copier le code';

  @override
  String get adminCodeCopied => 'Code copié';

  @override
  String get adminPendingTitle => 'Demandes en attente';

  @override
  String get adminPendingEmpty =>
      'Aucune demande en attente. Actualisez pour revérifier.';

  @override
  String adminPendingSince(String date) {
    return 'Demandée le $date';
  }

  @override
  String get adminRefresh => 'Actualiser';

  @override
  String get adminApprove => 'Approuver';

  @override
  String get adminReject => 'Rejeter';

  @override
  String get adminPromoteTitle => 'Promouvoir un appareil';

  @override
  String get adminPromoteDescription =>
      'Donner les droits d\'administrateur à un appareil enregistré via son identifiant';

  @override
  String get adminPromoteDeviceIdLabel => 'Identifiant de l\'appareil';

  @override
  String get adminPromoteAction => 'Promouvoir';

  @override
  String adminPromoted(String adminId) {
    return 'Promu ; identifiant d\'administrateur $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Secret de promotion';

  @override
  String get adminPromotedSecretBody =>
      'Remets-le à la propriétaire de l\'appareil promu : il va dans le champ Secret de promotion de son écran d\'administration et n\'est affiché qu\'une seule fois.';

  @override
  String get adminPromotedSecretCopy => 'Copier le secret';

  @override
  String get adminSecretCopied => 'Secret copié';

  @override
  String adminActionFailed(String error) {
    return 'Échec de l\'action : $error';
  }

  @override
  String get recognitionDataToggleTitle =>
      'Partager les données de reconnaissance';

  @override
  String get recognitionDataToggleDescription =>
      'Facultatif — l\'écran de consentement montre exactement ce qui serait envoyé';

  @override
  String get consentPolicyLink => 'Politique de confidentialité complète';

  @override
  String get consentEnable => 'Activer';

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
  String get aboutAcknowledgement => 'Avec le soutien de Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licence';

  @override
  String get aboutSupportTitle => 'Soutenir le projet';

  @override
  String get enrollmentTitle => 'Inscription';

  @override
  String get enrollmentDescription =>
      'Inscrire cet appareil au programme de données de reconnaissance';

  @override
  String get enrollmentAppTokenLabel => 'Jeton de l\'application';

  @override
  String get enrollmentStatusTitle => 'État';

  @override
  String get enrollmentUnknown => 'Pas encore inscrit';

  @override
  String get enrollmentEnrolled => 'Inscrit — cet appareil peut contribuer';

  @override
  String get enrollmentPending =>
      'En attente d\'approbation — l\'opérateur décide';

  @override
  String get enrollmentRejected => 'Refusée — redemandez ou utilisez un code';

  @override
  String get enrollmentExpired => 'Demande expirée — réessayez';

  @override
  String get enrollmentDead =>
      'Cette identité a été supprimée du service. La suppression est définitive : une nouvelle identité est la seule issue.';

  @override
  String get enrollmentStartFresh => 'Repartir de zéro';

  @override
  String get enrollmentCodeLabel => 'Code d\'inscription';

  @override
  String get enrollmentEnroll => 'S\'inscrire';

  @override
  String get enrollmentScan => 'Scanner le code';

  @override
  String get enrollmentRequest => 'Demander l\'accès';

  @override
  String get enrollmentCheck => 'Vérifier l\'état';

  @override
  String get enrollmentContact => 'Contacter l\'opérateur';

  @override
  String get enrollmentPendingHint =>
      'Les demandes sont examinées à la main. Aucune donnée personnelle n\'est collectée ni nécessaire — l\'opérateur ne voit que l\'identifiant de l\'appareil ci-dessus.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Définissez d\'abord le point de terminaison (écran admin)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Saisissez d\'abord le jeton de l\'application';

  @override
  String get enrollmentCodeRequired =>
      'Saisissez d\'abord un code d\'inscription';

  @override
  String get qrScanTitle => 'Scanner le code d\'inscription';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Se connecter à $host ?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Ce code d\'inscription provient de $host. Les records de volées et les photos que vous contribuez y seront envoyés.';
  }

  @override
  String get enrollmentConfirmAction => 'Se connecter';

  @override
  String get enrollmentQrUnsupported =>
      'Ce code QR nécessite une version plus récente de l\'application.';

  @override
  String get enrollmentAppTokenRefused =>
      'Le service a refusé le jeton de l\'application. Si vous l\'avez saisi manuellement, vérifiez-le ; sinon cette version de l\'application est trop ancienne — mettez-la à jour.';

  @override
  String get dismissProposal => 'Rejeter cette proposition';

  @override
  String proposalSemantics(String value) {
    return 'Proposition de flèche, valeur $value — touchez pour confirmer';
  }

  @override
  String promotableSemantics(String value) {
    return 'Impact connu, valeur $value — touchez pour le compter dans cette volée';
  }

  @override
  String get enrollmentDeleteData => 'Supprimer vos données du service';

  @override
  String get enrollmentDeleteDataDescription =>
      'Chaque record de volée et chaque photo envoyée quitte le service pour de bon ; rien sur ce téléphone n\'est touché';

  @override
  String get enrollmentDeleteConfirmTitle => 'Tout supprimer ?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Tous les records de volées et les photos envoyés par cet appareil sont supprimés du service de façon permanente. Cela n\'affecte rien de ce qui est stocké sur ce téléphone.';

  @override
  String get enrollmentDeleteConfirmAction => 'Supprimer';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objets supprimés du service';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Touchez le bord $edge de l\'anneau extérieur de la cible $spot ($index sur $total)';
  }

  @override
  String get sheetSpotTop => 'du haut';

  @override
  String get sheetSpotMiddle => 'du milieu';

  @override
  String get sheetSpotBottom => 'du bas';

  @override
  String get sheetSpotBottomLeft => 'en bas à gauche';

  @override
  String get sheetSpotBottomRight => 'en bas à droite';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$countString cibles placées d\'après la disposition de la feuille',
      one: '$countString cible placée d\'après la disposition de la feuille',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Détection des impacts';

  @override
  String get sessionReflectionTitle => 'Réflexion de séance';

  @override
  String get sessionReflectionAddButton => 'Ajouter une réflexion';

  @override
  String get sessionReflectionEditButton => 'Modifier la réflexion';

  @override
  String get sessionReflectionViewButton => 'Voir la réflexion';

  @override
  String get sessionReflectionOptionalNote =>
      'Tous les champs de texte sont facultatifs.';

  @override
  String get reflectionFeelingTitle =>
      'Comment vous êtes-vous senti aujourd’hui ?';

  @override
  String get reflectionFeelingGreat => 'Excellent';

  @override
  String get reflectionFeelingGood => 'Bien';

  @override
  String get reflectionFeelingOkay => 'Moyen';

  @override
  String get reflectionFeelingBad => 'Mal';

  @override
  String get reflectionFitnessTitle =>
      'Comment était votre condition / énergie ?';

  @override
  String get reflectionFitnessHigh => 'Élevée';

  @override
  String get reflectionFitnessGood => 'Bonne';

  @override
  String get reflectionFitnessLow => 'Faible';

  @override
  String get reflectionFitnessExhausted => 'Épuisé(e)';

  @override
  String get reflectionFocusTitle =>
      'Sur quoi était portée votre attention principale ?';

  @override
  String get reflectionFocusTechnique => 'Technique';

  @override
  String get reflectionFocusConsistency => 'Régularité';

  @override
  String get reflectionFocusMental => 'Concentration mentale';

  @override
  String get reflectionFocusScoring => 'Score / performance';

  @override
  String get reflectionFocusPhysical => 'Préparation physique';

  @override
  String get reflectionFocusOther => 'Autre';

  @override
  String get reflectionFocusDetailsLabel => 'Détails de la concentration';

  @override
  String get reflectionProgressTitle => 'Avez-vous progressé ?';

  @override
  String get reflectionProgressYes => 'Oui';

  @override
  String get reflectionProgressSome => 'Un peu';

  @override
  String get reflectionProgressNo => 'Non';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progression : $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Qu’est-ce qui a bien marché ?';

  @override
  String get reflectionImprovedTitle =>
      'Qu’est-ce qui pourrait être amélioré ?';

  @override
  String get reflectionNotesTitle => 'Notes';

  @override
  String get saveReflection => 'Enregistrer la réflexion';

  @override
  String get sessionReflectionLoadFailed =>
      'Impossible de charger la réflexion.';

  @override
  String get sessionReflectionSaveFailed =>
      'Impossible d’enregistrer la réflexion.';

  @override
  String get retry => 'Réessayer';
}
