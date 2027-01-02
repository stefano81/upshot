// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get settingsTitle => 'Definições';

  @override
  String get aboutTitle => 'Sobre';

  @override
  String get versionTitle => 'Versão';

  @override
  String get sourceCodeTitle => 'Código-fonte';

  @override
  String get engineDescription =>
      'Híbrido (predefinição): executa o Peak e a IA em conjunto e funde impactos duplicados, reforçando o consenso. Peak: correspondência por modelo de disco. Holes: OpenCV quando a biblioteca nativa está disponível; caso contrário, o motor Dart puro.';

  @override
  String get engineAiLabel => 'IA';

  @override
  String get engineAiDescription =>
      'IA: o compacto motor neuronal ensinado pelo AnyUp — experimental. Treinado com faces sintéticas; em fotografias reais fica atrás do motor atual na avaliação proxy atual, por isso cada proposta tem de ser confirmada.';

  @override
  String get photoHelpTitle => 'Ajuda da pontuação por fotografia';

  @override
  String get photoHelpIntro =>
      'A pontuação por fotografia é opcional. A pontuação manual funciona da mesma forma, com ou sem fotografia.';

  @override
  String get photoHelpAlignmentTitle => 'Alinhamento da face';

  @override
  String get photoHelpAlignmentBody =>
      'Encontra os anéis do alvo na fotografia para que os toques e os impactos detetados correspondam à pontuação certa. Se o alinhamento automático não for fiável, toque você nos quatro extremos dos anéis. Pode recalibrar a qualquer momento.';

  @override
  String get photoHelpImpactTitle => 'Deteção de impactos';

  @override
  String get photoHelpImpactBody =>
      'Propõe buracos de flechas na fotografia alinhada. Confirme, mova ou descarte cada proposta; nada é pontuado sem a sua confirmação. Se a deteção falhar, continue a pontuar manualmente.';

  @override
  String get photoHelpManualTitle => 'Vias manuais';

  @override
  String get photoHelpManualBody =>
      'A pontuação manual, a calibragem manual e a correção de propostas são vias suportadas, não estados de erro.';

  @override
  String get photoHelpTechnicalTitle => 'Motores e modos de alinhamento';

  @override
  String get helpTooltip => 'Ajuda';

  @override
  String get unitsTitle => 'Unidades';

  @override
  String get unitsImperial => 'Imperiais';

  @override
  String get unitsMetric => 'Métricas';

  @override
  String get unitsDescription =>
      'Como as medidas são exibidas (equipamento: força do arco, draw length, …). Os valores salvos nunca mudam ao alternar.';

  @override
  String get themeTitle => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeDescription =>
      'O aspeto da aplicação: claro, escuro ou de acordo com o sistema.';

  @override
  String get lensSizeTitle => 'Lupa';

  @override
  String get lensSizeSmall => 'Pequena';

  @override
  String get lensSizeMedium => 'Média';

  @override
  String get lensSizeLarge => 'Grande';

  @override
  String get lensSizeExtraLarge => 'Muito grande';

  @override
  String get lensSizeDescription =>
      'O tamanho do círculo da lupa ao colocar flechas com um toque longo.';

  @override
  String get lensReadoutTitle => 'Pré-visualização da pontuação';

  @override
  String get lensReadoutDescription =>
      'Ao colocar flechas com a lupa, mostrar a pontuação que será registada ao soltar.';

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
  String get languageSystemDefault => 'Predefinição do sistema';

  @override
  String get recordRecognitionTitle => 'Registar dados de reconhecimento';

  @override
  String get recordRecognitionDescription =>
      'Guarda cada execução de reconhecimento — as propostas e as suas correções — como um JSON local ao lado da foto, para melhorar o reconhecimento. Nunca é enviado; exportação pelo visualizador de fotos. Desligado por predefinição.';

  @override
  String get recognitionDataSectionTitle => 'Dados de reconhecimento';

  @override
  String get settingsTooltip => 'Configurações';

  @override
  String get newSessionTitle => 'Nova sessão';

  @override
  String get newSessionSubtitle => 'Rodadas e treino livre';

  @override
  String get equipmentTitle => 'Equipamento';

  @override
  String get equipmentEmpty => 'Nada configurado ainda';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString perfis',
      one: '$countString perfil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Estatísticas';

  @override
  String get statsEmpty => 'Sem sessões pontuadas';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessões',
      one: '$countString sessão',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Histórico';

  @override
  String get noSessions => 'Ainda sem sessões';

  @override
  String get emptyHistorySubtitle =>
      'As suas rondas pontuadas e os seus treinos aparecerão aqui';

  @override
  String get lastSessionJustNow => 'última sessão agora mesmo';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'última sessão há $timeAgo';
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
      'Comece aqui: escolha uma rodada, ou treino livre para simplesmente atirar.';

  @override
  String get firstRunHintTitle => 'Comece a sua primeira sessão';

  @override
  String get firstRunHintAction => 'Iniciar uma sessão';

  @override
  String get deleteSession => 'Eliminar sessão';

  @override
  String get groupingStats => 'Estatísticas de agrupamento';

  @override
  String get delete => 'Eliminar';

  @override
  String get historyResume => 'retomar';

  @override
  String get historyIncomplete => 'Incompleta';

  @override
  String get historyPracticeOnly => 'Só treino';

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
  String get deleteDialogTitle => 'Eliminar a sessão?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" será removida para sempre, fotos incluídas.';
  }

  @override
  String get deleteEquipmentTitle => 'Eliminar equipamento?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" será removido para sempre.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessões',
      one: '$countString sessão',
    );
    return '\"$name\" foi usado em $_temp0. Essas sessões mantêm as pontuações e as datas, apresentadas sem etiqueta de equipamento.';
  }

  @override
  String get cancel => 'Cancelar';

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
    return 'média $value';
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
    return 'com $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Agrupamento — sessão inteira';

  @override
  String get needPositions =>
      'Menos de duas flechas posicionadas. Pontue tocando no alvo (ou na foto da série) para coletar posições.';

  @override
  String get medianRadius => 'Raio mediano';

  @override
  String get meanRadius => 'Raio médio';

  @override
  String get extremeSpread => 'Dispersão máxima';

  @override
  String get groupCenter => 'Centro do grupo';

  @override
  String offsetRight(String value) {
    return '$value cm à direita';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm à esquerda';
  }

  @override
  String offsetLow(String value) {
    return '$value cm abaixo';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm acima';
  }

  @override
  String get onCenter => 'no centro';

  @override
  String get replaySession => 'Rever a sessão';

  @override
  String get faceViewPoints => 'Impactos';

  @override
  String get faceViewGrouping => 'Agrupamento';

  @override
  String get faceViewDensity => 'Densidade';

  @override
  String get densitySemantics =>
      'Densidade de impactos por alvo: quanto mais intenso o dourado, mais flechas caem aí';

  @override
  String get densityModeOverall => 'Geral';

  @override
  String get densityModePerSpot => 'Por alvo';

  @override
  String get impactPatterns => 'Padrões de impacto';

  @override
  String get impactGroupByFaceDistance => 'Alvo e distância';

  @override
  String get impactGroupByFace => 'Alvo';

  @override
  String spotCountLabel(int count) {
    return '$count alvos';
  }

  @override
  String get untaggedEquipment => 'Sem equipamento';

  @override
  String get impactFirstHalf => 'Primeira metade';

  @override
  String get impactSecondHalf => 'Segunda metade';

  @override
  String get noEquipment => 'Sem equipamento';

  @override
  String get perEnd => 'Por série';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Série $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediana $median cm · dispersão $spread cm';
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

    return 'Alvo $indexString';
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
      'Agrupamento mediano por série. Toque para pular para uma série.';

  @override
  String get pause => 'Pausar';

  @override
  String get play => 'Reproduzir';

  @override
  String get replayPosition => 'Posição de reprodução';

  @override
  String get targetFaceSemantics =>
      'Alvo. Toque onde a flecha acertou para pontuá-la.';

  @override
  String get statsNoSessions => 'Ainda sem sessões pontuadas';

  @override
  String get statSessions => 'Sessões';

  @override
  String get statArrows => 'Flechas';

  @override
  String get statAvgArrow => 'Média / flecha';

  @override
  String get avgByDistance => 'Média por flecha por distância';

  @override
  String avgPerArrow(String value) {
    return 'média $value por flecha';
  }

  @override
  String get recognitionAccuracy => 'Precisão do reconhecimento';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% aceitas';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString aceitas · $correctedString corrigidas';
  }

  @override
  String get noArrowsYet => 'ainda sem flechas';

  @override
  String get addEquipment => 'Adicionar equipamento';

  @override
  String get editEquipment => 'Editar equipamento';

  @override
  String get showArchived => 'Mostrar arquivados';

  @override
  String get noSpecs => 'Ainda sem especificações';

  @override
  String archivedName(String name) {
    return '$name (arquivado)';
  }

  @override
  String copyName(String name) {
    return '$name (cópia)';
  }

  @override
  String get edit => 'Editar';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get unarchive => 'Restaurar do arquivo';

  @override
  String get archive => 'Arquivar';

  @override
  String get save => 'Guardar';

  @override
  String get fieldName => 'Nome';

  @override
  String get fieldType => 'Tipo';

  @override
  String get equipmentTypeRecurve => 'Recurvo';

  @override
  String get equipmentTypeCompound => 'Composto';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradicional';

  @override
  String get equipmentTypeLongbow => 'Arco longo';

  @override
  String get equipmentTypeHistorical => 'Histórico';

  @override
  String get equipmentTypeHorsebow => 'Arco mongol';

  @override
  String get equipmentTypeOther => 'Outro';

  @override
  String get sectionBow => 'Arco';

  @override
  String get sectionAccessories => 'Acessórios';

  @override
  String get sectionSightMarks => 'Marcas de mira';

  @override
  String get sectionArrows => 'Flechas';

  @override
  String get sectionNotes => 'Notas';

  @override
  String get fieldRiser => 'Punho';

  @override
  String get fieldLimbs => 'Lâminas';

  @override
  String get fieldBow => 'Arco';

  @override
  String get fieldCamType => 'Tipo de cams';

  @override
  String get fieldLetOff => 'Let-off (redução)';

  @override
  String get fieldConstruction => 'Construção';

  @override
  String get fieldMaterial => 'Material';

  @override
  String get fieldDrawWeight => 'Potência';

  @override
  String get fieldDrawLength => 'Abertura';

  @override
  String get fieldBraceHeight => 'Brace height';

  @override
  String get fieldTiller => 'Tiller (ajuste)';

  @override
  String get fieldStringMaterial => 'Material da corda';

  @override
  String get fieldStringStrands => 'Fios da corda';

  @override
  String get fieldNockingPoint => 'Ponto de encaixe';

  @override
  String get fieldSight => 'Mira';

  @override
  String get fieldStabilizers => 'Estabilizadores';

  @override
  String get fieldClicker => 'Cliquer';

  @override
  String get fieldPlunger => 'Botão';

  @override
  String get fieldArrowRest => 'Repouso';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Soltador';

  @override
  String get fieldShaft => 'Tubo';

  @override
  String get fieldSpine => 'Spine (rigidez)';

  @override
  String get fieldCutLength => 'Comprimento de corte';

  @override
  String get fieldPointType => 'Tipo de ponta';

  @override
  String get fieldPointWeight => 'Peso da ponta';

  @override
  String get fieldFletching => 'Emplumagem';

  @override
  String get fieldNocks => 'Nocks';

  @override
  String get fieldNotes => 'Notas de ajuste / configuração';

  @override
  String get fieldDistanceM => 'Distância (m)';

  @override
  String get fieldElevation => 'Elevação';

  @override
  String get fieldWindage => 'Deriva';

  @override
  String get fieldNote => 'Nota';

  @override
  String get removeSightMark => 'Remover marca de mira';

  @override
  String get addSightMark => 'Adicionar marca de mira';

  @override
  String get handednessRight => 'Destro';

  @override
  String get handednessLeft => 'Canhoto';

  @override
  String get equipmentNameRequired => 'Introduza um nome';

  @override
  String get validationNumber => 'Introduza um número';

  @override
  String get validationWholeNumber => 'Introduza um número inteiro';

  @override
  String get validationPositive => 'Deve ser maior que 0';

  @override
  String get validationLetOffRange => 'Introduza um valor entre 0 e 100';

  @override
  String get validationSightMarkDistance => 'Introduza a distância';

  @override
  String get validationSightMarkElevation => 'Introduza a elevação';

  @override
  String get sightMarkScaleHint => 'Leitura da escala';

  @override
  String get manageEquipment => 'Gerenciar equipamento';

  @override
  String get noneOption => 'Nenhum';

  @override
  String get roundsTitle => 'Rodadas';

  @override
  String get outdoorGroup => 'Externa';

  @override
  String get indoorGroup => 'Interna';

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
  String get roundScoringX => 'anel X';

  @override
  String get roundScoringSixRing => '6 anéis, X';

  @override
  String get roundScoringField => '6–1, sem X';

  @override
  String get roundScoringThreeSpot => '3 spots, 10–6';

  @override
  String get roundScoringInnerTen => '10 interior = 10, ouro exterior 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'A 720 ao ar livre internacional: a ronda de qualificação de longa distância para recurvo.';

  @override
  String get roundFormatWa720Compound =>
      'A 720 ao ar livre para composto, com pontuação de 10 a 5 na face de 80 cm de seis anéis.';

  @override
  String get roundFormatWa720Barebow =>
      'A 720 ao ar livre para barebow: pontuação de dez zonas a 122 cm e 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'A ronda indoor de 18 m em faces verticais de três spots; cada spot vale de 10 a 6.';

  @override
  String get roundFormatWa18mCompound =>
      'A ronda indoor para composto: o 10 interior vale 10, o resto do ouro 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Qualificação Kings of Archery para recurvo: todo o amarelo vale 10, com os dois anéis interiores a contar como X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Qualificação Kings of Archery para barebow, com as regras de recurvo.';

  @override
  String get roundFormatKoa30Compound =>
      'Qualificação Kings of Archery para composto: X e o anel do 10 valem 10, o ouro exterior 9.';

  @override
  String get freePractice => 'Treino livre';

  @override
  String get freePracticeHint =>
      'Qualquer alvo e distância — séries de qualquer tamanho';

  @override
  String get blankBale => 'Fardo em branco';

  @override
  String get blankBaleHint =>
      'Afinação sem anéis — toque nos impactos e leia o grupo';

  @override
  String get baleDiameterLabel => 'Fardo';

  @override
  String get nextEnd => 'Próxima série';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Treino livre · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Séries de treino antes da pontuação';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flechas / série de treino';
  }

  @override
  String get arrowsPerEndLabel => 'Flechas por série';

  @override
  String get lineBreakerTitle => 'Pontuação com linha tocada';

  @override
  String get lineBreakerDescription =>
      'Regras WA: um tubo que toca uma linha recebe o valor maior. Desligado, pontua estritamente pela ponta da flecha.';

  @override
  String get xRingTitle => 'Anel X (dez interno)';

  @override
  String get xRingDescription =>
      'Conta as flechas no dez interno como X. Por defeito segue a face: a World Archery só imprime o anel X nas faces de 122/80 cm.';

  @override
  String get autoBeginTitle => 'Iniciar a pontuação automaticamente';

  @override
  String get autoBeginDescription =>
      'Após as séries de treino configuradas, a pergunta da mudança de alvos inicia a ronda sozinha';

  @override
  String get start => 'Iniciar';

  @override
  String get distanceLabel => 'Distância';

  @override
  String get faceLabel => 'Face';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Série de treino $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Série de treino $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — treino';
  }

  @override
  String get notScored => 'não pontuada';

  @override
  String get practiceNote =>
      'As flechas de treino são registadas, mas nunca contam para a pontuação da rodada.';

  @override
  String get beginScoring => 'Começar a pontuar';

  @override
  String get keepPracticing => 'Continuar a treinar';

  @override
  String get facesChangedTitle => 'Faces trocadas depois do treino?';

  @override
  String get facesChangedBody =>
      'Flechas de treino deixam furos. Se as faces foram trocadas, os furos do treino são esquecidos; senão, contam como furos conhecidos para pontuar pela foto.';

  @override
  String get sameFaces => 'Mesmas faces';

  @override
  String get changed => 'Trocadas';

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
  String get addPhotoTooltip => 'Adicionar foto da série';

  @override
  String get photoAttachedTooltip =>
      'Foto da série (toque para ver ou refazer)';

  @override
  String get photoReplacedNote => 'Foto substituída — os pontos da série ficam';

  @override
  String get cameraPermissionMessage =>
      'Para fotografar as séries é preciso acesso à câmara — permita-o nas Definições e volte, ou cancele e escolha uma foto da galeria';

  @override
  String get captureInAppUnavailable =>
      'Câmara integrada indisponível — será usada a do sistema';

  @override
  String get switchToPad => 'Trocar para o teclado de valores';

  @override
  String get switchToTarget => 'Trocar para o alvo';

  @override
  String get captureFailedPlain =>
      'Não foi possível usar essa foto — nada foi salvo.';

  @override
  String captureFailedHeic(String error) {
    return 'Não foi possível usar essa foto: formato não suportado — a plataforma não a conseguiu converter para JPEG (um HEIC que este dispositivo não consegue descodificar?). ($error)';
  }

  @override
  String get viewPhoto => 'Ver foto';

  @override
  String get scoreOnPhoto => 'Pontuar nesta foto';

  @override
  String get retakePhoto => 'Repetir com a câmera';

  @override
  String get takePhoto => 'Tirar foto';

  @override
  String get chooseFromGallery => 'Escolher da galeria';

  @override
  String get noRunRecords =>
      'Sem dados de reconhecimento registrados para esta foto';

  @override
  String get recognitionRuns => 'Execuções de reconhecimento';

  @override
  String get shareRunRecords => 'Compartilhar dados de reconhecimento';

  @override
  String get close => 'Fechar';

  @override
  String get newPaperFromNextEnd => 'Alvo novo a partir da próxima série';

  @override
  String get newPaperDialogTitle => 'Alvo novo a partir da próxima série?';

  @override
  String get newPaperDialogBody =>
      'O rastreamento de furos reinicia: as flechas no alvo novo não correspondem mais aos furos anteriores. As flechas já na série atual ficam no alvo antigo.';

  @override
  String get markNewPaper => 'Marcar alvo novo';

  @override
  String get endSession => 'Terminar sessão';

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
  String get sessionActionsTooltip => 'Ações da sessão';

  @override
  String get undoLastArrow => 'Desfazer última flecha';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Erro por spot duplicado: era $notation, vale M';
  }

  @override
  String wasLabel(String notation) {
    return 'era $notation';
  }

  @override
  String get statTotal => 'Total';

  @override
  String get statAvg => 'Média';

  @override
  String get statSpread => 'Dispersão';

  @override
  String statSpreadCm(String value) {
    return 'dispersão $value cm';
  }

  @override
  String get noEndsYet => 'Ainda sem séries';

  @override
  String get roundComplete => 'Ronda concluída';

  @override
  String avgGroupSpread(String value) {
    return 'dispersão média do grupo $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'com $name';
  }

  @override
  String get arrowValues => 'Valores das flechas';

  @override
  String get restartRound => 'Reiniciar ronda';

  @override
  String get newPersonalBest => 'Novo recorde pessoal';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Recorde pessoal $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Empata com o seu recorde — à frente no desempate';

  @override
  String get tiesBehindOnCountback =>
      'Empata com o seu recorde — atrás no desempate';

  @override
  String get tiesEqualByCountback =>
      'Empata com o seu recorde — igual no desempate';

  @override
  String get autoCalibrationUnavailable => 'Calibração automática indisponível';

  @override
  String get autoCalibrationFailed => 'Calibração automática falhou';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — toque nos quatro extremos do anel';
  }

  @override
  String get calibrationInvalidPoints =>
      'Esses pontos não definem um alvo — toque novamente nos quatro extremos do anel';

  @override
  String get recalibrate => 'recalibrar';

  @override
  String get looksLikeSpotFace => 'Isto parece um alvo trispot';

  @override
  String get scoreWithoutPhoto => 'Pontuar sem a foto';

  @override
  String get ringsDontMatch => 'Os anéis não correspondem a este alvo';

  @override
  String get selectionQuestion => 'Qual alvo? Toque no correto';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Selecionar alvo $numberString';
  }

  @override
  String get recognizing => 'Reconhecendo…';

  @override
  String get recognitionFailed => 'Reconhecimento falhou — toque para pontuar';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'faltam $countString flechas — toque onde elas foram',
      one: 'falta $countString flecha — toque onde ela foi',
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

    return 'Toque na borda $edge do anel externo ($indexString de $totalString)';
  }

  @override
  String get edgeTop => 'superior';

  @override
  String get edgeRight => 'direita';

  @override
  String get edgeBottom => 'inferior';

  @override
  String get edgeLeft => 'esquerda';

  @override
  String get dataSectionTitle => 'Dados';

  @override
  String get exportDataTitle => 'Exportar dados';

  @override
  String get exportDataDescription =>
      'Um arquivo com todas as sessões, fotos e registos de reconhecimento, guardado através da partilha. As definições da app não estão incluídas.';

  @override
  String get importDataTitle => 'Importar dados';

  @override
  String get importDataDescription =>
      'Restaura uma exportação, substituindo tudo o que está guardado neste dispositivo. As definições da app ficam intactas.';

  @override
  String get importConfirmTitle => 'Substituir todos os dados?';

  @override
  String get importConfirmBody =>
      'A cópia de segurança substitui cada sessão, foto e perfil de equipamento neste dispositivo. Não pode ser anulado.';

  @override
  String get importConfirmAction => 'Substituir';

  @override
  String get importSuccess => 'Cópia de segurança restaurada';

  @override
  String exportFailed(String error) {
    return 'Falha ao exportar: $error';
  }

  @override
  String importFailed(String error) {
    return 'Falha ao importar: $error';
  }

  @override
  String get importNotBackup =>
      'Esse ficheiro não é uma cópia de segurança do Upshot';

  @override
  String get importNewerSchema =>
      'A cópia vem de uma versão mais recente da app — atualize primeiro a app';

  @override
  String get importCorrupt => 'A cópia de segurança está danificada';

  @override
  String get importSessionActive =>
      'Termine a sessão em curso antes de importar';

  @override
  String get adminTitle => 'Administração';

  @override
  String get adminDescription =>
      'Ferramentas do operador do serviço: códigos de registo, pedidos pendentes, promoção de dispositivos';

  @override
  String adminPendingCount(Object count) {
    return '$count pedidos de inscrição pendentes';
  }

  @override
  String get adminConnectionTitle => 'Ligação ao serviço';

  @override
  String get adminEndpointLabel => 'Endpoint do serviço';

  @override
  String get adminTokenLabel => 'Token de administrador';

  @override
  String get adminSecretLabel => 'Segredo de promoção';

  @override
  String get adminSecretHint =>
      'Da promoção deste dispositivo — a sua assinatura mais este segredo abrem a área de administração';

  @override
  String get adminCheckConnection => 'Verificar ligação';

  @override
  String adminServiceVersion(String version) {
    return 'Versão do serviço: $version';
  }

  @override
  String get adminNotConfigured =>
      'Define primeiro o endpoint e uma credencial de administração — o token ou o segredo de promoção deste dispositivo';

  @override
  String get adminBadEndpoint => 'O endpoint não é um URL válido';

  @override
  String get endpointInsecure =>
      'O endpoint deve usar https — http simples apenas para localhost';

  @override
  String get adminCodesTitle => 'Códigos de registo';

  @override
  String get adminMintCodes => 'Gerar códigos';

  @override
  String adminCodeExpires(String date) {
    return 'Válido até $date';
  }

  @override
  String get adminCopyCode => 'Copiar código';

  @override
  String get adminCodeCopied => 'Código copiado';

  @override
  String get adminPendingTitle => 'Pedidos pendentes';

  @override
  String get adminPendingEmpty =>
      'Sem pedidos pendentes. Atualize para verificar novamente.';

  @override
  String adminPendingSince(String date) {
    return 'Pedido em $date';
  }

  @override
  String get adminRefresh => 'Atualizar';

  @override
  String get adminApprove => 'Aprovar';

  @override
  String get adminReject => 'Rejeitar';

  @override
  String get adminPromoteTitle => 'Promover um dispositivo';

  @override
  String get adminPromoteDescription =>
      'Dar direitos de administrador a um dispositivo registado pelo seu id de dispositivo';

  @override
  String get adminPromoteDeviceIdLabel => 'Id do dispositivo';

  @override
  String get adminPromoteAction => 'Promover';

  @override
  String adminPromoted(String adminId) {
    return 'Promovido; id de administrador $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Segredo de promoção';

  @override
  String get adminPromotedSecretBody =>
      'Entrega-o a quem possui o dispositivo promovido: vai no campo Segredo de promoção do ecrã de administração e é mostrado apenas esta vez.';

  @override
  String get adminPromotedSecretCopy => 'Copiar segredo';

  @override
  String get adminSecretCopied => 'Segredo copiado';

  @override
  String adminActionFailed(String error) {
    return 'A ação falhou: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Partilhar dados de reconhecimento';

  @override
  String get recognitionDataToggleDescription =>
      'Opcional — o ecrã de consentimento mostra exatamente o que seria enviado';

  @override
  String get consentPolicyLink => 'Política de privacidade completa';

  @override
  String get consentEnable => 'Ativar';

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
  String get aboutAcknowledgement => 'Com o apoio de Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licença';

  @override
  String get aboutSupportTitle => 'Apoie o projeto';

  @override
  String get enrollmentTitle => 'Inscrição';

  @override
  String get enrollmentDescription =>
      'Inscrever este dispositivo no programa de dados de reconhecimento';

  @override
  String get enrollmentAppTokenLabel => 'Token da app';

  @override
  String get enrollmentStatusTitle => 'Estado';

  @override
  String get enrollmentUnknown => 'Ainda não inscrito';

  @override
  String get enrollmentEnrolled =>
      'Inscrito — este dispositivo pode contribuir';

  @override
  String get enrollmentPending => 'À espera de aprovação — o operador decide';

  @override
  String get enrollmentRejected => 'Rejeitado — peça de novo ou use um código';

  @override
  String get enrollmentExpired => 'Pedido expirado — tente de novo';

  @override
  String get enrollmentDead =>
      'Esta identidade foi eliminada no serviço. Eliminar é permanente: uma identidade nova é o único caminho de volta.';

  @override
  String get enrollmentStartFresh => 'Começar do zero';

  @override
  String get enrollmentCodeLabel => 'Código de inscrição';

  @override
  String get enrollmentEnroll => 'Inscrever';

  @override
  String get enrollmentScan => 'Digitalizar código';

  @override
  String get enrollmentRequest => 'Pedir acesso';

  @override
  String get enrollmentCheck => 'Verificar estado';

  @override
  String get enrollmentContact => 'Contactar o operador';

  @override
  String get enrollmentPendingHint =>
      'Os pedidos são revistos à mão. Nada pessoal é recolhido ou necessário — o operador vê apenas o ID do dispositivo acima.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Defina primeiro o endpoint (ecrã de administração)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Introduza primeiro o token da app';

  @override
  String get enrollmentCodeRequired =>
      'Introduza primeiro um código de inscrição';

  @override
  String get qrScanTitle => 'Digitalizar o código de inscrição';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Ligar a $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Este código de inscrição vem de $host. Os registos de execução e as fotos que contribuir serão enviados para lá.';
  }

  @override
  String get enrollmentConfirmAction => 'Ligar';

  @override
  String get enrollmentQrUnsupported =>
      'Este código QR precisa de uma versão mais recente da aplicação.';

  @override
  String get enrollmentAppTokenRefused =>
      'O serviço recusou o token desta app. Se o introduziu à mão, verifique-o; caso contrário, esta versão da app é antiga demais — atualize-a.';

  @override
  String get dismissProposal => 'Rejeitar esta proposta';

  @override
  String proposalSemantics(String value) {
    return 'Proposta de flecha, valor $value — toque para confirmar';
  }

  @override
  String promotableSemantics(String value) {
    return 'Furo conhecido, valor $value — toque para contá-lo nesta série';
  }

  @override
  String get enrollmentDeleteData => 'Eliminar os seus dados do serviço';

  @override
  String get enrollmentDeleteDataDescription =>
      'Cada registo e foto enviados saem do serviço para sempre; nada neste telefone é tocado';

  @override
  String get enrollmentDeleteConfirmTitle => 'Eliminar tudo?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Todos os registos e fotos que este dispositivo enviou serão eliminados do serviço permanentemente. Isto não afeta nada guardado neste telefone.';

  @override
  String get enrollmentDeleteConfirmAction => 'Eliminar';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objetos eliminados do serviço';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Toque na borda $edge do anel externo do $spot ($index de $total)';
  }

  @override
  String get sheetSpotTop => 'alvo de cima';

  @override
  String get sheetSpotMiddle => 'alvo do meio';

  @override
  String get sheetSpotBottom => 'alvo de baixo';

  @override
  String get sheetSpotBottomLeft => 'alvo de baixo à esquerda';

  @override
  String get sheetSpotBottomRight => 'alvo de baixo à direita';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString alvos posicionados conforme a disposição da folha',
      one: '$countString alvo posicionado conforme a disposição da folha',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Deteção de impactos';

  @override
  String get sessionReflectionTitle => 'Reflexão da sessão';

  @override
  String get sessionReflectionAddButton => 'Adicionar reflexão';

  @override
  String get sessionReflectionEditButton => 'Editar reflexão';

  @override
  String get sessionReflectionViewButton => 'Ver reflexão';

  @override
  String get sessionReflectionOptionalNote =>
      'Todos os campos de texto são opcionais.';

  @override
  String get reflectionFeelingTitle => 'Como se sentiu hoje?';

  @override
  String get reflectionFeelingGreat => 'Ótimo';

  @override
  String get reflectionFeelingGood => 'Bem';

  @override
  String get reflectionFeelingOkay => 'Razoável';

  @override
  String get reflectionFeelingBad => 'Mal';

  @override
  String get reflectionFitnessTitle =>
      'Como estava a sua forma física / energia?';

  @override
  String get reflectionFitnessHigh => 'Alta';

  @override
  String get reflectionFitnessGood => 'Boa';

  @override
  String get reflectionFitnessLow => 'Baixa';

  @override
  String get reflectionFitnessExhausted => 'Exausto';

  @override
  String get reflectionFocusTitle => 'Em que se concentrou principalmente?';

  @override
  String get reflectionFocusTechnique => 'Técnica';

  @override
  String get reflectionFocusConsistency => 'Consistência';

  @override
  String get reflectionFocusMental => 'Concentração mental';

  @override
  String get reflectionFocusScoring => 'Pontuação / desempenho';

  @override
  String get reflectionFocusPhysical => 'Treino físico';

  @override
  String get reflectionFocusOther => 'Outro';

  @override
  String get reflectionFocusDetailsLabel => 'Detalhes do foco';

  @override
  String get reflectionProgressTitle => 'Progrediu?';

  @override
  String get reflectionProgressYes => 'Sim';

  @override
  String get reflectionProgressSome => 'Em parte';

  @override
  String get reflectionProgressNo => 'Não';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progresso: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'O que correu bem?';

  @override
  String get reflectionImprovedTitle => 'O que poderia melhorar?';

  @override
  String get reflectionNotesTitle => 'Notas';

  @override
  String get saveReflection => 'Guardar reflexão';

  @override
  String get sessionReflectionLoadFailed =>
      'Não foi possível carregar a reflexão.';

  @override
  String get sessionReflectionSaveFailed =>
      'Não foi possível guardar a reflexão.';

  @override
  String get retry => 'Tentar novamente';
}

