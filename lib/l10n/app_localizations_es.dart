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
  String get recognitionEngineTitle => 'Motor de reconocimiento';

  @override
  String get engineDescription =>
      'Peak: coincidencia por plantilla de disco (predeterminado, el mejor en fotos reales). Dart y OpenCV: los motores de manchas, conservados para comparar.';

  @override
  String get engineOpenCvUnavailable =>
      'OpenCV no está disponible en este dispositivo — se usa el motor Dart en su lugar.';

  @override
  String get calibrationTitle => 'Calibración de la cara';

  @override
  String get calibrationManual => 'Manual';

  @override
  String get calibrationAutomatic => 'Automática';

  @override
  String get calibrationDescription =>
      'Manual: toca los cuatro extremos del anillo exterior. Automática: detecta los anillos en la foto; vuelve a los toques manuales cuando la detección no es fiable.';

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
  String get languageTitle => 'Idioma';

  @override
  String get languageLabel => 'Idioma';

  @override
  String get languageSystemDefault => 'Predeterminado del sistema';

  @override
  String get developerModeTitle => 'Modo desarrollador';

  @override
  String get developerModeDescription =>
      'Los fallos muestran su causa técnica en la app y registran trazas en la consola, y los umbrales del detector de abajo se vuelven ajustables. Activado por defecto en compilaciones de depuración.';

  @override
  String get keepPhotosTitle => 'Keep photos on device';

  @override
  String get keepPhotosDescription =>
      'Captured photos are written to disk so they can be inspected and pulled for recognition debugging. Without this switch — and without data-sharing consent — photos stay in memory only and are discarded when the app closes.';

  @override
  String get recordRecognitionTitle => 'Registrar datos de reconocimiento';

  @override
  String get recordRecognitionDescription =>
      'Guarda cada pasada de reconocimiento — las propuestas y tus correcciones — en un JSON local junto a la foto, para mejorar el reconocimiento. Nunca se sube; exportación desde el visor de fotos. Desactivado por defecto.';

  @override
  String contrastThresholdLabel(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return 'Umbral de contraste de agujeros: $valueString';
  }

  @override
  String scoreThresholdLabel(String value) {
    return 'Umbral de puntuación de forma Peak: $value';
  }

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
  String get noEquipment => 'Aún sin equipo';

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
  String get fieldLetOff => 'Let-off';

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
  String get fieldTiller => 'Tiller';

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
  String get fieldSpine => 'Spine';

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
  String get freePractice => 'Entrenamiento libre';

  @override
  String get freePracticeHint => 'Tandas de 3 o 6 flechas, cualquier distancia';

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
  String get lineBreakerTitle => 'Puntuación con línea tocada';

  @override
  String get lineBreakerDescription =>
      'Reglas WA: un astil que toca una línea recibe el valor superior. Desactivado, se puntúa estrictamente por la punta de la flecha.';

  @override
  String get start => 'Empezar';

  @override
  String get distanceLabel => 'Distancia';

  @override
  String get faceLabel => 'Cara';

  @override
  String arrowsPerEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flechas / tanda';
  }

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
  String get switchToPad => 'Cambiar al teclado de valores';

  @override
  String get switchToTarget => 'Cambiar a la diana';

  @override
  String get captureFailedPlain =>
      'No se pudo usar esa foto — no se guardó nada.';

  @override
  String captureFailedHeic(String error) {
    return 'No se pudo usar esa foto: formato no admitido — ¿la cámara guarda HEIC? Cámbialo a JPEG. ($error)';
  }

  @override
  String captureFailedDetail(String error) {
    return 'No se pudo usar esa foto: $error';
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
  String autoCalibrationFailedReason(String reason) {
    return 'La calibración automática falló ($reason)';
  }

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
  String get recognizing => 'Reconociendo…';

  @override
  String get recognitionFailed => 'El reconocimiento falló — toca para puntuar';

  @override
  String recognitionFailedDetail(String error) {
    return 'El reconocimiento falló — $error (toca para puntuar)';
  }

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
  String get adminConnectionTitle => 'Conexión al servicio';

  @override
  String get adminEndpointLabel => 'Endpoint del servicio';

  @override
  String get adminTokenLabel => 'Token de administrador';

  @override
  String get adminCheckConnection => 'Comprobar conexión';

  @override
  String adminServiceVersion(String version) {
    return 'Versión del servicio: $version';
  }

  @override
  String get adminNotConfigured =>
      'Configura primero el endpoint y el token de administrador';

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
  String adminActionFailed(String error) {
    return 'La acción falló: $error';
  }

  @override
  String get recognitionDataTitle => 'Datos de reconocimiento';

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
