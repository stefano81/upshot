// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Modern Greek (`el`).
class AppLocalizationsEl extends AppLocalizations {
  AppLocalizationsEl([String locale = 'el']) : super(locale);

  @override
  String get settingsTitle => 'Ρυθμίσεις';

  @override
  String get aboutTitle => 'Σχετικά';

  @override
  String get versionTitle => 'Έκδοση';

  @override
  String get sourceCodeTitle => 'Πηγαίος κώδικας';

  @override
  String get engineDescription =>
      'Υβριδικό (προεπιλογή): εκτελεί Peak και AI μαζί και συγχωνεύει διπλές προσκρούσεις, ενισχύοντας τη συναίνεση. Peak: αντιστοίχιση με δίσκο προτύπου. Holes: OpenCV όπου υπάρχει η εγγενής βιβλιοθήκη, αλλιώς η μηχανή καθαρού Dart.';

  @override
  String get engineAiLabel => 'AI';

  @override
  String get engineAiDescription =>
      'AI: η συμπαγής νευρωνική μηχανή AnyUp — πειραματική. Εκπαιδευμένη σε συνθετικά πρόσωπα· σε πραγματικές φωτογραφίες υστερεί έναντι της υπάρχουσας λύσης στην τρέχουσα δοκιμαστική αξιολόγηση, γι\' αυτό κάθε πρόταση χρειάζεται επιβεβαίωση.';

  @override
  String get photoHelpTitle => 'Βοήθεια βαθμολόγησης με φωτογραφία';

  @override
  String get photoHelpIntro =>
      'Η βαθμολόγηση με φωτογραφία είναι προαιρετική. Η χειροκίνητη βαθμολόγηση λειτουργεί το ίδιο είτε χρησιμοποιείτε φωτογραφία είτε όχι.';

  @override
  String get photoHelpAlignmentTitle => 'Ευθυγράμμιση προσώπου';

  @override
  String get photoHelpAlignmentBody =>
      'Βρίσκει τους δακτυλίους του στόχου στη φωτογραφία ώστε τα πατήματά σας και τυχόν ανιχνευμένες προσκρούσεις να αντιστοιχούν στη σωστή βαθμολογία. Αν η αυτόματη ευθυγράμμιση δεν είναι σίγουρη, πατήστε εσείς τα τέσσερα άκρα των δακτυλίων. Μπορείτε να βαθμονομήσετε ξανά οποιαδήποτε στιγμή.';

  @override
  String get photoHelpImpactTitle => 'Ανίχνευση προσκρούσεων';

  @override
  String get photoHelpImpactBody =>
      'Προτείνει οπές βελών στην ευθυγραμμισμένη φωτογραφία. Επιβεβαιώνετε, μετακινείτε ή απορρίπτετε κάθε πρόταση· τίποτα δεν βαθμολογείται χωρίς την επιβεβαίωσή σας. Αν η ανίχνευση αποτύχει, συνεχίστε τη χειροκίνητη βαθμολόγηση.';

  @override
  String get photoHelpManualTitle => 'Χειροκίνητες διαδρομές';

  @override
  String get photoHelpManualBody =>
      'Η χειροκίνητη βαθμολόγηση, η χειροκίνητη βαθμονόμηση και η διόρθωση προτάσεων είναι υποστηριζόμενες διαδρομές, όχι καταστάσεις σφάλματος.';

  @override
  String get photoHelpTechnicalTitle => 'Μηχανές ανίχνευσης προσκρούσεων';

  @override
  String get helpTooltip => 'Βοήθεια';

  @override
  String get unitsTitle => 'Μονάδες';

  @override
  String get unitsImperial => 'Αυτοκρατορικές';

  @override
  String get unitsMetric => 'Μετρικές';

  @override
  String get unitsDescription =>
      'Πώς εμφανίζονται οι μετρήσεις (προδιαγραφές εξοπλισμού: βάρος έλξης, μήκος έλξης, …). Οι αποθηκευμένες τιμές δεν αλλάζουν ποτέ όταν αλλάζετε μονάδες.';

  @override
  String get themeTitle => 'Θέμα';

  @override
  String get themeSystem => 'Σύστημα';

  @override
  String get themeLight => 'Φωτεινό';

  @override
  String get themeDark => 'Σκοτεινό';

  @override
  String get themeDescription =>
      'Η εμφάνιση της εφαρμογής: φωτεινό, σκοτεινό ή σύμφωνα με τη ρύθμιση του συστήματος.';

  @override
  String get lensSizeTitle => 'Μεγεθυντικός φακός';

  @override
  String get lensSizeSmall => 'Μικρός';

  @override
  String get lensSizeMedium => 'Μεσαίος';

  @override
  String get lensSizeLarge => 'Μεγάλος';

  @override
  String get lensSizeExtraLarge => 'Πολύ μεγάλος';

  @override
  String get lensSizeDescription =>
      'Πόσο μεγάλος είναι ο κύκλος του μεγεθυντικού φακού κατά την τοποθέτηση βελών με παρατεταμένο πάτημα.';

  @override
  String get lensReadoutTitle => 'Προεπισκόπηση βαθμολογίας';

  @override
  String get lensReadoutDescription =>
      'Κατά την τοποθέτηση βελών με τον μεγεθυντικό φακό, εμφάνιση της βαθμολογίας που θα καταχωριστεί με το άφημα.';

  @override
  String get impactMarkerSizeTitle => 'Ισοδύναμο μέγεθος κορμού βέλους';

  @override
  String impactMarkerSizeValue(String value) {
    return '$value mm';
  }

  @override
  String get impactMarkerSizeDescription =>
      'Μέγεθος δείκτη πρόσκρουσης όταν ο εξοπλισμός της συνεδρίας δεν έχει μετρημένη διάμετρο βέλους. Συνήθη μεγέθη: 4, 5, 6 και 6,5 mm· μεγάλοι κορμοί αλουμινίου/κλειστού χώρου φτάνουν τα 10,7 mm.';

  @override
  String get impactMarkerSizeReset => 'Επαναφορά στα 6,0 mm';

  @override
  String get fieldArrowDiameter => 'Διάμετρος βέλους';