/// The translations for Portuguese, as used in Brazil (`pt_BR`).
class AppLocalizationsPtBr extends AppLocalizationsPt {
  AppLocalizationsPtBr() : super('pt_BR');

  @override
  String get settingsTitle => 'Configurações';

  @override
  String get aboutTitle => 'Sobre';

  @override
  String get versionTitle => 'Versão';

  @override
  String get sourceCodeTitle => 'Código-fonte';

  @override
  String get engineDescription =>
      'Híbrido (padrão): executa Peak e IA juntos e mescla impactos duplicados, reforçando o consenso. Peak: correspondência por modelo de disco. Holes: OpenCV onde a biblioteca nativa estiver disponível; no restante, o mecanismo Dart puro.';

  @override
  String get engineAiLabel => 'IA';

  @override
  String get engineAiDescription =>
      'IA: o compacto motor neural treinado com AnyUp — experimental. Treinado com faces sintéticas; em fotos reais, fica atrás do motor atual na avaliação proxy atual, portanto cada proposta precisa de confirmação.';

  @override
  String get photoHelpTitle => 'Ajuda da pontuação por foto';

  @override
  String get photoHelpIntro =>
      'A pontuação por foto é opcional. A pontuação manual funciona da mesma forma, com ou sem foto.';

  @override
  String get photoHelpAlignmentTitle => 'Alinhamento da face';

