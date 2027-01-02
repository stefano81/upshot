// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get aboutTitle => 'Acerca de';

  @override
  String get versionTitle => 'Versión';

  @override
  String get sourceCodeTitle => 'Código fuente';

  @override
  String get engineDescription =>
      'Híbrido (predeterminado): ejecuta Peak e IA juntos y combina los impactos duplicados, reforzando el consenso. Peak: coincidencia con plantilla de disco. Holes: OpenCV donde esté disponible la biblioteca nativa; en el resto, el motor Dart puro.';

  @override
  String get engineAiLabel => 'IA';

  @override
  String get engineAiDescription =>
      'IA: el compacto motor neuronal entrenado con AnyUp — experimental. Entrenado con caras sintéticas; en fotos reales queda por detrás del motor vigente en la evaluación proxy actual, así que cada propuesta requiere confirmación.';

  @override
  String get photoHelpTitle => 'Ayuda de puntuación con foto';

  @override
  String get photoHelpIntro =>
      'La puntuación con foto es opcional. La puntuación manual funciona igual uses o no una foto.';

  @override
  String get photoHelpAlignmentTitle => 'Alineación de la cara';

  @override
  String get photoHelpAlignmentBody =>
      'Encuentra los anillos de la diana en la foto para que tus toques y los impactos detectados se asignen a la puntuación correcta. Si la alineación automática no es fiable, toca tú los cuatro extremos de los anillos. Puedes recalibrar en cualquier momento.';

  @override
  String get photoHelpImpactTitle => 'Detección de impactos';

  @override
  String get photoHelpImpactBody =>
      'Propone agujeros de flecha en la foto alineada. Tú confirmas, mueves o descartas cada propuesta; no se puntúa nada sin tu confirmación. Si la detección falla, sigue puntuando manualmente.';

  @override
  String get photoHelpManualTitle => 'Vías manuales';

  @override
  String get photoHelpManualBody =>
      'La puntuación manual, la calibración manual y la corrección de propuestas son vías admitidas, no estados de error.';

  @override
  String get photoHelpTechnicalTitle => 'Motores y modos de alineación';

  @override
  String get helpTooltip => 'Ayuda';

  @override
  String get unitsTitle => 'Unidades';

  @override
  String get unitsImperial => 'Imperiales';

  @override
  String get unitsMetric => 'Métricas';

  @override
  String get unitsDescription =>
      'Cómo se muestran las medidas (equipo: potencia, apertura, …). Los valores guardados nunca cambian al alternar.';

  @override
  String get themeTitle => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeDescription =>
      'El aspecto de la aplicación: claro, oscuro o según el sistema.';

  @override
  String get lensSizeTitle => 'Lupa';

  @override
  String get lensSizeSmall => 'Pequeña';

  @override
  String get lensSizeMedium => 'Mediana';

  @override
  String get lensSizeLarge => 'Grande';

  @override
  String get lensSizeExtraLarge => 'Muy grande';

  @override
  String get lensSizeDescription =>
      'El tamaño del círculo de la lupa al colocar flechas con una pulsación larga.';

  @override
  String get lensReadoutTitle => 'Vista previa de puntuación';

  @override
  String get lensReadoutDescription =>
      'Al colocar flechas con la lupa, muestra la puntuación que se registrará al soltar.';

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
  String get languageTitle => 'Idioma';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get languageSystemDefault => 'Predeterminado del sistema';

  @override
  String get recordRecognitionTitle => 'Registrar datos de reconocimiento';

  @override
  String get recordRecognitionDescription =>
      'Guarda cada pasada de reconocimiento — las propuestas y tus correcciones — en un JSON local junto a la foto, para mejorar el reconocimiento. Nunca se sube; exportación desde el visor de fotos. Desactivado por defecto.';

  @override
  String get recognitionDataSectionTitle => 'Datos de reconocimiento';

  @override
  String get settingsTooltip => 'Ajustes';

  @override
  String get newSessionTitle => 'Nueva sesión';

  @override
  String get newSessionSubtitle => 'Vueltas y entrenamiento libre';

  @override
  String get equipmentTitle => 'Equipo';

  @override
  String get equipmentEmpty => 'Nada configurado aún';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString perfiles',
      one: '$countString perfil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Estadísticas';

  @override
  String get statsEmpty => 'Sin sesiones puntuadas';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sesiones',
      one: '$countString sesión',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Historial';

  @override
  String get noSessions => 'Aún no hay sesiones';

  @override
  String get emptyHistorySubtitle =>
      'Tus rondas puntuadas y tus entrenamientos aparecerán aquí';

  @override
  String get lastSessionJustNow => 'última sesión ahora mismo';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'última sesión hace $timeAgo';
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
      'Empieza aquí: elige una vuelta, o entrenamiento libre para simplemente tirar.';

  @override
  String get firstRunHintTitle => 'Empieza tu primera sesión';

  @override
  String get firstRunHintAction => 'Iniciar una sesión';

  @override
  String get deleteSession => 'Eliminar sesión';

  @override
  String get groupingStats => 'Estadísticas de agrupación';

  @override
  String get delete => 'Eliminar';

  @override
  String get historyResume => 'reanudar';

  @override
  String get historyIncomplete => 'Incompleta';

  @override
  String get historyPracticeOnly => 'Solo práctica';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString flechas';
  }

  @override
  String get deleteDialogTitle => '¿Eliminar la sesión?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" se eliminará para siempre, fotos incluidas.';
  }

  @override
  String get deleteEquipmentTitle => '¿Eliminar el equipo?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" se eliminará para siempre.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sesiones',
      one: '$countString sesión',
    );
    return '\"$name\" fue usado en $_temp0. Esas sesiones conservan sus puntuaciones y fechas, y se muestran sin etiqueta de equipo.';
  }

  @override
  String get cancel => 'Cancelar';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString ptos';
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

    return '$countString flechas';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return 'con $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Agrupación — sesión entera';

  @override
  String get needPositions =>
      'Menos de dos flechas posicionadas. Puntúa tocando la diana (o en la foto de la tanda) para recoger posiciones.';

  @override
  String get medianRadius => 'Radio mediano';

  @override
  String get meanRadius => 'Radio medio';

  @override
  String get extremeSpread => 'Dispersión máxima';

  @override
  String get groupCenter => 'Centro del grupo';

  @override
  String offsetRight(String value) {
    return '$value cm a la derecha';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm a la izquierda';
  }

  @override
  String offsetLow(String value) {
    return '$value cm abajo';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm arriba';
  }

  @override
  String get onCenter => 'en el centro';

  @override
  String get replaySession => 'Repetir sesión';

  @override
  String get faceViewPoints => 'Impactos';

  @override
  String get faceViewGrouping => 'Agrupación';

  @override
  String get faceViewDensity => 'Densidad';

  @override
  String get densitySemantics =>
      'Densidad de impactos por diana: cuanto más intenso el dorado, más flechas caen ahí';

  @override
  String get densityModeOverall => 'General';

  @override
  String get densityModePerSpot => 'Por diana';

  @override
  String get impactPatterns => 'Patrones de impacto';

  @override
  String get impactGroupByFaceDistance => 'Diana y distancia';

  @override
  String get impactGroupByFace => 'Diana';

  @override
  String spotCountLabel(int count) {
    return '$count dianas';
  }

  @override
  String get untaggedEquipment => 'Sin equipo';

  @override
  String get impactFirstHalf => 'Primera mitad';

  @override
  String get impactSecondHalf => 'Segunda mitad';

  @override
  String get noEquipment => 'Sin equipo';

  @override
  String get perEnd => 'Por tanda';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Tanda $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediana $median cm · dispersión $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Flecha $shownString de $totalString';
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

    return 'Diana $indexString';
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
      'Agrupación mediana por tanda. Toca para saltar a una tanda.';

  @override
  String get pause => 'Pausa';

  @override
  String get play => 'Reproducir';

  @override
  String get replayPosition => 'Posición de reproducción';

  @override
  String get targetFaceSemantics =>
      'Diana. Toca dónde impactó la flecha para puntuarla.';

  @override
  String get statsNoSessions => 'Aún no hay sesiones puntuadas';

  @override
  String get statSessions => 'Sesiones';

  @override
  String get statArrows => 'Flechas';

  @override
  String get statAvgArrow => 'Media / flecha';

  @override
  String get avgByDistance => 'Media por flecha según distancia';

  @override
  String avgPerArrow(String value) {
    return 'media $value por flecha';
  }

  @override
  String get recognitionAccuracy => 'Precisión del reconocimiento';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% aceptadas';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString aceptadas · $correctedString corregidas';
  }

  @override
  String get noArrowsYet => 'aún sin flechas';

  @override
  String get addEquipment => 'Añadir equipo';

  @override
  String get editEquipment => 'Editar equipo';

  @override
  String get showArchived => 'Mostrar archivados';

  @override
  String get noSpecs => 'Aún sin detalles';

  @override
  String archivedName(String name) {
    return '$name (archivado)';
  }

  @override
  String copyName(String name) {
    return '$name (copia)';
  }

  @override
  String get edit => 'Editar';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get unarchive => 'Desarchivar';

  @override
  String get archive => 'Archivar';

  @override
  String get save => 'Guardar';

  @override
  String get fieldName => 'Nombre';

  @override
  String get fieldType => 'Tipo';

  @override
  String get equipmentTypeRecurve => 'Recurvo';

  @override
  String get equipmentTypeCompound => 'Compound';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradicional';

  @override
  String get equipmentTypeLongbow => 'Arco largo';

  @override
  String get equipmentTypeHistorical => 'Histórico';

  @override
  String get equipmentTypeHorsebow => 'Arco mongol';

  @override
  String get equipmentTypeOther => 'Otro';

  @override
  String get sectionBow => 'Arco';

  @override
  String get sectionAccessories => 'Accesorios';

  @override
  String get sectionSightMarks => 'Referencias de mira';

  @override
  String get sectionArrows => 'Flechas';

  @override
  String get sectionNotes => 'Notas';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Palas';

  @override
  String get fieldBow => 'Arco';

  @override
  String get fieldCamType => 'Tipo de poleas';

  @override
  String get fieldLetOff => 'Let-off (reducción)';

  @override
  String get fieldConstruction => 'Construcción';

  @override
  String get fieldMaterial => 'Material';

  @override
  String get fieldDrawWeight => 'Potencia';

  @override
  String get fieldDrawLength => 'Apertura';

  @override
  String get fieldBraceHeight => 'Fistmele';

  @override
  String get fieldTiller => 'Tiller (ajuste)';

  @override
  String get fieldStringMaterial => 'Material de la cuerda';

  @override
  String get fieldStringStrands => 'Fibras de la cuerda';

  @override
  String get fieldNockingPoint => 'Punto de nocking';

  @override
  String get fieldSight => 'Mira';

  @override
  String get fieldStabilizers => 'Estabilizadores';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Reposaflechas';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Suelta';

  @override
  String get fieldShaft => 'Tubo';

  @override
  String get fieldSpine => 'Spine (rigidez)';

  @override
  String get fieldCutLength => 'Longitud de corte';

  @override
  String get fieldPointType => 'Tipo de punta';

  @override
  String get fieldPointWeight => 'Peso de punta';

  @override
  String get fieldFletching => 'Fletchado';

  @override
  String get fieldNocks => 'Nocks';

  @override
  String get fieldNotes => 'Notas de afinado / ajuste';

  @override
  String get fieldDistanceM => 'Distancia (m)';

  @override
  String get fieldElevation => 'Elevación';

  @override
  String get fieldWindage => 'Deriva';

  @override
  String get fieldNote => 'Nota';

  @override
  String get removeSightMark => 'Quitar referencia de mira';

  @override
  String get addSightMark => 'Añadir referencia de mira';

  @override
  String get handednessRight => 'Diestro';

  @override
  String get handednessLeft => 'Zurdo';

  @override
  String get equipmentNameRequired => 'Introduce un nombre';

  @override
  String get validationNumber => 'Introduce un número';

  @override
  String get validationWholeNumber => 'Introduce un número entero';

  @override
  String get validationPositive => 'Debe ser mayor que 0';

  @override
  String get validationLetOffRange => 'Introduce un valor entre 0 y 100';

  @override
  String get validationSightMarkDistance => 'Introduce la distancia';

  @override
  String get validationSightMarkElevation => 'Introduce la elevación';

  @override
  String get sightMarkScaleHint => 'Lectura de la escala';

  @override
  String get manageEquipment => 'Gestionar equipo';

  @override
  String get noneOption => 'Ninguna';

  @override
  String get roundsTitle => 'Vueltas';

  @override
  String get outdoorGroup => 'Exterior';

  @override
  String get indoorGroup => 'Interior';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString flechas · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total flechas · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 zonas';

  @override
  String get roundScoringX => 'anillo X';

  @override
  String get roundScoringSixRing => '6 anillos, X';

  @override
  String get roundScoringField => '6–1, sin X';

  @override
  String get roundScoringThreeSpot => '3 spots, 10–6';

  @override
  String get roundScoringInnerTen => '10 interior = 10, oro exterior 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'El 720 al aire libre internacional: la ronda de clasificación de larga distancia para recurvo.';

  @override
  String get roundFormatWa720Compound =>
      'El 720 al aire libre para compound, con puntuación de 10 a 5 en la cara de 80 cm y seis anillos.';

  @override
  String get roundFormatWa720Barebow =>
      'El 720 al aire libre para barebow: puntuación de diez zonas en 122 cm a 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'La ronda indoor de 18 m en caras verticales de tres spots; cada spot puntúa de 10 a 6.';

  @override
  String get roundFormatWa18mCompound =>
      'La ronda indoor para compound: el diez interior vale 10 y el resto del oro, 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Clasificación de Kings of Archery para recurvo: todo el amarillo vale 10, y los dos anillos interiores cuentan como X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Clasificación de Kings of Archery para barebow, con el reglamento de recurvo.';

  @override
  String get roundFormatKoa30Compound =>
      'Clasificación de Kings of Archery para compound: la X y el anillo de 10 valen 10; el oro exterior, 9.';

  @override
  String get freePractice => 'Entrenamiento libre';

  @override
  String get freePracticeHint =>
      'Cualquier cara y distancia — tandas de cualquier tamaño';

  @override
  String get blankBale => 'Bale en blanco';

  @override
  String get blankBaleHint =>
      'Ajuste sin anillos: marca los impactos y lee el grupo';

  @override
  String get baleDiameterLabel => 'Bale';

  @override
  String get nextEnd => 'Siguiente tanda';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Entrenamiento libre · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Tandas de práctica antes de puntuar';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flechas / tanda de práctica';
  }

  @override
  String get arrowsPerEndLabel => 'Flechas por tanda';

  @override
  String get lineBreakerTitle => 'Puntuación con línea tocada';

  @override
  String get lineBreakerDescription =>
      'Reglas WA: un astil que toca una línea recibe el valor superior. Desactivado, se puntúa estrictamente por la punta de la flecha.';

  @override
  String get xRingTitle => 'Anillo X (diez interior)';

  @override
  String get xRingDescription =>
      'Cuenta las flechas en el diez interior como X. Por defecto sigue la cara: World Archery solo imprime el anillo X en las caras de 122/80 cm.';

  @override
  String get autoBeginTitle => 'Comenzar la puntuación automáticamente';

  @override
  String get autoBeginDescription =>
      'Tras las series de práctica configuradas, la pregunta del cambio de caras inicia la ronda por sí sola';

  @override
  String get start => 'Empezar';

  @override
  String get distanceLabel => 'Distancia';

  @override
  String get faceLabel => 'Cara';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Tanda de práctica $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tanda de práctica $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — práctica';
  }

  @override
  String get notScored => 'sin puntuar';

  @override
  String get practiceNote =>
      'Las flechas de práctica se registran pero nunca cuentan para la puntuación de la vuelta.';

  @override
  String get beginScoring => 'Empezar a puntuar';

  @override
  String get keepPracticing => 'Seguir practicando';

  @override
  String get facesChangedTitle => '¿Caras cambiadas tras la práctica?';

  @override
  String get facesChangedBody =>
      'Las flechas de práctica dejan agujeros. Si se cambiaron las caras, los agujeros de práctica se olvidan; si no, cuentan como agujeros conocidos para puntuar sobre foto.';

  @override
  String get sameFaces => 'Mismas caras';

  @override
  String get changed => 'Cambiadas';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Tanda $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Añadir foto de la tanda';

  @override
  String get photoAttachedTooltip =>
      'Foto de la tanda (toca para ver o repetir)';

  @override
  String get photoReplacedNote =>
      'Foto reemplazada — los puntos de la tanda se conservan';

  @override
  String get cameraPermissionMessage =>
      'Para fotografiar las tandas se necesita acceso a la cámara — permítelo en Ajustes y vuelve, o cancela y elige una foto de la galería';

  @override
  String get captureInAppUnavailable =>
      'Cámara integrada no disponible — se usará la del sistema';

  @override
  String get switchToPad => 'Cambiar al teclado de valores';

  @override
  String get switchToTarget => 'Cambiar a la diana';

  @override
  String get captureFailedPlain =>
      'No se pudo usar esa foto — no se guardó nada.';

  @override
  String captureFailedHeic(String error) {
    return 'No se pudo usar esa foto: formato no compatible — la plataforma no pudo convertirla a JPEG (¿un HEIC que este dispositivo no puede decodificar?). ($error)';
  }

  @override
  String get viewPhoto => 'Ver foto';

  @override
  String get scoreOnPhoto => 'Puntuar en esta foto';

  @override
  String get retakePhoto => 'Repetir con la cámara';

  @override
  String get takePhoto => 'Tomar foto';

  @override
  String get chooseFromGallery => 'Elegir de la galería';

  @override
  String get noRunRecords =>
      'Sin datos de reconocimiento registrados para esta foto';

  @override
  String get recognitionRuns => 'Pasadas de reconocimiento';

  @override
  String get shareRunRecords => 'Compartir datos de reconocimiento';

  @override
  String get close => 'Cerrar';

  @override
  String get newPaperFromNextEnd => 'Cara nueva desde la próxima tanda';

  @override
  String get newPaperDialogTitle => '¿Cara nueva desde la próxima tanda?';

  @override
  String get newPaperDialogBody =>
      'El seguimiento de agujeros se reinicia: las flechas en la cara nueva ya no coinciden con agujeros anteriores. Las flechas ya en la tanda actual se quedan en la cara vieja.';

  @override
  String get markNewPaper => 'Marcar cara nueva';

  @override
  String get endSession => 'Terminar sesión';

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
  String get sessionActionsTooltip => 'Acciones de sesión';

  @override
  String get undoLastArrow => 'Deshacer última flecha';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Fallo por spot duplicado: era $notation, vale M';
  }

  @override
  String wasLabel(String notation) {
    return 'era $notation';
  }

  @override
  String get statTotal => 'Total';

  @override
  String get statAvg => 'Media';

  @override
  String get statSpread => 'Dispersión';

  @override
  String statSpreadCm(String value) {
    return 'dispersión $value cm';
  }

  @override
  String get noEndsYet => 'Aún sin tandas';

  @override
  String get roundComplete => 'Vuelta completada';

  @override
  String avgGroupSpread(String value) {
    return 'dispersión media del grupo $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'con $name';
  }

  @override
  String get arrowValues => 'Valores de flecha';

  @override
  String get restartRound => 'Reiniciar vuelta';

  @override
  String get newPersonalBest => 'Nuevo récord personal';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Récord personal $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Iguala tu récord — por delante en el desempate';

  @override
  String get tiesBehindOnCountback =>
      'Iguala tu récord — por detrás en el desempate';

  @override
  String get tiesEqualByCountback =>
      'Iguala tu récord — empate en el desempate';

  @override
  String get autoCalibrationUnavailable =>
      'Calibración automática no disponible';

  @override
  String get autoCalibrationFailed => 'La calibración automática falló';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — toca los cuatro extremos del anillo';
  }

  @override
  String get calibrationInvalidPoints =>
      'Esos puntos no definen una cara — toca de nuevo los cuatro extremos del anillo';

  @override
  String get recalibrate => 'recalibrar';

  @override
  String get looksLikeSpotFace => 'Esto parece una diana tri-spot';

  @override
  String get scoreWithoutPhoto => 'Puntuar sin la foto';

  @override
  String get ringsDontMatch => 'Los anillos no coinciden con esta diana';

  @override
  String get selectionQuestion => '¿Qué objetivo? Toca el que corresponde';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Seleccionar diana $numberString';
  }

  @override
  String get recognizing => 'Reconociendo…';

  @override
  String get recognitionFailed => 'El reconocimiento falló — toca para puntuar';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'faltan $countString flechas — toca dónde fueron',
      one: 'falta $countString flecha — toca dónde fue',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Calibrando…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Toca el borde $edge del anillo exterior ($indexString de $totalString)';
  }

  @override
  String get edgeTop => 'superior';

  @override
  String get edgeRight => 'derecho';

  @override
  String get edgeBottom => 'inferior';

  @override
  String get edgeLeft => 'izquierdo';

  @override
  String get dataSectionTitle => 'Datos';

  @override
  String get exportDataTitle => 'Exportar datos';

  @override
  String get exportDataDescription =>
      'Un archivo con todas las sesiones, fotos y registros de reconocimiento, guardado mediante el uso compartido. Los ajustes de la app no se incluyen.';

  @override
  String get importDataTitle => 'Importar datos';

  @override
  String get importDataDescription =>
      'Restaura una exportación, reemplazando todo lo guardado en este dispositivo. Los ajustes de la app no se tocan.';

  @override
  String get importConfirmTitle => '¿Reemplazar todos los datos?';

  @override
  String get importConfirmBody =>
      'La copia de seguridad reemplaza cada sesión, foto y perfil de equipo en este dispositivo. No se puede deshacer.';

  @override
  String get importConfirmAction => 'Reemplazar';

  @override
  String get importSuccess => 'Copia restaurada';

  @override
  String exportFailed(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String importFailed(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get importNotBackup => 'Ese archivo no es una copia de Upshot';

  @override
  String get importNewerSchema =>
      'La copia viene de una versión más reciente de la app — actualiza la app primero';

  @override
  String get importCorrupt => 'La copia está dañada';

  @override
  String get importSessionActive =>
      'Termina la sesión en curso antes de importar';

  @override
  String get adminTitle => 'Administración';

  @override
  String get adminDescription =>
      'Herramientas del operador del servicio: códigos de registro, solicitudes pendientes, promoción de dispositivos';

  @override
  String adminPendingCount(Object count) {
    return '$count solicitudes de inscripción en espera';
  }

  @override
  String get adminConnectionTitle => 'Conexión al servicio';

  @override
  String get adminEndpointLabel => 'Endpoint del servicio';

  @override
  String get adminTokenLabel => 'Token de administrador';

  @override
  String get adminSecretLabel => 'Secreto de promoción';

  @override
  String get adminSecretHint =>
      'De la promoción de este dispositivo: su firma más este secreto abren la superficie de administración';

  @override
  String get adminCheckConnection => 'Comprobar conexión';

  @override
  String adminServiceVersion(String version) {
    return 'Versión del servicio: $version';
  }

  @override
  String get adminNotConfigured =>
      'Configura primero el endpoint y una credencial de administración: el token o el secreto de promoción de este dispositivo';

  @override
  String get adminBadEndpoint => 'El endpoint no es una URL válida';

  @override
  String get endpointInsecure =>
      'El endpoint debe usar https — http simple solo para localhost';

  @override
  String get adminCodesTitle => 'Códigos de registro';

  @override
  String get adminMintCodes => 'Generar códigos';

  @override
  String adminCodeExpires(String date) {
    return 'Válido hasta $date';
  }

  @override
  String get adminCopyCode => 'Copiar código';

  @override
  String get adminCodeCopied => 'Código copiado';

  @override
  String get adminPendingTitle => 'Solicitudes pendientes';

  @override
  String get adminPendingEmpty =>
      'No hay solicitudes pendientes. Actualiza para comprobar de nuevo.';

  @override
  String adminPendingSince(String date) {
    return 'Solicitada el $date';
  }

  @override
  String get adminRefresh => 'Actualizar';

  @override
  String get adminApprove => 'Aprobar';

  @override
  String get adminReject => 'Rechazar';

  @override
  String get adminPromoteTitle => 'Promover un dispositivo';

  @override
  String get adminPromoteDescription =>
      'Dar derechos de administrador a un dispositivo registrado por su id de dispositivo';

  @override
  String get adminPromoteDeviceIdLabel => 'Id de dispositivo';

  @override
  String get adminPromoteAction => 'Promover';

  @override
  String adminPromoted(String adminId) {
    return 'Promovido; id de administrador $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Secreto de promoción';

  @override
  String get adminPromotedSecretBody =>
      'Entrégalo a quien posee el dispositivo promovido: va en el campo Secreto de promoción de su pantalla de administración y se muestra solo esta vez.';

  @override
  String get adminPromotedSecretCopy => 'Copiar secreto';

  @override
  String get adminSecretCopied => 'Secreto copiado';

  @override
  String adminActionFailed(String error) {
    return 'La acción falló: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Compartir datos de reconocimiento';

  @override
  String get recognitionDataToggleDescription =>
      'Opcional: la pantalla de consentimiento muestra exactamente qué se enviaría';

  @override
  String get consentPolicyLink => 'Política de privacidad completa';

  @override
  String get consentEnable => 'Activar';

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
  String get aboutAuthorsTitle => 'Autores';

  @override
  String get aboutAcknowledgement => 'Con el apoyo de Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licencia';

  @override
  String get aboutSupportTitle => 'Apoya el proyecto';

  @override
  String get enrollmentTitle => 'Inscripción';

  @override
  String get enrollmentDescription =>
      'Inscribir este dispositivo en el programa de datos de reconocimiento';

  @override
  String get enrollmentAppTokenLabel => 'Token de la app';

  @override
  String get enrollmentStatusTitle => 'Estado';

  @override
  String get enrollmentUnknown => 'Todavía sin inscribir';

  @override
  String get enrollmentEnrolled =>
      'Inscrito — este dispositivo puede contribuir';

  @override
  String get enrollmentPending => 'Esperando aprobación — decide el operador';

  @override
  String get enrollmentRejected =>
      'Rechazado — solicita de nuevo o usa un código';

  @override
  String get enrollmentExpired => 'Solicitud caducada — inténtalo de nuevo';

  @override
  String get enrollmentDead =>
      'Esta identidad fue eliminada en el servicio. La eliminación es permanente: empezar de cero es la única vía de vuelta.';

  @override
  String get enrollmentStartFresh => 'Empezar de cero';

  @override
  String get enrollmentCodeLabel => 'Código de inscripción';

  @override
  String get enrollmentEnroll => 'Inscribir';

  @override
  String get enrollmentScan => 'Escanear código';

  @override
  String get enrollmentRequest => 'Solicitar acceso';

  @override
  String get enrollmentCheck => 'Comprobar estado';

  @override
  String get enrollmentContact => 'Contactar con el operador';

  @override
  String get enrollmentPendingHint =>
      'Las solicitudes se revisan a mano. No se recopila ni se necesita nada personal: el operador solo ve el ID del dispositivo de arriba.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Configura primero el punto de conexión (pantalla de administración)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Introduce primero el token de la app';

  @override
  String get enrollmentCodeRequired =>
      'Introduce primero un código de inscripción';

  @override
  String get qrScanTitle => 'Escanear código de inscripción';

  @override
  String enrollmentConfirmTitle(String host) {
    return '¿Conectar con $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Este código de inscripción viene de $host. Los registros de reconocimiento y las fotos que aportes se enviarán allí.';
  }

  @override
  String get enrollmentConfirmAction => 'Conectar';

  @override
  String get enrollmentQrUnsupported =>
      'Este código QR necesita una versión más reciente de la aplicación.';

  @override
  String get enrollmentAppTokenRefused =>
      'El servicio rechazó el token de esta app. Si lo introdujiste a mano, compruébalo; si no, esta versión de la aplicación es demasiado antigua — actualízala.';

  @override
  String get dismissProposal => 'Descartar esta propuesta';

  @override
  String proposalSemantics(String value) {
    return 'Propuesta de flecha, valor $value — toca para confirmar';
  }

  @override
  String promotableSemantics(String value) {
    return 'Agujero conocido, valor $value — toca para contarlo en esta tanda';
  }

  @override
  String get enrollmentDeleteData => 'Eliminar tus datos del servicio';

  @override
  String get enrollmentDeleteDataDescription =>
      'Cada registro y foto subidos abandonan el servicio para siempre; no se toca nada en este teléfono';

  @override
  String get enrollmentDeleteConfirmTitle => '¿Eliminar todo?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Todos los registros y fotos que este dispositivo subió se borran del servicio de forma permanente. Esto no afecta a nada almacenado en este teléfono.';

  @override
  String get enrollmentDeleteConfirmAction => 'Eliminar';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objetos eliminados del servicio';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Toca el borde $edge del anillo exterior de la diana $spot ($index de $total)';
  }

  @override
  String get sheetSpotTop => 'superior';

  @override
  String get sheetSpotMiddle => 'central';

  @override
  String get sheetSpotBottom => 'inferior';

  @override
  String get sheetSpotBottomLeft => 'inferior izquierda';

  @override
  String get sheetSpotBottomRight => 'inferior derecha';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString dianas colocadas según la disposición de la hoja',
      one: '$countString diana colocada según la disposición de la hoja',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Detección de impactos';

  @override
  String get sessionReflectionTitle => 'Reflexión de la sesión';

  @override
  String get sessionReflectionAddButton => 'Añadir reflexión';

  @override
  String get sessionReflectionEditButton => 'Editar reflexión';

  @override
  String get sessionReflectionViewButton => 'Ver reflexión';

  @override
  String get sessionReflectionOptionalNote =>
      'Todos los campos de texto son opcionales.';

  @override
  String get reflectionFeelingTitle => '¿Cómo te sentiste hoy?';

  @override
  String get reflectionFeelingGreat => 'Genial';

  @override
  String get reflectionFeelingGood => 'Bien';

  @override
  String get reflectionFeelingOkay => 'Regular';

  @override
  String get reflectionFeelingBad => 'Mal';

  @override
  String get reflectionFitnessTitle => '¿Cómo fue tu forma física / energía?';

  @override
  String get reflectionFitnessHigh => 'Alta';

  @override
  String get reflectionFitnessGood => 'Buena';

  @override
  String get reflectionFitnessLow => 'Baja';

  @override
  String get reflectionFitnessExhausted => 'Agotado/a';

  @override
  String get reflectionFocusTitle => '¿En qué te centraste principalmente?';

  @override
  String get reflectionFocusTechnique => 'Técnica';

  @override
  String get reflectionFocusConsistency => 'Consistencia';

  @override
  String get reflectionFocusMental => 'Concentración mental';

  @override
  String get reflectionFocusScoring => 'Puntuación / rendimiento';

  @override
  String get reflectionFocusPhysical => 'Entrenamiento físico';

  @override
  String get reflectionFocusOther => 'Otro';

  @override
  String get reflectionFocusDetailsLabel => 'Detalles del enfoque';

  @override
  String get reflectionProgressTitle => '¿Progresaste?';

  @override
  String get reflectionProgressYes => 'Sí';

  @override
  String get reflectionProgressSome => 'Algo';

  @override
  String get reflectionProgressNo => 'No';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progreso: $progress';
  }

  @override
  String get reflectionWentWellTitle => '¿Qué salió bien?';

  @override
  String get reflectionImprovedTitle => '¿Qué se podría mejorar?';

  @override
  String get reflectionNotesTitle => 'Notas';

  @override
  String get saveReflection => 'Guardar reflexión';

  @override
  String get sessionReflectionLoadFailed => 'No se pudo cargar la reflexión.';

  @override
  String get sessionReflectionSaveFailed => 'No se pudo guardar la reflexión.';

  @override
  String get retry => 'Reintentar';
}