  @override
  String get languageTitle => 'Γλώσσα';

  @override
  String get languageLabel => 'Γλώσσα';

  @override
  String get languageSystemDefault => 'Προεπιλογή συστήματος';

  @override
  String get recordRecognitionTitle => 'Καταγραφή δεδομένων αναγνώρισης';

  @override
  String get recordRecognitionDescription =>
      'Αποθηκεύει κάθε εκτέλεση αναγνώρισης — τις προτάσεις και τις διορθώσεις σας — ως τοπικό συνοδό αρχείο JSON δίπλα στη φωτογραφία, για βελτίωση της αναγνώρισης. Δεν ανεβαίνει ποτέ· εξαγωγή από τον προβολέα φωτογραφιών. Ανενεργό από προεπιλογή.';

  @override
  String get recognitionDataSectionTitle => 'Δεδομένα αναγνώρισης';

  @override
  String get settingsTooltip => 'Ρυθμίσεις';

  @override
  String get newSessionTitle => 'Νέα συνεδρία';

  @override
  String get newSessionSubtitle => 'Γύροι και ελεύθερη εξάσκηση';

  @override
  String get equipmentTitle => 'Εξοπλισμός';

  @override
  String get equipmentEmpty => 'Δεν έχει ρυθμιστεί τίποτα ακόμη';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString προφίλ',
      one: '$countString προφίλ',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Στατιστικά';

  @override
  String get statsEmpty => 'Δεν υπάρχουν βαθμολογημένες συνεδρίες';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString συνεδρίες',
      one: '$countString συνεδρία',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Ιστορικό';

  @override
  String get noSessions => 'Δεν υπάρχουν συνεδρίες ακόμη';

  @override
  String get emptyHistorySubtitle =>
      'Οι βαθμολογημένοι γύροι και οι καταγραφές εξάσκησης θα εμφανίζονται εδώ';