  @override
  String get photoHelpAlignmentBody =>
      'Encontra os anéis do alvo na foto para que seus toques e os impactos detectados correspondam à pontuação certa. Se o alinhamento automático não for confiável, toque você mesmo nos quatro extremos dos anéis. Você pode recalibrar a qualquer momento.';

  @override
  String get photoHelpImpactTitle => 'Detecção de impactos';

  @override
  String get photoHelpImpactBody =>
      'Propõe furos de flechas na foto alinhada. Você confirma, move ou descarta cada proposta; nada é pontuado sem a sua confirmação. Se a detecção falhar, continue pontuando manualmente.';

  @override
  String get photoHelpManualTitle => 'Caminhos manuais';

  @override
  String get photoHelpManualBody =>
      'A pontuação manual, a calibração manual e a correção de propostas são caminhos suportados, não estados de erro.';

  @override
  String get photoHelpTechnicalTitle => 'Motores e modos de alinhamento';

  @override
  String get helpTooltip => 'Ajuda';

  @override
  String get unitsTitle => 'Unidades';

  @override
  String get unitsImperial => 'Imperiais';

  @override
  String get unitsMetric => 'Métricas';

  @override
  String get unitsDescription =>
      'Como as medidas são exibidas (equipamento: força do arco, draw length, …). Os valores salvos nunca mudam ao alternar.';

  @override
  String get themeTitle => 'Tema';

  @override
  String get themeSystem => 'Sistema';

  @override
  String get themeLight => 'Claro';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeDescription =>
      'A aparência do aplicativo: claro, escuro ou de acordo com o sistema.';

  @override
  String get lensSizeTitle => 'Lupa';

  @override
  String get lensSizeSmall => 'Pequena';

  @override
  String get lensSizeMedium => 'Média';

  @override
  String get lensSizeLarge => 'Grande';

  @override
  String get lensSizeExtraLarge => 'Muito grande';

  @override
  String get lensSizeDescription =>
      'O tamanho do círculo da lupa ao posicionar flechas com um toque longo.';

  @override
  String get lensReadoutTitle => 'Prévia da pontuação';

  @override
  String get lensReadoutDescription =>
      'Ao posicionar flechas com a lupa, mostrar a pontuação que será registrada ao soltar.';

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
  String get languageSystemDefault => 'Padrão do sistema';

  @override
  String get recordRecognitionTitle => 'Registrar dados de reconhecimento';

  @override
  String get recordRecognitionDescription =>
      'Salva cada execução de reconhecimento — as propostas e as suas correções — como um JSON local ao lado da foto, para melhorar o reconhecimento. Nunca é enviado; exportação pelo visualizador de fotos. Desligado por padrão.';