  @override
  String get lastSessionJustNow => 'τελευταία συνεδρία μόλις τώρα';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'τελευταία συνεδρία πριν από $timeAgo';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count λεπ';
  }

  @override
  String timeAgoHours(int count) {
    return '$count ώ';
  }

  @override
  String timeAgoDays(int count) {
    return '$count η';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count εβδ';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count μήν';
  }

  @override
  String timeAgoYears(int count) {
    return '$count έτη';
  }

  @override
  String get firstRunHint =>
      'Ξεκινήστε εδώ: επιλέξτε γύρο ή ελεύθερη εξάσκηση για να ρίξετε απλώς βέλη.';

  @override
  String get firstRunHintTitle => 'Ξεκινήστε την πρώτη σας συνεδρία';

  @override
  String get firstRunHintAction => 'Έναρξη συνεδρίας';

  @override
  String get deleteSession => 'Διαγραφή συνεδρίας';

  @override
  String get groupingStats => 'Στατιστικά ομάδας';

  @override
  String get delete => 'Διαγραφή';

  @override
  String get historyResume => 'συνέχιση';

  @override
  String get historyIncomplete => 'Ημιτελής';

  @override
  String get historyPracticeOnly => 'Μόνο εξάσκηση';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString βέλη';
  }

  @override
  String get deleteDialogTitle => 'Διαγραφή συνεδρίας;';

  @override
  String deleteDialogBody(String title) {
    return 'Η \"$title\" θα αφαιρεθεί οριστικά, μαζί με τις φωτογραφίες.';
  }

  @override
  String get deleteEquipmentTitle => 'Διαγραφή εξοπλισμού;';

  @override
  String deleteEquipmentBody(String name) {
    return 'Ο \"$name\" θα αφαιρεθεί οριστικά.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString συνεδρίες',
      one: '$countString συνεδρία',
    );
    return 'Ο \"$name\" χρησιμοποιήθηκε σε $_temp0. Οι συνεδρίες αυτές διατηρούν τη βαθμολογία και τις ημερομηνίες τους και εμφανίζονται χωρίς ετικέτα εξοπλισμού.';
  }

  @override
  String get cancel => 'Ακύρωση';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString πόντοι';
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
    return 'μέσος όρος $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString βέλη';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'με $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Ομαδοποίηση — όλη η συνεδρία';

  @override
  String get needPositions =>
      'Λιγότερα από δύο βέλη με θέση. Βαθμολογήστε πατώντας τον στόχο (ή στη φωτογραφία της σειράς) για να συλλέξετε θέσεις.';

  @override
  String get medianRadius => 'Διάμεση ακτίνα';

  @override
  String get meanRadius => 'Μέση ακτίνα';

  @override
  String get extremeSpread => 'Μέγιστη διασπορά';

  @override
  String get groupCenter => 'Κέντρο ομάδας';

  @override
  String offsetRight(String value) {
    return '$value cm δεξιά';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm αριστερά';
  }

  @override
  String offsetLow(String value) {
    return '$value cm χαμηλότερα';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm ψηλότερα';
  }

  @override
  String get onCenter => 'στο κέντρο';

  @override
  String get replaySession => 'Αναπαραγωγή συνεδρίας';

  @override
  String get faceViewPoints => 'Πόντοι';

  @override
  String get faceViewGrouping => 'Ομαδοποίηση';

  @override
  String get faceViewDensity => 'Πυκνότητα';

  @override
  String get densitySemantics =>
      'Πυκνότητα προσκρούσεων ανά σποτ: όσο πιο βαθύ είναι το χρυσό, τόσο περισσότερα βέλη πέφτουν εκεί';

  @override
  String get densityModeOverall => 'Συνολικά';

  @override
  String get densityModePerSpot => 'Ανά σποτ';

  @override
  String get impactPatterns => 'Μοτίβα προσκρούσεων';

  @override
  String get impactGroupByFaceDistance => 'Πρόσωπο & απόσταση';

  @override
  String get impactGroupByFace => 'Πρόσωπο';

  @override
  String spotCountLabel(int count) {
    return '$count-σποτ';
  }

  @override
  String get untaggedEquipment => 'Χωρίς εξοπλισμό';

  @override
  String get impactFirstHalf => 'Πρώτο μισό';

  @override
  String get impactSecondHalf => 'Δεύτερο μισό';

  @override
  String get noEquipment => 'Χωρίς εξοπλισμό';

  @override
  String get perEnd => 'Ανά σειρά';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Σειρά $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'διάμεσος $median cm · διασπορά $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Βέλος $shownString από $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'διάμεσος $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Σποτ $indexString';
  }

  @override
  String spotShort(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Σ$indexString';
  }

  @override
  String get trendSemantics =>
      'Διάμεση ομαδοποίηση ανά σειρά. Πατήστε για μετάβαση σε μια σειρά.';

  @override
  String get pause => 'Παύση';

  @override
  String get play => 'Αναπαραγωγή';

  @override
  String get replayPosition => 'Θέση αναπαραγωγής';

  @override
  String get targetFaceSemantics =>
      'Πρόσωπο στόχου. Πατήστε όπου έπεσε το βέλος για βαθμολόγηση.';

  @override
  String get statsNoSessions => 'Δεν υπάρχουν βαθμολογημένες συνεδρίες ακόμη';

  @override
  String get statSessions => 'Συνεδρίες';

  @override
  String get statArrows => 'Βέλη';

  @override
  String get statAvgArrow => 'Μέσος όρος / βέλος';

  @override
  String get avgByDistance => 'Μέσος όρος ανά βέλος κατά απόσταση';

  @override
  String avgPerArrow(String value) {
    return 'μέσος όρος $value ανά βέλος';
  }

  @override
  String get recognitionAccuracy => 'Ακρίβεια αναγνώρισης';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% διατηρήθηκαν';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString διατηρήθηκαν · $correctedString διορθώθηκαν';
  }

  @override
  String get noArrowsYet => 'δεν υπάρχουν βέλη ακόμη';

  @override
  String get addEquipment => 'Προσθήκη εξοπλισμού';

  @override
  String get editEquipment => 'Επεξεργασία εξοπλισμού';

  @override
  String get showArchived => 'Εμφάνιση αρχειοθετημένων';

  @override
  String get noSpecs => 'Δεν υπάρχουν προδιαγραφές ακόμη';

  @override
  String archivedName(String name) {
    return '$name (αρχειοθετημένο)';
  }

  @override
  String copyName(String name) {
    return '$name (αντίγραφο)';
  }

  @override
  String get edit => 'Επεξεργασία';

  @override
  String get duplicate => 'Διπλότυπο';

  @override
  String get unarchive => 'Επαναφορά από αρχείο';

  @override
  String get archive => 'Αρχειοθέτηση';

  @override
  String get save => 'Αποθήκευση';

  @override
  String get fieldName => 'Όνομα';

  @override
  String get fieldType => 'Τύπος';

  @override
  String get equipmentTypeRecurve => 'Ολυμπιακό τόξο';

  @override
  String get equipmentTypeCompound => 'Σύνθετο τόξο';

  @override
  String get equipmentTypeBarebow => 'Γυμνό τόξο';

  @override
  String get equipmentTypeTraditional => 'Παραδοσιακό';

  @override
  String get equipmentTypeLongbow => 'Μακρύ τόξο';

  @override
  String get equipmentTypeHistorical => 'Ιστορικό';

  @override
  String get equipmentTypeHorsebow => 'Μογγολικό τόξο ιππέα';

  @override
  String get equipmentTypeOther => 'Άλλο';

  @override
  String get sectionBow => 'Τόξο';

  @override
  String get sectionAccessories => 'Αξεσουάρ';

  @override
  String get sectionSightMarks => 'Σημάδια σκόπευσης';

  @override
  String get sectionArrows => 'Βέλη';

  @override
  String get sectionNotes => 'Σημειώσεις';

  @override
  String get fieldRiser => 'Λαβή';

  @override
  String get fieldLimbs => 'Λάμες';

  @override
  String get fieldBow => 'Τόξο';

  @override
  String get fieldCamType => 'Τύπος τροχού';

  @override
  String get fieldLetOff => 'Μείωση βάρους';

  @override
  String get fieldConstruction => 'Κατασκευή';

  @override
  String get fieldMaterial => 'Υλικό';

  @override
  String get fieldDrawWeight => 'Βάρος έλξης';

  @override
  String get fieldDrawLength => 'Μήκος έλξης';

  @override
  String get fieldBraceHeight => 'Ύψος χορδής';

  @override
  String get fieldTiller => 'Tiller';

  @override
  String get fieldStringMaterial => 'Υλικό χορδής';

  @override
  String get fieldStringStrands => 'Ίνες χορδής';

  @override
  String get fieldNockingPoint => 'Σημείο στομίου';

  @override
  String get fieldSight => 'Σκόπευτρο';

  @override
  String get fieldStabilizers => 'Σταθεροποιητές';

  @override
  String get fieldClicker => 'Κλίκερ';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Βάση βέλους';

  @override
  String get fieldScope => 'Σκόπευτρο';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Βοήθημα απελευθέρωσης';

  @override
  String get fieldShaft => 'Κορμός';

  @override
  String get fieldSpine => 'Spine';

  @override
  String get fieldCutLength => 'Μήκος κοπής';

  @override
  String get fieldPointType => 'Τύπος αιχμής';

  @override
  String get fieldPointWeight => 'Βάρος αιχμής';

  @override
  String get fieldFletching => 'Πτέρωση';

  @override
  String get fieldNocks => 'Στόμια';

  @override
  String get fieldNotes => 'Σημειώσεις ρύθμισης / εγκατάστασης';

  @override
  String get fieldDistanceM => 'Απόσταση (m)';

  @override
  String get fieldElevation => 'Ανύψωση';

  @override
  String get fieldWindage => 'Πλευρική διόρθωση';

  @override
  String get fieldNote => 'Σημείωση';

  @override
  String get removeSightMark => 'Αφαίρεση σημαδιού σκόπευσης';

  @override
  String get addSightMark => 'Προσθήκη σημαδιού σκόπευσης';

  @override
  String get handednessRight => 'Δεξιόχειρας';

  @override
  String get handednessLeft => 'Αριστερόχειρας';

  @override
  String get equipmentNameRequired => 'Εισαγάγετε όνομα';

  @override
  String get validationNumber => 'Εισαγάγετε αριθμό';

  @override
  String get validationWholeNumber => 'Εισαγάγετε ακέραιο αριθμό';

  @override
  String get validationPositive => 'Πρέπει να είναι μεγαλύτερο από 0';

  @override
  String get validationLetOffRange => 'Εισαγάγετε τιμή μεταξύ 0 και 100';

  @override
  String get validationSightMarkDistance => 'Εισαγάγετε την απόσταση';

  @override
  String get validationSightMarkElevation => 'Εισαγάγετε την ανύψωση';

  @override
  String get sightMarkScaleHint => 'Ένδειξη κλίμακας';

  @override
  String get manageEquipment => 'Διαχείριση εξοπλισμού';

  @override
  String get noneOption => 'Κανένα';

  @override
  String get roundsTitle => 'Γύροι';

  @override
  String get outdoorGroup => 'Εξωτερικοί';

  @override
  String get indoorGroup => 'Εσωτερικοί';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString βέλη · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total βέλη · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 ζώνες';

  @override
  String get roundScoringX => 'Δακτύλιος X';

  @override
  String get roundScoringSixRing => '6 δακτύλιοι, X';

  @override
  String get roundScoringField => '6–1, χωρίς X';

  @override
  String get roundScoringThreeSpot => '3 σποτ, 10–6';

  @override
  String get roundScoringInnerTen => 'εσωτερικό 10 = 10, εξωτερικό χρυσό 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Ο διεθνής εξωτερικός αγώνας 720: ο γύρος πρόκρισης μεγάλων αποστάσεων για ολυμπιακό τόξο.';

  @override
  String get roundFormatWa720Compound =>
      'Ο εξωτερικός αγώνας 720 για σύνθετο τόξο, με βαθμολόγηση 10–5 στο πρόσωπο 80 cm έξι δακτυλίων.';

  @override
  String get roundFormatWa720Barebow =>
      'Ο εξωτερικός αγώνας 720 για γυμνό τόξο: βαθμολόγηση δέκα ζωνών σε 122 cm στα 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'Ο εσωτερικός γύρος 18 m σε κάθετα πρόσωπα τριών σποτ· κάθε σποτ βαθμολογείται 10–6.';

  @override
  String get roundFormatWa18mCompound =>
      'Ο εσωτερικός γύρος για σύνθετο τόξο: το εσωτερικό δέκα μετράει 10 και το υπόλοιπο χρυσό 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Πρόκριση Kings of Archery για ολυμπιακό τόξο: όλο το κίτρινο μετράει 10, με τους δύο εσωτερικούς δακτυλίους να μετράνε ως X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Πρόκριση Kings of Archery για γυμνό τόξο, με τους κανόνες του ολυμπιακού τόξου.';

  @override
  String get roundFormatKoa30Compound =>
      'Πρόκριση Kings of Archery για σύνθετο τόξο: το X και ο δακτύλιος 10 μετράνε 10, το εξωτερικό χρυσό 9.';

  @override
  String get freePractice => 'Ελεύθερη εξάσκηση';

  @override
  String get freePracticeHint =>
      'Οποιοδήποτε πρόσωπο, οποιαδήποτε απόσταση — σειρές οποιουδήποτε μεγέθους';

  @override
  String get blankBale => 'Λευκό δέμα';

  @override
  String get blankBaleHint =>
      'Ρύθμιση χωρίς δακτυλίους — πατήστε προσκρούσεις, διαβάστε την ομάδα';

  @override
  String get baleDiameterLabel => 'Δέμα';

  @override
  String get nextEnd => 'Επόμενη σειρά';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Ελεύθερη εξάσκηση · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Σειρές εξάσκησης πριν τη βαθμολόγηση';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString βέλη / σειρά εξάσκησης';
  }

  @override
  String get arrowsPerEndLabel => 'Βέλη ανά σειρά';

  @override
  String get lineBreakerTitle => 'Βαθμολόγηση επαφής γραμμής';

  @override
  String get lineBreakerDescription =>
      'Κανόνες WA: κορμός που αγγίζει γραμμή παίρνει την υψηλότερη αξία. Αν είναι ανενεργό, βαθμολογείται αυστηρά με βάση το σημείο του βέλους.';

  @override
  String get xRingTitle => 'Δακτύλιος X (εσωτερικό δέκα)';

  @override
  String get xRingDescription =>
      'Μετράει τα βέλη στο εσωτερικό δέκα ως X. Προεπιλογή ανά πρόσωπο: η World Archery τυπώνει τον δακτύλιο X μόνο σε πρόσωπα 122/80 cm.';

  @override
  String get autoBeginTitle => 'Αυτόματη έναρξη βαθμολόγησης';

  @override
  String get autoBeginDescription =>
      'Μετά τις ρυθμισμένες σειρές εξάσκησης, η ερώτηση αλλαγής προσώπου ξεκινάει μόνη της τον γύρο';

  @override
  String get start => 'Έναρξη';

  @override
  String get distanceLabel => 'Απόσταση';

  @override
  String get faceLabel => 'Πρόσωπο';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Σειρά εξάσκησης $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Σειρά εξάσκησης $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — εξάσκηση';
  }

  @override
  String get notScored => 'δεν βαθμολογείται';

  @override
  String get practiceNote =>
      'Τα βέλη εξάσκησης καταγράφονται αλλά δεν μετράνε ποτέ στη βαθμολογία του γύρου.';

  @override
  String get beginScoring => 'Έναρξη βαθμολόγησης';

  @override
  String get keepPracticing => 'Συνέχεια εξάσκησης';

  @override
  String get facesChangedTitle => 'Αλλάξατε πρόσωπα μετά την εξάσκηση;';

  @override
  String get facesChangedBody =>
      'Τα βέλη εξάσκησης αφήνουν οπές. Αν άλλαξαν τα πρόσωπα, οι οπές της εξάσκησης ξεχνιούνται· αν όχι, μετράνε ως γνωστές οπές για τη μεταγενέστερη βαθμολόγηση με φωτογραφία.';

  @override
  String get sameFaces => 'Ίδια πρόσωπα';

  @override
  String get changed => 'Άλλαξαν';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Σειρά $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Προσθήκη φωτογραφίας σειράς';

  @override
  String get photoAttachedTooltip =>
      'Φωτογραφία σειράς (πατήστε για προβολή ή επανάληψη)';

  @override
  String get photoReplacedNote =>
      'Η φωτογραφία αντικαταστάθηκε — η βαθμολογία της σειράς παραμένει';

  @override
  String get cameraPermissionMessage =>
      'Απαιτείται πρόσβαση στην κάμερα για φωτογράφιση σειρών — επιτρέψτε τη στις Ρυθμίσεις και επιστρέψτε ή ακυρώστε και επιλέξτε από τη συλλογή';

  @override
  String get captureInAppUnavailable =>
      'Η ενσωματωμένη κάμερα δεν είναι διαθέσιμη — χρήση της κάμερας συστήματος';

  @override
  String get switchToPad => 'Μετάβαση στο πληκτρολόγιο αξίας';

  @override
  String get switchToTarget => 'Μετάβαση στον στόχο';

  @override
  String get captureFailedPlain =>
      'Δεν ήταν δυνατή η χρήση αυτής της φωτογραφίας — δεν αποθηκεύτηκε τίποτα.';

  @override
  String captureFailedHeic(String error) {
    return 'Δεν ήταν δυνατή η χρήση αυτής της φωτογραφίας: μη υποστηριζόμενη μορφή — η πλατφόρμα δεν μπόρεσε να τη μετατρέψει σε JPEG (HEIC που δεν αποκωδικοποιείται σε αυτή τη συσκευή;). ($error)';
  }

  @override
  String get viewPhoto => 'Προβολή φωτογραφίας';

  @override
  String get scoreOnPhoto => 'Βαθμολόγηση σε αυτή τη φωτογραφία';

  @override
  String get retakePhoto => 'Επανάληψη με κάμερα';

  @override
  String get takePhoto => 'Λήψη φωτογραφίας';

  @override
  String get chooseFromGallery => 'Επιλογή από συλλογή';

  @override
  String get noRunRecords =>
      'Δεν έχουν καταγραφεί δεδομένα αναγνώρισης για αυτή τη φωτογραφία';

  @override
  String get recognitionRuns => 'Εκτελέσεις αναγνώρισης';

  @override
  String get shareRunRecords => 'Κοινοποίηση δεδομένων αναγνώρισης';

  @override
  String get close => 'Κλείσιμο';

  @override
  String get newPaperFromNextEnd => 'Νέο χαρτί από την επόμενη σειρά';

  @override
  String get newPaperDialogTitle => 'Νέο χαρτί από την επόμενη σειρά;';

  @override
  String get newPaperDialogBody =>
      'Η παρακολούθηση οπών μηδενίζεται: τα βέλη στο νέο χαρτί δεν αντιστοιχούν πλέον σε οπές που έγιναν πριν από αυτό. Τα βέλη που είναι ήδη στην τρέχουσα σειρά παραμένουν στο παλιό χαρτί.';

  @override
  String get markNewPaper => 'Σήμανση νέου χαρτιού';

  @override
  String get endSession => 'Τερματισμός συνεδρίας';

  @override
  String get sessionEnded => 'Η συνεδρία τερματίστηκε';

  @override
  String get historyEnded => 'Τερματισμένη';

  @override
  String historyEndedProgress(int completed, int total) {
    return 'Τερματισμένη · $completed/$total σειρές';
  }

  @override
  String get endSessionDialogTitle => 'Τερματισμός συνεδρίας;';

  @override
  String get endSessionDialogBody =>
      'Αυτή η συνεδρία θα οριστικοποιηθεί. Μπορείτε να δείτε τη βαθμολογία και τα στατιστικά της, αλλά δεν θα μπορείτε να συνεχίσετε τη ρίψη ή να προσθέσετε βέλη.';

  @override
  String get endSessionConfirm => 'Τερματισμός συνεδρίας';

  @override
  String get done => 'Έγινε';

  @override
  String get sessionActionsTooltip => 'Ενέργειες συνεδρίας';

  @override
  String get undoLastArrow => 'Αναίρεση τελευταίου βέλους';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Επανάληψη σποτ: ήταν $notation, βαθμολογείται M';
  }

  @override
  String wasLabel(String notation) {
    return 'ήταν $notation';
  }

  @override
  String get statTotal => 'Σύνολο';

  @override
  String get statAvg => 'Μέσος όρος';

  @override
  String get statSpread => 'Διασπορά';

  @override
  String statSpreadCm(String value) {
    return 'διασπορά $value cm';
  }

  @override
  String get noEndsYet => 'Δεν υπάρχουν σειρές ακόμη';

  @override
  String get roundComplete => 'Ο γύρος ολοκληρώθηκε';

  @override
  String avgGroupSpread(String value) {
    return 'μέση διασπορά ομάδας $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'με $name';
  }

  @override
  String get arrowValues => 'Αξίες βελών';

  @override
  String get restartRound => 'Επανεκκίνηση γύρου';

  @override
  String get newPersonalBest => 'Νέο προσωπικό ρεκόρ';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Προσωπικό ρεκόρ $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Ισοφαρίζει το ρεκόρ σας — προηγείται στην αντίστροφη μέτρηση';

  @override
  String get tiesBehindOnCountback =>
      'Ισοφαρίζει το ρεκόρ σας — υστερεί στην αντίστροφη μέτρηση';

  @override
  String get tiesEqualByCountback =>
      'Ισοφαρίζει το ρεκόρ σας — ίσο στην αντίστροφη μέτρηση';

  @override
  String get autoCalibrationUnavailable =>
      'Η αυτόματη βαθμονόμηση δεν είναι διαθέσιμη';

  @override
  String get autoCalibrationFailed => 'Η αυτόματη βαθμονόμηση απέτυχε';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — πατήστε τα τέσσερα άκρα των δακτυλίων';
  }

  @override
  String get calibrationInvalidPoints =>
      'Αυτά τα σημεία δεν ορίζουν πρόσωπο — πατήστε ξανά τα τέσσερα άκρα των δακτυλίων';

  @override
  String get recalibrate => 'επαναβαθμονόμηση';

  @override
  String get looksLikeSpotFace => 'Αυτό μοιάζει με πρόσωπο 3 σποτ';

  @override
  String get scoreWithoutPhoto => 'Βαθμολόγηση χωρίς τη φωτογραφία';

  @override
  String get ringsDontMatch => 'Οι δακτύλιοι δεν ταιριάζουν σε αυτό το πρόσωπο';

  @override
  String get selectionQuestion =>
      'Ποιος στόχος; Πατήστε αυτόν που βαθμολογείτε';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Επιλογή στόχου $numberString';
  }

  @override
  String get recognizing => 'Αναγνώριση…';

  @override
  String get recognitionFailed =>
      'Η αναγνώριση απέτυχε — πατήστε για βαθμολόγηση';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString βέλη λείπουν — πατήστε πού πήγαν',
      one: '$countString βέλος λείπει — πατήστε πού πήγε',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Βαθμονόμηση…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Πατήστε το $edge άκρο του εξωτερικού δακτυλίου ($indexString από $totalString)';
  }

  @override
  String get edgeTop => 'πάνω';

  @override
  String get edgeRight => 'δεξί';

  @override
  String get edgeBottom => 'κάτω';

  @override
  String get edgeLeft => 'αριστερό';

  @override
  String get dataSectionTitle => 'Δεδομένα';

  @override
  String get exportDataTitle => 'Εξαγωγή δεδομένων';

  @override
  String get exportDataDescription =>
      'Ένα αρχείο με κάθε συνεδρία, φωτογραφία και εγγραφή αναγνώρισης, αποθηκευμένο μέσω του πίνακα κοινοποίησης. Οι ρυθμίσεις της εφαρμογής δεν περιλαμβάνονται.';

  @override
  String get importDataTitle => 'Εισαγωγή δεδομένων';

  @override
  String get importDataDescription =>
      'Επαναφέρει μια εξαγωγή, αντικαθιστώντας όλα όσα είναι αποθηκευμένα σε αυτή τη συσκευή. Οι ρυθμίσεις της εφαρμογής δεν αλλάζουν.';

  @override
  String get importConfirmTitle => 'Αντικατάσταση όλων των δεδομένων;';

  @override
  String get importConfirmBody =>
      'Το αντίγραφο αντικαθιστά κάθε συνεδρία, φωτογραφία και προφίλ εξοπλισμού σε αυτή τη συσκευή. Αυτό δεν μπορεί να αναιρεθεί.';

  @override
  String get importConfirmAction => 'Αντικατάσταση';

  @override
  String get importSuccess => 'Το αντίγραφο επαναφέρθηκε';

  @override
  String exportFailed(String error) {
    return 'Η εξαγωγή απέτυχε: $error';
  }

  @override
  String importFailed(String error) {
    return 'Η εισαγωγή απέτυχε: $error';
  }

  @override
  String get importNotBackup =>
      'Αυτό το αρχείο δεν είναι αντίγραφο ασφαλείας του Upshot';

  @override
  String get importNewerSchema =>
      'Το αντίγραφο προέρχεται από νεότερη έκδοση της εφαρμογής — ενημερώστε πρώτα την εφαρμογή';

  @override
  String get importCorrupt => 'Το αντίγραφο ασφαλείας είναι κατεστραμμένο';

  @override
  String get importSessionActive =>
      'Τερματίστε τη συνεδρία που εκτελείται πριν την εισαγωγή';

  @override
  String get adminTitle => 'Διαχείριση';

  @override
  String get adminDescription =>
      'Εργαλεία χειριστή για την υπηρεσία συλλογής: κωδικοί εγγραφής, αιτήματα σε αναμονή, προώθηση συσκευής';

  @override
  String adminPendingCount(Object count) {
    return '$count αιτήματα εγγραφής σε αναμονή';
  }

  @override
  String get adminConnectionTitle => 'Σύνδεση υπηρεσίας';

  @override
  String get adminEndpointLabel => 'Τελικό σημείο υπηρεσίας';

  @override
  String get adminTokenLabel => 'Διακριτικό διαχειριστή';

  @override
  String get adminSecretLabel => 'Μυστικό προώθησης';

  @override
  String get adminSecretHint =>
      'Από την προώθηση αυτής της συσκευής — η υπογραφή της μαζί με αυτό το μυστικό ανοίγουν τη διαχείριση';

  @override
  String get adminCheckConnection => 'Έλεγχος σύνδεσης';

  @override
  String adminServiceVersion(String version) {
    return 'Έκδοση υπηρεσίας: $version';
  }

  @override
  String get adminNotConfigured =>
      'Ρυθμίστε πρώτα το τελικό σημείο και ένα διαπιστευτήριο διαχειριστή — το διακριτικό διαχειριστή ή το μυστικό προώθησης αυτής της συσκευής';

  @override
  String get adminBadEndpoint => 'Το τελικό σημείο δεν είναι έγκυρο URL';

  @override
  String get endpointInsecure =>
      'Το τελικό σημείο πρέπει να χρησιμοποιεί https — απλό http μόνο για localhost';

  @override
  String get adminCodesTitle => 'Κωδικοί εγγραφής';

  @override
  String get adminMintCodes => 'Δημιουργία κωδικών';

  @override
  String adminCodeExpires(String date) {
    return 'Ισχύει έως $date';
  }

  @override
  String get adminCopyCode => 'Αντιγραφή κωδικού';

  @override
  String get adminCodeCopied => 'Ο κωδικός αντιγράφηκε';

  @override
  String get adminPendingTitle => 'Εγγραφές σε αναμονή';

  @override
  String get adminPendingEmpty =>
      'Δεν υπάρχουν αιτήματα εγγραφής σε αναμονή. Ανανεώστε για να ελέγξετε ξανά.';

  @override
  String adminPendingSince(String date) {
    return 'Ζητήθηκε $date';
  }

  @override
  String get adminRefresh => 'Ανανέωση';

  @override
  String get adminApprove => 'Αποδοχή';

  @override
  String get adminReject => 'Απόρριψη';

  @override
  String get adminPromoteTitle => 'Προώθηση συσκευής';

  @override
  String get adminPromoteDescription =>
      'Δώστε δικαιώματα διαχειριστή σε μια εγγεγραμμένη συσκευή με το αναγνωριστικό της';

  @override
  String get adminPromoteDeviceIdLabel => 'Αναγνωριστικό συσκευής';

  @override
  String get adminPromoteAction => 'Προώθηση';

  @override
  String adminPromoted(String adminId) {
    return 'Προωθήθηκε· αναγνωριστικό διαχειριστή $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Μυστικό προώθησης';

  @override
  String get adminPromotedSecretBody =>
      'Δώστε το αυτό στον κάτοχο της προωθημένης συσκευής: μπαίνει στο πεδίο Μυστικό προώθησης στην οθόνη διαχείρισης της και εμφανίζεται μόνο αυτή τη φορά.';

  @override
  String get adminPromotedSecretCopy => 'Αντιγραφή μυστικού';

  @override
  String get adminSecretCopied => 'Το μυστικό αντιγράφηκε';

  @override
  String adminActionFailed(String error) {
    return 'Η ενέργεια απέτυχε: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Κοινοποίηση δεδομένων αναγνώρισης';

  @override
  String get recognitionDataToggleDescription =>
      'Προαιρετικό — η οθόνη συγκατάθεσης δείχνει ακριβώς τι θα σταλεί';

  @override
  String get consentPolicyLink => 'Πλήρης πολιτική απορρήτου';

  @override
  String get consentEnable => 'Ενεργοποίηση';

  @override
  String get consentTitle =>
      'Βοηθήστε τη βελτίωση των μηχανών αναγνώρισης του Upshot.';

  @override
  String get consentWhat =>
      'Αν συμμετάσχετε, το Upshot θα στείλει τα αποτελέσματα αναγνώρισης και τις διορθώσεις σας, πληροφορίες στόχου και βαθμονόμησης, και ένα αντίγραφο της φωτογραφίας μειωμένης στα 1024 pixels στη μεγαλύτερη πλευρά της (ποτέ την αρχική). Αυτές οι συνεισφορές συνδέονται μόνο με αναγνωριστικό που δημιουργεί η συσκευή: χωρίς λογαριασμό, email ή όνομα. Τα μεταδεδομένα τοποθεσίας και κάμερας αφαιρούνται. Οι συνεισφορές χρησιμοποιούνται μόνο για την εκπαίδευση και αξιολόγηση των μηχανών αναγνώρισης του Upshot· δεν δημοσιεύονται ούτε αναδιανέμονται ως σύνολο δεδομένων.';

  @override
  String get consentRights =>
      'Είναι εντελώς προαιρετικό και απενεργοποιημένο μέχρι να το ενεργοποιήσετε. Μπορείτε να το απενεργοποιήσετε οποιαδήποτε στιγμή και να ζητήσετε μόνιμη διαγραφή όλων όσων συνεισέφερε η συσκευή σας· η επανεγγραφή χρησιμοποιεί νέα ταυτότητα υπηρεσίας. Οι μη ελεγμένες εικόνες διαγράφονται μετά από 30 ημέρες· οι εικόνες που εγκρίθηκαν για εκπαίδευση διαγράφονται μετά από 90 ημέρες. Οι εγγραφές αναγνώρισης διατηρούνται όσο λειτουργεί το πρόγραμμα.';

  @override
  String get consentNot =>
      'Καμία ανάλυση, διαφήμιση ή παρακολούθηση. Τίποτα άλλο δεν φεύγει από το τηλέφωνό σας.';

  @override
  String get consentClosing =>
      'Ενεργοποιώντας αυτή τη ρύθμιση, συγκατατίθεστε στη συλλογή και χρήση που περιγράφεται παραπάνω.';

  @override
  String get aboutAuthorsTitle => 'Συγγραφείς';

  @override
  String get aboutAcknowledgement => 'Με την υποστήριξη των Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Άδεια';

  @override
  String get aboutSupportTitle => 'Υποστηρίξτε το έργο';

  @override
  String get enrollmentTitle => 'Εγγραφή';

  @override
  String get enrollmentDescription =>
      'Εγγράψτε αυτή τη συσκευή στο πρόγραμμα δεδομένων αναγνώρισης';

  @override
  String get enrollmentAppTokenLabel => 'Διακριτικό εφαρμογής';

  @override
  String get enrollmentStatusTitle => 'Κατάσταση';

  @override
  String get enrollmentUnknown => 'Δεν έχει γίνει εγγραφή ακόμη';

  @override
  String get enrollmentEnrolled =>
      'Εγγεγραμμένη — αυτή η συσκευή μπορεί να συνεισφέρει';

  @override
  String get enrollmentPending => 'Αναμονή έγκρισης — αποφασίζει ο χειριστής';

  @override
  String get enrollmentRejected =>
      'Απορρίφθηκε — ζητήστε ξανά ή χρησιμοποιήστε κωδικό';

  @override
  String get enrollmentExpired => 'Το αίτημα έληξε — δοκιμάστε ξανά';

  @override
  String get enrollmentDead =>
      'Αυτή η ταυτότητα διαγράφηκε από την υπηρεσία. Η διαγραφή είναι μόνιμη: μια νέα ταυτότητα είναι ο μόνος τρόπος επιστροφής.';

  @override
  String get enrollmentStartFresh => 'Νέο ξεκίνημα';

  @override
  String get enrollmentCodeLabel => 'Κωδικός εγγραφής';

  @override
  String get enrollmentEnroll => 'Εγγραφή';

  @override
  String get enrollmentScan => 'Σάρωση κωδικού';

  @override
  String get enrollmentRequest => 'Αίτημα πρόσβασης';

  @override
  String get enrollmentCheck => 'Έλεγχος κατάστασης';

  @override
  String get enrollmentContact => 'Επικοινωνία με τον χειριστή';

  @override
  String get enrollmentPendingHint =>
      'Τα αιτήματα ελέγχονται χειροκίνητα. Δεν συλλέγονται ούτε απαιτούνται προσωπικά δεδομένα — ο χειριστής βλέπει μόνο το αναγνωριστικό συσκευής παραπάνω.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Ρυθμίστε πρώτα το τελικό σημείο υπηρεσίας';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Εισαγάγετε πρώτα το διακριτικό εφαρμογής';

  @override
  String get enrollmentCodeRequired => 'Εισαγάγετε πρώτα έναν κωδικό εγγραφής';

  @override
  String get qrScanTitle => 'Σάρωση κωδικού εγγραφής';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Σύνδεση με $host;';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Αυτός ο κωδικός εγγραφής προέρχεται από $host. Οι εγγραφές εκτέλεσης και οι φωτογραφίες που συνεισφέρετε θα σταλούν εκεί.';
  }

  @override
  String get enrollmentConfirmAction => 'Σύνδεση';

  @override
  String get enrollmentQrUnsupported =>
      'Αυτός ο κωδικός QR απαιτεί νεότερη έκδοση της εφαρμογής.';

  @override
  String get enrollmentAppTokenRefused =>
      'Η υπηρεσία αρνήθηκε το διακριτικό αυτής της εφαρμογής. Αν το εισαγάγατε με το χέρι, ελέγξτε το· αλλιώς αυτή η έκδοση της εφαρμογής είναι πολύ παλιά — ενημερώστε τη.';

  @override
  String get dismissProposal => 'Απόρριψη αυτής της πρότασης';

  @override
  String proposalSemantics(String value) {
    return 'Πρόταση βέλους, αξία $value — πατήστε για επιβεβαίωση';
  }

  @override
  String promotableSemantics(String value) {
    return 'Γνωστή οπή, αξία $value — πατήστε για να μετρηθεί σε αυτή τη σειρά';
  }

  @override
  String get enrollmentDeleteData =>
      'Διαγραφή των δεδομένων σας από την υπηρεσία';

  @override
  String get enrollmentDeleteDataDescription =>
      'Κάθε ανεβασμένη εγγραφή εκτέλεσης και φωτογραφία φεύγει οριστικά από την υπηρεσία· τίποτα στο τηλέφωνο δεν αγγίζεται';

  @override
  String get enrollmentDeleteConfirmTitle => 'Διαγραφή όλων;';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Όλες οι εγγραφές εκτέλεσης και οι φωτογραφίες που ανέβασε αυτή η συσκευή διαγράφονται μόνιμα από την υπηρεσία. Αυτό δεν επηρεάζει τίποτα αποθηκευμένο σε αυτό το τηλέφωνο.';

  @override
  String get enrollmentDeleteConfirmAction => 'Διαγραφή';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString αντικείμενα διαγράφηκαν από την υπηρεσία';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Πατήστε το $edge άκρο του εξωτερικού δακτυλίου του $spot ($index από $total)';
  }

  @override
  String get sheetSpotTop => 'επάνω σποτ';

  @override
  String get sheetSpotMiddle => 'μεσαίο σποτ';

  @override
  String get sheetSpotBottom => 'κάτω σποτ';

  @override
  String get sheetSpotBottomLeft => 'κάτω αριστερό σποτ';

  @override
  String get sheetSpotBottomRight => 'κάτω δεξί σποτ';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString σποτ τοποθετήθηκαν από τη διάταξη του φύλλου',
      one: '$countString σποτ τοποθετήθηκε από τη διάταξη του φύλλου',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Ανίχνευση προσκρούσεων';

  @override
  String get sessionReflectionTitle => 'Αναστοχασμός συνεδρίας';

  @override
  String get sessionReflectionAddButton => 'Προσθήκη αναστοχασμού';

  @override
  String get sessionReflectionEditButton => 'Επεξεργασία αναστοχασμού';

  @override
  String get sessionReflectionViewButton => 'Προβολή αναστοχασμού';

  @override
  String get sessionReflectionOptionalNote =>
      'Όλα τα πεδία κειμένου είναι προαιρετικά.';

  @override
  String get reflectionFeelingTitle => 'Πώς νιώσατε σήμερα;';

  @override
  String get reflectionFeelingGreat => 'Εξαιρετικά';

  @override
  String get reflectionFeelingGood => 'Καλά';

  @override
  String get reflectionFeelingOkay => 'Μέτρια';

  @override
  String get reflectionFeelingBad => 'Άσχημα';

  @override
  String get reflectionFitnessTitle =>
      'Πώς ήταν η φυσική σας κατάσταση / ενέργεια;';

  @override
  String get reflectionFitnessHigh => 'Υψηλή';

  @override
  String get reflectionFitnessGood => 'Καλή';

  @override
  String get reflectionFitnessLow => 'Χαμηλή';

  @override
  String get reflectionFitnessExhausted => 'Εξαντλημένος/η';

  @override
  String get reflectionFocusTitle => 'Ποιο ήταν το κύριο επίκεντρό σας;';

  @override
  String get reflectionFocusTechnique => 'Τεχνική';

  @override
  String get reflectionFocusConsistency => 'Συνέπεια';

  @override
  String get reflectionFocusMental => 'Νοητική συγκέντρωση';

  @override
  String get reflectionFocusScoring => 'Βαθμολογία / απόδοση';

  @override
  String get reflectionFocusPhysical => 'Φυσική προπόνηση';

  @override
  String get reflectionFocusOther => 'Άλλο';

  @override
  String get reflectionFocusDetailsLabel => 'Λεπτομέρειες επίκεντρου';

  @override
  String get reflectionProgressTitle => 'Σημειώσατε πρόοδο;';

  @override
  String get reflectionProgressYes => 'Ναι';

  @override
  String get reflectionProgressSome => 'Κάπως';

  @override
  String get reflectionProgressNo => 'Όχι';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Πρόοδος: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Τι πήγε καλά;';

  @override
  String get reflectionImprovedTitle => 'Τι θα μπορούσε να βελτιωθεί;';

  @override
  String get reflectionNotesTitle => 'Σημειώσεις';

  @override
  String get saveReflection => 'Αποθήκευση αναστοχασμού';

  @override
  String get sessionReflectionLoadFailed =>
      'Δεν ήταν δυνατή η φόρτωση του αναστοχασμού.';

  @override
  String get sessionReflectionSaveFailed =>
      'Δεν ήταν δυνατή η αποθήκευση του αναστοχασμού.';

  @override
  String get retry => 'Δοκιμάστε ξανά';
}