  @override
  String get recognitionDataSectionTitle => 'Dados de reconhecimento';

  @override
  String get settingsTooltip => 'Configurações';

  @override
  String get newSessionTitle => 'Nova sessão';

  @override
  String get newSessionSubtitle => 'Rodadas e treino livre';

  @override
  String get equipmentTitle => 'Equipamento';

  @override
  String get equipmentEmpty => 'Nada configurado ainda';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString perfis',
      one: '$countString perfil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'Estatísticas';

  @override
  String get statsEmpty => 'Sem sessões pontuadas';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessões',
      one: '$countString sessão',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Histórico';

  @override
  String get noSessions => 'Ainda sem sessões';

  @override
  String get emptyHistorySubtitle =>
      'Suas rodadas pontuadas e seus treinos aparecerão aqui';

  @override
  String get lastSessionJustNow => 'última sessão agora mesmo';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'última sessão há $timeAgo';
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
      'Comece por aqui: escolha uma rodada, ou treino livre para simplesmente atirar.';

  @override
  String get firstRunHintTitle => 'Comece sua primeira sessão';

  @override
  String get firstRunHintAction => 'Iniciar uma sessão';

  @override
  String get deleteSession => 'Excluir sessão';

  @override
  String get groupingStats => 'Estatísticas de agrupamento';

  @override
  String get delete => 'Excluir';

  @override
  String get historyResume => 'retomar';

  @override
  String get historyIncomplete => 'Incompleta';

  @override
  String get historyPracticeOnly => 'Só treino';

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
  String get deleteDialogTitle => 'Excluir a sessão?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" será removida para sempre, fotos incluídas.';
  }

  @override
  String get deleteEquipmentTitle => 'Excluir equipamento?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" será excluído para sempre.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString sessões',
      one: '$countString sessão',
    );
    return '\"$name\" foi usado em $_temp0. Essas sessões mantêm as pontuações e as datas, mostradas sem etiqueta de equipamento.';
  }

  @override
  String get cancel => 'Cancelar';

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
    return 'média $value';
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
    return 'com $name · $setup';
  }

  @override
  String get groupingWholeSession => 'Agrupamento — sessão inteira';

  @override
  String get needPositions =>
      'Menos de duas flechas posicionadas. Pontue tocando no alvo (ou na foto da série) para coletar posições.';

  @override
  String get medianRadius => 'Raio mediano';

  @override
  String get meanRadius => 'Raio médio';

  @override
  String get extremeSpread => 'Dispersão máxima';

  @override
  String get groupCenter => 'Centro do grupo';

  @override
  String offsetRight(String value) {
    return '$value cm à direita';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm à esquerda';
  }

  @override
  String offsetLow(String value) {
    return '$value cm abaixo';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm acima';
  }

  @override
  String get onCenter => 'no centro';

  @override
  String get replaySession => 'Rever a sessão';

  @override
  String get faceViewPoints => 'Impactos';

  @override
  String get faceViewGrouping => 'Agrupamento';

  @override
  String get faceViewDensity => 'Densidade';

  @override
  String get densitySemantics =>
      'Densidade de impactos por alvo: quanto mais intenso o dourado, mais flechas caem aí';

  @override
  String get densityModeOverall => 'Geral';

  @override
  String get densityModePerSpot => 'Por alvo';

  @override
  String get impactPatterns => 'Padrões de impacto';

  @override
  String get impactGroupByFaceDistance => 'Alvo e distância';

  @override
  String get impactGroupByFace => 'Alvo';

  @override
  String spotCountLabel(int count) {
    return '$count alvos';
  }

  @override
  String get untaggedEquipment => 'Sem equipamento';

  @override
  String get impactFirstHalf => 'Primeira metade';

  @override
  String get impactSecondHalf => 'Segunda metade';

  @override
  String get noEquipment => 'Sem equipamento';

  @override
  String get perEnd => 'Por série';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Série $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'mediana $median cm · dispersão $spread cm';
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

    return 'Alvo $indexString';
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
      'Agrupamento mediano por série. Toque para pular para uma série.';

  @override
  String get pause => 'Pausar';

  @override
  String get play => 'Reproduzir';

  @override
  String get replayPosition => 'Posição de reprodução';

  @override
  String get targetFaceSemantics =>
      'Alvo. Toque onde a flecha acertou para pontuá-la.';

  @override
  String get statsNoSessions => 'Ainda sem sessões pontuadas';

  @override
  String get statSessions => 'Sessões';

  @override
  String get statArrows => 'Flechas';

  @override
  String get statAvgArrow => 'Média / flecha';

  @override
  String get avgByDistance => 'Média por flecha por distância';

  @override
  String avgPerArrow(String value) {
    return 'média $value por flecha';
  }

  @override
  String get recognitionAccuracy => 'Precisão do reconhecimento';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '$percentString% aceitas';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString aceitas · $correctedString corrigidas';
  }

  @override
  String get noArrowsYet => 'ainda sem flechas';

  @override
  String get addEquipment => 'Adicionar equipamento';

  @override
  String get editEquipment => 'Editar equipamento';

  @override
  String get showArchived => 'Mostrar arquivados';

  @override
  String get noSpecs => 'Ainda sem especificações';

  @override
  String archivedName(String name) {
    return '$name (arquivado)';
  }

  @override
  String copyName(String name) {
    return '$name (cópia)';
  }

  @override
  String get edit => 'Editar';

  @override
  String get duplicate => 'Duplicar';

  @override
  String get unarchive => 'Desarquivar';

  @override
  String get archive => 'Arquivar';

  @override
  String get save => 'Salvar';

  @override
  String get fieldName => 'Nome';

  @override
  String get fieldType => 'Tipo';

  @override
  String get equipmentTypeRecurve => 'Recurvo';

  @override
  String get equipmentTypeCompound => 'Composto';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Tradicional';

  @override
  String get equipmentTypeLongbow => 'Arco longo';

  @override
  String get equipmentTypeHistorical => 'Histórico';

  @override
  String get equipmentTypeHorsebow => 'Arco mongol';

  @override
  String get equipmentTypeOther => 'Outro';

  @override
  String get sectionBow => 'Arco';

  @override
  String get sectionAccessories => 'Acessórios';

  @override
  String get sectionSightMarks => 'Marcas de mira';

  @override
  String get sectionArrows => 'Flechas';

  @override
  String get sectionNotes => 'Notas';

  @override
  String get fieldRiser => 'Punho';

  @override
  String get fieldLimbs => 'Lâminas';

  @override
  String get fieldBow => 'Arco';

  @override
  String get fieldCamType => 'Tipo de cams';

  @override
  String get fieldLetOff => 'Let-off (redução)';

  @override
  String get fieldConstruction => 'Construção';

  @override
  String get fieldMaterial => 'Material';

  @override
  String get fieldDrawWeight => 'Força do arco';

  @override
  String get fieldDrawLength => 'Alongamento';

  @override
  String get fieldBraceHeight => 'Brace height';

  @override
  String get fieldTiller => 'Tiller (ajuste)';

  @override
  String get fieldStringMaterial => 'Material da corda';

  @override
  String get fieldStringStrands => 'Fios da corda';

  @override
  String get fieldNockingPoint => 'Ponto de encaixe';

  @override
  String get fieldSight => 'Mira';

  @override
  String get fieldStabilizers => 'Estabilizadores';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Botão';

  @override
  String get fieldArrowRest => 'Rest';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Gatilho';

  @override
  String get fieldShaft => 'Tubo';

  @override
  String get fieldSpine => 'Spine (rigidez)';

  @override
  String get fieldCutLength => 'Comprimento de corte';

  @override
  String get fieldPointType => 'Tipo de ponta';

  @override
  String get fieldPointWeight => 'Peso da ponta';

  @override
  String get fieldFletching => 'Fletchagem';

  @override
  String get fieldNocks => 'Nocks';

  @override
  String get fieldNotes => 'Notas de ajuste / configuração';

  @override
  String get fieldDistanceM => 'Distância (m)';

  @override
  String get fieldElevation => 'Elevação';

  @override
  String get fieldWindage => 'Deriva';

  @override
  String get fieldNote => 'Nota';

  @override
  String get removeSightMark => 'Remover marca de mira';

  @override
  String get addSightMark => 'Adicionar marca de mira';

  @override
  String get handednessRight => 'Destro';

  @override
  String get handednessLeft => 'Canhoto';

  @override
  String get equipmentNameRequired => 'Digite um nome';

  @override
  String get validationNumber => 'Digite um número';

  @override
  String get validationWholeNumber => 'Digite um número inteiro';

  @override
  String get validationPositive => 'Deve ser maior que 0';

  @override
  String get validationLetOffRange => 'Digite um valor entre 0 e 100';

  @override
  String get validationSightMarkDistance => 'Digite a distância';

  @override
  String get validationSightMarkElevation => 'Digite a elevação';

  @override
  String get sightMarkScaleHint => 'Leitura da escala';

  @override
  String get manageEquipment => 'Gerenciar equipamento';

  @override
  String get noneOption => 'Nenhum';

  @override
  String get roundsTitle => 'Rodadas';

  @override
  String get outdoorGroup => 'Externa';

  @override
  String get indoorGroup => 'Interna';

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
  String get roundScoringX => 'anel X';

  @override
  String get roundScoringSixRing => '6 anéis, X';

  @override
  String get roundScoringField => '6–1, sem X';

  @override
  String get roundScoringThreeSpot => '3 spots, 10–6';

  @override
  String get roundScoringInnerTen => '10 interno = 10, ouro externo 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'A 720 ao ar livre internacional: a rodada de qualificação de longa distância para recurvo.';

  @override
  String get roundFormatWa720Compound =>
      'A 720 ao ar livre para composto, com pontuação de 10 a 5 na face de 80 cm de seis anéis.';

  @override
  String get roundFormatWa720Barebow =>
      'A 720 ao ar livre para barebow: pontuação de dez zonas a 122 cm e 50 m.';

  @override
  String get roundFormatWa18mRecurve =>
      'A rodada indoor de 18 m em faces verticais de três spots; cada spot vale de 10 a 6.';

  @override
  String get roundFormatWa18mCompound =>
      'A rodada indoor para composto: o 10 interno vale 10, o resto do ouro 9.';

  @override
  String get roundFormatKoa30Recurve =>
      'Qualificação Kings of Archery para recurvo: todo o amarelo vale 10, com os dois anéis internos contando como X.';

  @override
  String get roundFormatKoa30Barebow =>
      'Qualificação Kings of Archery para barebow, com as regras do recurvo.';

  @override
  String get roundFormatKoa30Compound =>
      'Qualificação Kings of Archery para composto: X e o anel do 10 valem 10, o ouro externo 9.';

  @override
  String get freePractice => 'Treino livre';

  @override
  String get freePracticeHint =>
      'Qualquer alvo e distância — séries de qualquer tamanho';

  @override
  String get blankBale => 'Fardo em branco';

  @override
  String get blankBaleHint =>
      'Ajuste sem anéis — toque nos impactos e leia o grupo';

  @override
  String get baleDiameterLabel => 'Fardo';

  @override
  String get nextEnd => 'Próxima série';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Treino livre · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Séries de treino antes da pontuação';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString flechas / série de treino';
  }

  @override
  String get arrowsPerEndLabel => 'Flechas por série';

  @override
  String get lineBreakerTitle => 'Pontuação com linha tocada';

  @override
  String get lineBreakerDescription =>
      'Regras WA: um tubo que toca uma linha recebe o valor maior. Desligado, pontua estritamente pela ponta da flecha.';

  @override
  String get xRingTitle => 'Anel X (dez interno)';

  @override
  String get xRingDescription =>
      'Conta as flechas no dez interno como X. Por padrão segue a face: a World Archery só imprime o anel X nas faces de 122/80 cm.';

  @override
  String get autoBeginTitle => 'Iniciar a pontuação automaticamente';

  @override
  String get autoBeginDescription =>
      'Após as séries de treino configuradas, a pergunta da troca de alvos inicia a rodada sozinha';

  @override
  String get start => 'Começar';

  @override
  String get distanceLabel => 'Distância';

  @override
  String get faceLabel => 'Face';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Série de treino $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Série de treino $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — treino';
  }

  @override
  String get notScored => 'não pontuada';

  @override
  String get practiceNote =>
      'As flechas de treino são registradas, mas nunca contam para a pontuação da rodada.';

  @override
  String get beginScoring => 'Começar a pontuar';

  @override
  String get keepPracticing => 'Continuar treinando';

  @override
  String get facesChangedTitle => 'Faces trocadas depois do treino?';

  @override
  String get facesChangedBody =>
      'Flechas de treino deixam furos. Se as faces foram trocadas, os furos do treino são esquecidos; senão, contam como furos conhecidos para pontuar pela foto.';

  @override
  String get sameFaces => 'Mesmas faces';

  @override
  String get changed => 'Trocadas';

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
  String get addPhotoTooltip => 'Adicionar foto da série';

  @override
  String get photoAttachedTooltip =>
      'Foto da série (toque para ver ou refazer)';

  @override
  String get photoReplacedNote => 'Foto substituída — os pontos da série ficam';

  @override
  String get cameraPermissionMessage =>
      'Para fotografar as séries é preciso acesso à câmera — permita-o nas Configurações e volte, ou cancele e escolha uma foto da galeria';

  @override
  String get captureInAppUnavailable =>
      'Câmera integrada indisponível — será usada a do sistema';

  @override
  String get switchToPad => 'Trocar para o teclado de valores';

  @override
  String get switchToTarget => 'Trocar para o alvo';

  @override
  String get captureFailedPlain =>
      'Não foi possível usar essa foto — nada foi salvo.';

  @override
  String captureFailedHeic(String error) {
    return 'Não foi possível usar essa foto: formato não suportado — a plataforma não conseguiu convertê-la para JPEG (um HEIC que este dispositivo não consegue decodificar?). ($error)';
  }

  @override
  String get viewPhoto => 'Ver foto';

  @override
  String get scoreOnPhoto => 'Pontuar nesta foto';

  @override
  String get retakePhoto => 'Refazer com a câmera';

  @override
  String get takePhoto => 'Tirar foto';

  @override
  String get chooseFromGallery => 'Escolher da galeria';

  @override
  String get noRunRecords =>
      'Sem dados de reconhecimento registrados para esta foto';

  @override
  String get recognitionRuns => 'Execuções de reconhecimento';

  @override
  String get shareRunRecords => 'Compartilhar dados de reconhecimento';

  @override
  String get close => 'Fechar';

  @override
  String get newPaperFromNextEnd => 'Alvo novo a partir da próxima série';

  @override
  String get newPaperDialogTitle => 'Alvo novo a partir da próxima série?';

  @override
  String get newPaperDialogBody =>
      'O rastreamento de furos reinicia: as flechas no alvo novo não correspondem mais aos furos anteriores. As flechas já na série atual ficam no alvo antigo.';

  @override
  String get markNewPaper => 'Marcar alvo novo';

  @override
  String get endSession => 'Encerrar sessão';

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
  String get sessionActionsTooltip => 'Ações da sessão';

  @override
  String get undoLastArrow => 'Desfazer última flecha';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Erro por spot duplicado: era $notation, vale M';
  }

  @override
  String wasLabel(String notation) {
    return 'era $notation';
  }

  @override
  String get statTotal => 'Total';

  @override
  String get statAvg => 'Média';

  @override
  String get statSpread => 'Dispersão';

  @override
  String statSpreadCm(String value) {
    return 'dispersão $value cm';
  }

  @override
  String get noEndsYet => 'Ainda sem séries';

  @override
  String get roundComplete => 'Rodada concluída';

  @override
  String avgGroupSpread(String value) {
    return 'dispersão média do grupo $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return 'com $name';
  }

  @override
  String get arrowValues => 'Valores das flechas';

  @override
  String get restartRound => 'Reiniciar rodada';

  @override
  String get newPersonalBest => 'Novo recorde pessoal';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Recorde pessoal $totalString';
  }

  @override
  String get tiesAheadOnCountback =>
      'Empata com o seu recorde — à frente no desempate';

  @override
  String get tiesBehindOnCountback =>
      'Empata com o seu recorde — atrás no desempate';

  @override
  String get tiesEqualByCountback =>
      'Empata com o seu recorde — igual no desempate';

  @override
  String get autoCalibrationUnavailable => 'Calibração automática indisponível';

  @override
  String get autoCalibrationFailed => 'Calibração automática falhou';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — toque nos quatro extremos do anel';
  }

  @override
  String get calibrationInvalidPoints =>
      'Esses pontos não definem um alvo — toque novamente nos quatro extremos do anel';

  @override
  String get recalibrate => 'recalibrar';

  @override
  String get looksLikeSpotFace => 'Isto parece um alvo trispot';

  @override
  String get scoreWithoutPhoto => 'Pontuar sem a foto';

  @override
  String get ringsDontMatch => 'Os anéis não correspondem a este alvo';

  @override
  String get selectionQuestion => 'Qual alvo? Toque no correto';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Selecionar alvo $numberString';
  }

  @override
  String get recognizing => 'Reconhecendo…';

  @override
  String get recognitionFailed => 'Reconhecimento falhou — toque para pontuar';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'faltam $countString flechas — toque onde elas foram',
      one: 'falta $countString flecha — toque onde ela foi',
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

    return 'Toque na borda $edge do anel externo ($indexString de $totalString)';
  }

  @override
  String get edgeTop => 'superior';

  @override
  String get edgeRight => 'direita';

  @override
  String get edgeBottom => 'inferior';

  @override
  String get edgeLeft => 'esquerda';

  @override
  String get dataSectionTitle => 'Dados';

  @override
  String get exportDataTitle => 'Exportar dados';

  @override
  String get exportDataDescription =>
      'Um arquivo com todas as sessões, fotos e registros de reconhecimento, salvo pelo compartilhamento. As configurações do app não estão incluídas.';

  @override
  String get importDataTitle => 'Importar dados';

  @override
  String get importDataDescription =>
      'Restaura uma exportação, substituindo tudo o que está armazenado neste aparelho. As configurações do app não são tocadas.';

  @override
  String get importConfirmTitle => 'Substituir todos os dados?';

  @override
  String get importConfirmBody =>
      'O backup substitui cada sessão, foto e perfil de equipamento neste aparelho. Não pode ser desfeito.';

  @override
  String get importConfirmAction => 'Substituir';

  @override
  String get importSuccess => 'Backup restaurado';

  @override
  String exportFailed(String error) {
    return 'Falha ao exportar: $error';
  }

  @override
  String importFailed(String error) {
    return 'Falha ao importar: $error';
  }

  @override
  String get importNotBackup => 'Esse arquivo não é um backup do Upshot';

  @override
  String get importNewerSchema =>
      'O backup é de uma versão mais recente do app — atualize o app primeiro';

  @override
  String get importCorrupt => 'O backup está danificado';

  @override
  String get importSessionActive =>
      'Encerre a sessão em andamento antes de importar';

  @override
  String get adminTitle => 'Administração';

  @override
  String get adminDescription =>
      'Ferramentas do operador do serviço: códigos de registro, pedidos pendentes, promoção de dispositivos';

  @override
  String adminPendingCount(Object count) {
    return '$count solicitações de inscrição pendentes';
  }

  @override
  String get adminConnectionTitle => 'Conexão ao serviço';

  @override
  String get adminEndpointLabel => 'Endpoint do serviço';

  @override
  String get adminTokenLabel => 'Token de administrador';

  @override
  String get adminSecretLabel => 'Segredo de promoção';

  @override
  String get adminSecretHint =>
      'Da promoção deste dispositivo — a assinatura dele mais este segredo abrem a área de administração';

  @override
  String get adminCheckConnection => 'Verificar conexão';

  @override
  String adminServiceVersion(String version) {
    return 'Versão do serviço: $version';
  }

  @override
  String get adminNotConfigured =>
      'Configure primeiro o endpoint e uma credencial de administrador — o token ou o segredo de promoção deste dispositivo';

  @override
  String get adminBadEndpoint => 'O endpoint não é um URL válido';

  @override
  String get endpointInsecure =>
      'O endpoint deve usar https — http simples apenas para localhost';

  @override
  String get adminCodesTitle => 'Códigos de registro';

  @override
  String get adminMintCodes => 'Gerar códigos';

  @override
  String adminCodeExpires(String date) {
    return 'Válido até $date';
  }

  @override
  String get adminCopyCode => 'Copiar código';

  @override
  String get adminCodeCopied => 'Código copiado';

  @override
  String get adminPendingTitle => 'Pedidos pendentes';

  @override
  String get adminPendingEmpty =>
      'Sem pedidos pendentes. Atualize para verificar novamente.';

  @override
  String adminPendingSince(String date) {
    return 'Pedido em $date';
  }

  @override
  String get adminRefresh => 'Atualizar';

  @override
  String get adminApprove => 'Aprovar';

  @override
  String get adminReject => 'Rejeitar';

  @override
  String get adminPromoteTitle => 'Promover um dispositivo';

  @override
  String get adminPromoteDescription =>
      'Dar direitos de administrador a um dispositivo registrado pelo seu id de dispositivo';

  @override
  String get adminPromoteDeviceIdLabel => 'Id do dispositivo';

  @override
  String get adminPromoteAction => 'Promover';

  @override
  String adminPromoted(String adminId) {
    return 'Promovido; id de administrador $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Segredo de promoção';

  @override
  String get adminPromotedSecretBody =>
      'Entregue-o a quem possui o dispositivo promovido: vai no campo Segredo de promoção da tela de administração e é mostrado apenas esta única vez.';

  @override
  String get adminPromotedSecretCopy => 'Copiar segredo';

  @override
  String get adminSecretCopied => 'Segredo copiado';

  @override
  String adminActionFailed(String error) {
    return 'A ação falhou: $error';
  }

  @override
  String get recognitionDataToggleTitle =>
      'Compartilhar dados de reconhecimento';

  @override
  String get recognitionDataToggleDescription =>
      'Opcional — a tela de consentimento mostra exatamente o que seria enviado';

  @override
  String get consentPolicyLink => 'Política de privacidade completa';

  @override
  String get consentEnable => 'Ativar';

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
  String get aboutAcknowledgement => 'Com o apoio de Millennium Archers';

  @override
  String get aboutLicenseTitle => 'Licença';

  @override
  String get aboutSupportTitle => 'Apoie o projeto';

  @override
  String get enrollmentTitle => 'Inscrição';

  @override
  String get enrollmentDescription =>
      'Inscrever este dispositivo no programa de dados de reconhecimento';

  @override
  String get enrollmentAppTokenLabel => 'Token do app';

  @override
  String get enrollmentStatusTitle => 'Status';

  @override
  String get enrollmentUnknown => 'Ainda não inscrito';

  @override
  String get enrollmentEnrolled =>
      'Inscrito — este dispositivo pode contribuir';

  @override
  String get enrollmentPending => 'Aguardando aprovação — o operador decide';

  @override
  String get enrollmentRejected =>
      'Rejeitado — solicite de novo ou use um código';

  @override
  String get enrollmentExpired => 'Pedido expirado — tente de novo';

  @override
  String get enrollmentDead =>
      'Esta identidade foi excluída no serviço. Excluir é permanente: uma identidade nova é o único caminho de volta.';

  @override
  String get enrollmentStartFresh => 'Começar do zero';

  @override
  String get enrollmentCodeLabel => 'Código de inscrição';

  @override
  String get enrollmentEnroll => 'Inscrever';

  @override
  String get enrollmentScan => 'Escanear código';

  @override
  String get enrollmentRequest => 'Solicitar acesso';

  @override
  String get enrollmentCheck => 'Verificar status';

  @override
  String get enrollmentContact => 'Contatar o operador';

  @override
  String get enrollmentPendingHint =>
      'As solicitações são analisadas manualmente. Nada pessoal é coletado ou necessário — o operador vê apenas o ID do dispositivo acima.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Defina primeiro o endpoint (tela de administração)';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Informe primeiro o token do app';

  @override
  String get enrollmentCodeRequired => 'Digite primeiro um código de inscrição';

  @override
  String get qrScanTitle => 'Escanear código de inscrição';

  @override
  String enrollmentConfirmTitle(String host) {
    return 'Conectar a $host?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Este código de inscrição vem de $host. Os registros de execução e as fotos que você contribuir serão enviados para lá.';
  }

  @override
  String get enrollmentConfirmAction => 'Conectar';

  @override
  String get enrollmentQrUnsupported =>
      'Este código QR precisa de uma versão mais recente do aplicativo.';

  @override
  String get enrollmentAppTokenRefused =>
      'O serviço recusou o token deste app. Se você o digitou manualmente, confira; caso contrário, esta versão do app é antiga demais — atualize.';

  @override
  String get dismissProposal => 'Descartar esta proposta';

  @override
  String proposalSemantics(String value) {
    return 'Proposta de flecha, valor $value — toque para confirmar';
  }

  @override
  String promotableSemantics(String value) {
    return 'Furo conhecido, valor $value — toque para contá-lo nesta série';
  }

  @override
  String get enrollmentDeleteData => 'Excluir seus dados do serviço';

  @override
  String get enrollmentDeleteDataDescription =>
      'Cada registro e foto enviados saem do serviço para sempre; nada neste telefone é tocado';

  @override
  String get enrollmentDeleteConfirmTitle => 'Excluir tudo?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Todos os registros e fotos que este dispositivo enviou serão excluídos do serviço permanentemente. Isso não afeta nada armazenado neste telefone.';

  @override
  String get enrollmentDeleteConfirmAction => 'Excluir';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString objetos excluídos do serviço';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return 'Toque na borda $edge do anel externo do $spot ($index de $total)';
  }

  @override
  String get sheetSpotTop => 'alvo de cima';

  @override
  String get sheetSpotMiddle => 'alvo do meio';

  @override
  String get sheetSpotBottom => 'alvo de baixo';

  @override
  String get sheetSpotBottomLeft => 'alvo de baixo à esquerda';

  @override
  String get sheetSpotBottomRight => 'alvo de baixo à direita';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString alvos posicionados conforme a disposição da folha',
      one: '$countString alvo posicionado conforme a disposição da folha',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'Detecção de impactos';

  @override
  String get sessionReflectionTitle => 'Reflexão da sessão';

  @override
  String get sessionReflectionAddButton => 'Adicionar reflexão';

  @override
  String get sessionReflectionEditButton => 'Editar reflexão';

  @override
  String get sessionReflectionViewButton => 'Ver reflexão';

  @override
  String get sessionReflectionOptionalNote =>
      'Todos os campos de texto são opcionais.';

  @override
  String get reflectionFeelingTitle => 'Como você se sentiu hoje?';

  @override
  String get reflectionFeelingGreat => 'Ótimo';

  @override
  String get reflectionFeelingGood => 'Bem';

  @override
  String get reflectionFeelingOkay => 'Razoável';

  @override
  String get reflectionFeelingBad => 'Mal';

  @override
  String get reflectionFitnessTitle =>
      'Como estava sua forma física / energia?';

  @override
  String get reflectionFitnessHigh => 'Alta';

  @override
  String get reflectionFitnessGood => 'Boa';

  @override
  String get reflectionFitnessLow => 'Baixa';

  @override
  String get reflectionFitnessExhausted => 'Exausto';

  @override
  String get reflectionFocusTitle =>
      'Em que você se concentrou principalmente?';

  @override
  String get reflectionFocusTechnique => 'Técnica';

  @override
  String get reflectionFocusConsistency => 'Consistência';

  @override
  String get reflectionFocusMental => 'Concentração mental';

  @override
  String get reflectionFocusScoring => 'Pontuação / desempenho';

  @override
  String get reflectionFocusPhysical => 'Treino físico';

  @override
  String get reflectionFocusOther => 'Outro';

  @override
  String get reflectionFocusDetailsLabel => 'Detalhes do foco';

  @override
  String get reflectionProgressTitle => 'Você progrediu?';

  @override
  String get reflectionProgressYes => 'Sim';

  @override
  String get reflectionProgressSome => 'Em parte';

  @override
  String get reflectionProgressNo => 'Não';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Progresso: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'O que foi bem?';

  @override
  String get reflectionImprovedTitle => 'O que poderia ser melhorado?';

  @override
  String get reflectionNotesTitle => 'Notas';

  @override
  String get saveReflection => 'Salvar reflexão';

  @override
  String get sessionReflectionLoadFailed =>
      'Não foi possível carregar a reflexão.';

  @override
  String get sessionReflectionSaveFailed =>
      'Não foi possível salvar a reflexão.';

  @override
  String get retry => 'Tentar novamente';
}
