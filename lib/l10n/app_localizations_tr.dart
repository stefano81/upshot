// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class AppLocalizationsTr extends AppLocalizations {
  AppLocalizationsTr([String locale = 'tr']) : super(locale);

  @override
  String get settingsTitle => 'Ayarlar';

  @override
  String get aboutTitle => 'Hakkında';

  @override
  String get versionTitle => 'Sürüm';

  @override
  String get sourceCodeTitle => 'Kaynak kod';

  @override
  String get engineDescription =>
      'Hibrit (varsayılan): Peak ve YZ’yi birlikte çalıştırır ve yinelenen isabetleri birleştirerek fikir birliğini güçlendirir. Peak: disk şablonu eşleştirme. Holes: yerel kitaplığın bulunduğu yerde OpenCV, diğer yerlerde saf Dart motoru.';

  @override
  String get engineAiLabel => 'YZ';

  @override
  String get engineAiDescription =>
      'YZ: AnyUp ile öğretilmiş kompakt sinirsel motor — deneysel. Sentetik hedef yüzleriyle eğitildi; gerçek fotoğraflarda mevcut proxy değerlendirmesinde geçerli motorun gerisinde kalıyor, bu nedenle her öneri onaylanmalı.';

  @override
  String get photoHelpTitle => 'Fotoğrafla puanlama yardımı';

  @override
  String get photoHelpIntro =>
      'Fotoğrafla puanlama isteğe bağlıdır. Manuel puanlama, fotoğraf olsa da olmasa da aynı şekilde çalışır.';

  @override
  String get photoHelpAlignmentTitle => 'Hedef yüzü hizalama';

  @override
  String get photoHelpAlignmentBody =>
      'Dokunuşlarınızın ve algılanan isabetlerin doğru puana denk gelmesi için fotoğraftaki hedefin halkalarını bulur. Otomatik hizalama yeterince güvenilir değilse halkaların dört ucuna kendiniz dokunun. İstediğiniz zaman yeniden kalibre edebilirsiniz.';

  @override
  String get photoHelpImpactTitle => 'İsabet algılama';

  @override
  String get photoHelpImpactBody =>
      'Hizalanmış fotoğrafta ok delikleri önerir. Her öneriyi siz onaylar, taşır veya reddedersiniz; onayınız olmadan hiçbir şey puanlanmaz. Algılama başarısız olursa manuel puanlamayı sürdürün.';

  @override
  String get photoHelpManualTitle => 'Manuel yollar';

  @override
  String get photoHelpManualBody =>
      'Manuel puanlama, manuel kalibrasyon ve önerileri düzeltme desteklenen yollardır, hata durumu değildir.';

  @override
  String get photoHelpTechnicalTitle => 'Motorlar ve hizalama modları';

  @override
  String get helpTooltip => 'Yardım';

  @override
  String get unitsTitle => 'Birimler';

  @override
  String get unitsImperial => 'İngiliz';

  @override
  String get unitsMetric => 'Metrik';

  @override
  String get unitsDescription =>
      'Ölçümler nasıl gösterilir (ekipman: çekiş ağırlığı, çekiş uzunluğu, …). Geçiş yaptığınızda kayıtlı değerler asla değişmez.';

  @override
  String get themeTitle => 'Tema';

  @override
  String get themeSystem => 'Sistem';

  @override
  String get themeLight => 'Açık';

  @override
  String get themeDark => 'Koyu';

  @override
  String get themeDescription =>
      'Uygulamanın görünümü: açık, koyu ya da sistem ayarına göre.';

  @override
  String get lensSizeTitle => 'Büyüteç';

  @override
  String get lensSizeSmall => 'Küçük';

  @override
  String get lensSizeMedium => 'Orta';

  @override
  String get lensSizeLarge => 'Büyük';

  @override
  String get lensSizeExtraLarge => 'Çok büyük';

  @override
  String get lensSizeDescription =>
      'Uzun basışla ok yerleştirirken büyüteç dairesinin ne kadar büyük olduğu.';

  @override
  String get lensReadoutTitle => 'Skor önizlemesi';

  @override
  String get lensReadoutDescription =>
      'Okları büyüteçle yerleştirirken, bırakıldığında kaydedilecek skoru göster.';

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
  String get languageTitle => 'Dil';

  @override
  String get languageLabel => 'Dil';

  @override
  String get languageSystemDefault => 'Sistem varsayılanı';

  @override
  String get recordRecognitionTitle => 'Tanıma verilerini kaydet';

  @override
  String get recordRecognitionDescription =>
      'Her tanıma çalışmasını — önerileri ve düzeltmelerini — fotoğrafın yanında yerel bir JSON olarak kaydeder, tanımayı iyileştirmek için. Asla yüklenmez; fotoğraf görüntüleyiciden dışa aktarılır. Varsayılan olarak kapalı.';

  @override
  String get recognitionDataSectionTitle => 'Tanıma verileri';

  @override
  String get settingsTooltip => 'Ayarlar';

  @override
  String get newSessionTitle => 'Yeni seans';

  @override
  String get newSessionSubtitle => 'Turlar ve serbest antrenman';

  @override
  String get equipmentTitle => 'Ekipman';

  @override
  String get equipmentEmpty => 'Henüz hiçbir şey ayarlanmadı';

  @override
  String profileCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString profil',
      one: '$countString profil',
    );
    return '$_temp0';
  }

  @override
  String get statsTitle => 'İstatistikler';

  @override
  String get statsEmpty => 'Puanlanmış seans yok';

  @override
  String sessionCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString seans',
      one: '$countString seans',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Geçmiş';

  @override
  String get noSessions => 'Henüz seans yok';

  @override
  String get emptyHistorySubtitle =>
      'Puanlanan turların ve antrenman kayıtların burada görünecek';

  @override
  String get lastSessionJustNow => 'son seans az önce';

  @override
  String lastSessionAgo(String timeAgo) {
    return 'son seans $timeAgo önce';
  }

  @override
  String timeAgoMinutes(int count) {
    return '$count dk';
  }

  @override
  String timeAgoHours(int count) {
    return '$count sa';
  }

  @override
  String timeAgoDays(int count) {
    return '$count g';
  }

  @override
  String timeAgoWeeks(int count) {
    return '$count hf';
  }

  @override
  String timeAgoMonths(int count) {
    return '$count ay';
  }

  @override
  String timeAgoYears(int count) {
    return '$count y';
  }

  @override
  String get firstRunHint =>
      'Buradan başla: bir tur seç ya da serbest antrenmanla sadece atış yap.';

  @override
  String get firstRunHintTitle => 'İlk seansınıza başlayın';

  @override
  String get firstRunHintAction => 'Seans başlat';

  @override
  String get deleteSession => 'Seansı sil';

  @override
  String get groupingStats => 'Gruplama istatistikleri';

  @override
  String get delete => 'Sil';

  @override
  String get historyResume => 'devam et';

  @override
  String get historyIncomplete => 'Eksik';

  @override
  String get historyPracticeOnly => 'Sadece antrenman';

  @override
  String historyProgress(int scored, int declared) {
    final intl.NumberFormat scoredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String scoredString = scoredNumberFormat.format(scored);
    final intl.NumberFormat declaredNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String declaredString = declaredNumberFormat.format(declared);

    return '$scoredString/$declaredString ok';
  }

  @override
  String get deleteDialogTitle => 'Seans silinsin mi?';

  @override
  String deleteDialogBody(String title) {
    return '\"$title\" kalıcı olarak kaldırılacak, fotoğraflar dahil.';
  }

  @override
  String get deleteEquipmentTitle => 'Ekipman silinsin mi?';

  @override
  String deleteEquipmentBody(String name) {
    return '\"$name\" kalıcı olarak kaldırılacak.';
  }

  @override
  String deleteEquipmentReferencedBody(String name, int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString seans',
      one: '$countString seans',
    );
    return '\"$name\" adlı ekipmanı $_temp0 kullandı. Bu seanslar puanlarını ve tarihlerini korur, ekipman etiketi olmadan gösterilir.';
  }

  @override
  String get cancel => 'İptal';

  @override
  String pointsShort(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return '$totalString sayı';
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
    return 'ort. $value';
  }

  @override
  String arrowsShort(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ok';
  }

  @override
  String withEquipmentSetup(String name, String setup) {
    return '$name ile · $setup';
  }

  @override
  String get groupingWholeSession => 'Gruplama — seansın tamamı';

  @override
  String get needPositions =>
      'Konumlandırılmış ok sayısı ikiden az. Konum toplamak için hedefe (veya seri fotoğrafına) dokunarak puanlayın.';

  @override
  String get medianRadius => 'Medyan yarıçap';

  @override
  String get meanRadius => 'Ortalama yarıçap';

  @override
  String get extremeSpread => 'En büyük yayılım';

  @override
  String get groupCenter => 'Grup merkezi';

  @override
  String offsetRight(String value) {
    return '$value cm sağda';
  }

  @override
  String offsetLeft(String value) {
    return '$value cm solda';
  }

  @override
  String offsetLow(String value) {
    return '$value cm aşağıda';
  }

  @override
  String offsetHigh(String value) {
    return '$value cm yukarıda';
  }

  @override
  String get onCenter => 'merkezde';

  @override
  String get replaySession => 'Seansı yeniden oynat';

  @override
  String get faceViewPoints => 'İsabetler';

  @override
  String get faceViewGrouping => 'Gruplama';

  @override
  String get faceViewDensity => 'Yoğunluk';

  @override
  String get densitySemantics =>
      'Hedef başına isabet yoğunluğu: altın koyulaştıkça oraya daha çok ok düşer';

  @override
  String get densityModeOverall => 'Genel';

  @override
  String get densityModePerSpot => 'Hedef başına';

  @override
  String get impactPatterns => 'İsabet desenleri';

  @override
  String get impactGroupByFaceDistance => 'Hedef ve mesafe';

  @override
  String get impactGroupByFace => 'Hedef';

  @override
  String spotCountLabel(int count) {
    return '$count hedef';
  }

  @override
  String get untaggedEquipment => 'Ekipmansız';

  @override
  String get impactFirstHalf => 'İlk yarı';

  @override
  String get impactSecondHalf => 'İkinci yarı';

  @override
  String get noEquipment => 'Ekipmansız';

  @override
  String get perEnd => 'Seri başına';

  @override
  String endLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Seri $indexString';
  }

  @override
  String endMedianSpread(String median, String spread) {
    return 'medyan $median cm · yayılım $spread cm';
  }

  @override
  String replayArrows(int shown, int total) {
    final intl.NumberFormat shownNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String shownString = shownNumberFormat.format(shown);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Ok $shownString / $totalString';
  }

  @override
  String replayMedian(String value) {
    return 'medyan $value cm';
  }

  @override
  String spotLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Hedef $indexString';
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
      'Seri bazında medyan gruplama. Bir seriye atlamak için dokunun.';

  @override
  String get pause => 'Duraklat';

  @override
  String get play => 'Oynat';

  @override
  String get replayPosition => 'Oynatma konumu';

  @override
  String get targetFaceSemantics =>
      'Hedef. Puanlamak için okun düştüğü yere dokunun.';

  @override
  String get statsNoSessions => 'Henüz puanlanmış seans yok';

  @override
  String get statSessions => 'Seanslar';

  @override
  String get statArrows => 'Ok';

  @override
  String get statAvgArrow => 'Ort. / ok';

  @override
  String get avgByDistance => 'Mesafeye göre ok başına ortalama';

  @override
  String avgPerArrow(String value) {
    return 'ok başına ort. $value';
  }

  @override
  String get recognitionAccuracy => 'Tanıma doğruluğu';

  @override
  String engineFaceLabel(String engine, String faceSize) {
    return '$engine · $faceSize';
  }

  @override
  String percentKept(int percent) {
    final intl.NumberFormat percentNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String percentString = percentNumberFormat.format(percent);

    return '%$percentString kabul';
  }

  @override
  String keptCorrected(int recognized, int corrected) {
    final intl.NumberFormat recognizedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String recognizedString = recognizedNumberFormat.format(recognized);
    final intl.NumberFormat correctedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String correctedString = correctedNumberFormat.format(corrected);

    return '$recognizedString kabul · $correctedString düzeltildi';
  }

  @override
  String get noArrowsYet => 'henüz ok yok';

  @override
  String get addEquipment => 'Ekipman ekle';

  @override
  String get editEquipment => 'Ekipmanı düzenle';

  @override
  String get showArchived => 'Arşivlenenleri göster';

  @override
  String get noSpecs => 'Henüz özellik yok';

  @override
  String archivedName(String name) {
    return '$name (arşivlendi)';
  }

  @override
  String copyName(String name) {
    return '$name (kopya)';
  }

  @override
  String get edit => 'Düzenle';

  @override
  String get duplicate => 'Çoğalt';

  @override
  String get unarchive => 'Arşivden çıkar';

  @override
  String get archive => 'Arşivle';

  @override
  String get save => 'Kaydet';

  @override
  String get fieldName => 'Ad';

  @override
  String get fieldType => 'Tür';

  @override
  String get equipmentTypeRecurve => 'Olimpik';

  @override
  String get equipmentTypeCompound => 'Makaralı';

  @override
  String get equipmentTypeBarebow => 'Barebow';

  @override
  String get equipmentTypeTraditional => 'Geleneksel';

  @override
  String get equipmentTypeLongbow => 'Uzun yay';

  @override
  String get equipmentTypeHistorical => 'Tarihî';

  @override
  String get equipmentTypeHorsebow => 'Moğol atlı yayı';

  @override
  String get equipmentTypeOther => 'Diğer';

  @override
  String get sectionBow => 'Yay';

  @override
  String get sectionAccessories => 'Aksesuarlar';

  @override
  String get sectionSightMarks => 'Gez işaretleri';

  @override
  String get sectionArrows => 'Oklar';

  @override
  String get sectionNotes => 'Notlar';

  @override
  String get fieldRiser => 'Riser';

  @override
  String get fieldLimbs => 'Kanatlar';

  @override
  String get fieldBow => 'Yay';

  @override
  String get fieldCamType => 'Cam türü';

  @override
  String get fieldLetOff => 'Let-off (kuvvet düşüşü)';

  @override
  String get fieldConstruction => 'Yapı';

  @override
  String get fieldMaterial => 'Malzeme';

  @override
  String get fieldDrawWeight => 'Çekiş ağırlığı';

  @override
  String get fieldDrawLength => 'Çekiş uzunluğu';

  @override
  String get fieldBraceHeight => 'Kiriş yüksekliği';

  @override
  String get fieldTiller => 'Tiller (ayar)';

  @override
  String get fieldStringMaterial => 'Kiriş malzemesi';

  @override
  String get fieldStringStrands => 'Kiriş telleri';

  @override
  String get fieldNockingPoint => 'Nokta (nocking)';

  @override
  String get fieldSight => 'Gez';

  @override
  String get fieldStabilizers => 'Stabilizatörler';

  @override
  String get fieldClicker => 'Clicker';

  @override
  String get fieldPlunger => 'Plunger';

  @override
  String get fieldArrowRest => 'Ok yatağı';

  @override
  String get fieldScope => 'Scope';

  @override
  String get fieldPeepSight => 'Peep';

  @override
  String get fieldReleaseAid => 'Salım (release)';

  @override
  String get fieldShaft => 'Şaft';

  @override
  String get fieldSpine => 'Spine (sertlik)';

  @override
  String get fieldCutLength => 'Kesim uzunluğu';

  @override
  String get fieldPointType => 'Uç türü';

  @override
  String get fieldPointWeight => 'Uç ağırlığı';

  @override
  String get fieldFletching => 'Tüyler';

  @override
  String get fieldNocks => 'Nocklar';

  @override
  String get fieldNotes => 'Ayar / kurulum notları';

  @override
  String get fieldDistanceM => 'Mesafe (m)';

  @override
  String get fieldElevation => 'Yükseklik';

  @override
  String get fieldWindage => 'Yan sapma';

  @override
  String get fieldNote => 'Not';

  @override
  String get removeSightMark => 'Gez işaretini kaldır';

  @override
  String get addSightMark => 'Gez işareti ekle';

  @override
  String get handednessRight => 'Sağlak';

  @override
  String get handednessLeft => 'Solak';

  @override
  String get equipmentNameRequired => 'Bir ad girin';

  @override
  String get validationNumber => 'Bir sayı girin';

  @override
  String get validationWholeNumber => 'Bir tam sayı girin';

  @override
  String get validationPositive => '0’dan büyük olmalıdır';

  @override
  String get validationLetOffRange => '0 ile 100 arasında bir değer girin';

  @override
  String get validationSightMarkDistance => 'Mesafeyi girin';

  @override
  String get validationSightMarkElevation => 'Yüksekliği girin';

  @override
  String get sightMarkScaleHint => 'Ölçek okuması';

  @override
  String get manageEquipment => 'Ekipmanı yönet';

  @override
  String get noneOption => 'Yok';

  @override
  String get roundsTitle => 'Turlar';

  @override
  String get outdoorGroup => 'Açık hava';

  @override
  String get indoorGroup => 'Kapalı salon';

  @override
  String roundSubtitle(int arrows, int distance) {
    final intl.NumberFormat arrowsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String arrowsString = arrowsNumberFormat.format(arrows);
    final intl.NumberFormat distanceNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String distanceString = distanceNumberFormat.format(distance);

    return '$arrowsString ok · $distanceString m';
  }

  @override
  String roundStructureSegment(
    int ends,
    int arrowsPerEnd,
    int total,
    String distance,
    String face,
  ) {
    return '$ends × $arrowsPerEnd = $total ok · $distance m · $face';
  }

  @override
  String get roundScoringTenZone => '10 bölge';

  @override
  String get roundScoringX => 'X halkası';

  @override
  String get roundScoringSixRing => '6 halka, X';

  @override
  String get roundScoringField => '6–1, X yok';

  @override
  String get roundScoringThreeSpot => '3-spot, 10–6';

  @override
  String get roundScoringInnerTen => 'iç 10 = 10, dış sarı 9';

  @override
  String get roundScoringKoaRecurve => 'X10-X10-10';

  @override
  String get roundScoringKoaCompound => 'X10-10-9';

  @override
  String get roundFormatWa720Recurve =>
      'Uluslararası açık hava 720: olimpik yay için uzun mesafe sıralama turu.';

  @override
  String get roundFormatWa720Compound =>
      'Makaralı açık hava 720; 80 cm’lik altı halkalı hedef yüzünde 10–5 puanlama.';

  @override
  String get roundFormatWa720Barebow =>
      'Barebow açık hava 720: 50 m’de 122 cm üzerinde on bölgeli puanlama.';

  @override
  String get roundFormatWa18mRecurve =>
      'Dikey üç spotlu hedef yüzlerinde 18 m salon turu; her spot 10–6 puanlanır.';

  @override
  String get roundFormatWa18mCompound =>
      'Makaralı salon turu: iç on 10, sarının kalanı 9 puan.';

  @override
  String get roundFormatKoa30Recurve =>
      'Olimpik yay için Kings of Archery sıralaması: sarının tamamı 10 puan, iki iç halka X sayılır.';

  @override
  String get roundFormatKoa30Barebow =>
      'Barebow için Kings of Archery sıralaması; olimpik yay kurallarıyla.';

  @override
  String get roundFormatKoa30Compound =>
      'Makaralı için Kings of Archery sıralaması: X ve 10 halkası 10, dış sarı 9 puan.';

  @override
  String get freePractice => 'Serbest antrenman';

  @override
  String get freePracticeHint =>
      'İstediğin turna ve mesafe — istediğin uzunlukta seriler';

  @override
  String get blankBale => 'Boş balya';

  @override
  String get blankBaleHint =>
      'Halkasız ayar — isabetlere dokunun, grubu okuyun';

  @override
  String get baleDiameterLabel => 'Balya';

  @override
  String get nextEnd => 'Sonraki seri';

  @override
  String freePracticeTitle(String distance, String face) {
    return 'Serbest antrenman · $distance m · $face';
  }

  @override
  String get practiceEndsLabel => 'Puanlamadan önce antrenman serileri';

  @override
  String arrowsPerPracticeEnd(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString ok / antrenman serisi';
  }

  @override
  String get arrowsPerEndLabel => 'Seri başına ok';

  @override
  String get lineBreakerTitle => 'Çizgi kırma puanlaması';

  @override
  String get lineBreakerDescription =>
      'WA kuralları: bir çizgiye değen ok üst değeri alır. Kapalıyken, sadece ok ucuna göre katı puanlama.';

  @override
  String get xRingTitle => 'X halkası (iç on)';

  @override
  String get xRingDescription =>
      'İç onluk isabetleri X olarak sayar. Varsayılan olarak hedefe uyar: World Archery X halkasını yalnızca 122/80 cm hedeflerde basar.';

  @override
  String get autoBeginTitle => 'Puanlamayı otomatik başlat';

  @override
  String get autoBeginDescription =>
      'Ayarlanan antrenman uçlarından sonra yüz değişimi sorusu turu kendiliğinden başlatır';

  @override
  String get start => 'Başlat';

  @override
  String get distanceLabel => 'Mesafe';

  @override
  String get faceLabel => 'Hedef';

  @override
  String practiceEndLabel(int index) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);

    return 'Antrenman serisi $indexString';
  }

  @override
  String practiceEndLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Antrenman serisi $indexString/$totalString';
  }

  @override
  String practiceTitle(String title) {
    return '$title — antrenman';
  }

  @override
  String get notScored => 'puanlanmadı';

  @override
  String get practiceNote =>
      'Antrenman okları kaydedilir ama tur puanına asla sayılmaz.';

  @override
  String get beginScoring => 'Puanlamayı başlat';

  @override
  String get keepPracticing => 'Antrenmana devam et';

  @override
  String get facesChangedTitle => 'Antrenmandan sonra hedefler değişti mi?';

  @override
  String get facesChangedBody =>
      'Antrenman okları delik bırakır. Hedefler değiştiyse antrenman delikleri unutulur; değişmediyse, fotoğraf üzerinden puanlama için bilinen delikler olarak sayılır.';

  @override
  String get sameFaces => 'Aynı hedefler';

  @override
  String get changed => 'Değişti';

  @override
  String endLabelTotal(int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Seri $indexString/$totalString';
  }

  @override
  String get addPhotoTooltip => 'Seri fotoğrafı ekle';

  @override
  String get photoAttachedTooltip =>
      'Seri fotoğrafı (görüntülemek veya yeniden çekmek için dokunun)';

  @override
  String get photoReplacedNote =>
      'Fotoğraf değiştirildi — serinin puanları kalır';

  @override
  String get cameraPermissionMessage =>
      'Serileri fotoğraflamak için kamera erişimi gerekiyor — Ayarlar\'dan izin verip geri dönün, ya da iptal edip galeriden bir fotoğraf seçin';

  @override
  String get captureInAppUnavailable =>
      'Uygulama içi kamera kullanılamıyor — sistem kamerası kullanılacak';

  @override
  String get switchToPad => 'Değer tuş takımına geç';

  @override
  String get switchToTarget => 'Hedefe geç';

  @override
  String get captureFailedPlain =>
      'O fotoğraf kullanılamadı — hiçbir şey kaydedilmedi.';

  @override
  String captureFailedHeic(String error) {
    return 'Bu fotoğraf kullanılamadı: desteklenmeyen biçim — platform onu JPEG\'e dönüştüremedi (bu cihazın çözemediği bir HEIC?). ($error)';
  }

  @override
  String get viewPhoto => 'Fotoğrafı görüntüle';

  @override
  String get scoreOnPhoto => 'Bu fotoğrafta puanla';

  @override
  String get retakePhoto => 'Fotoğraf makinesiyle yeniden çek';

  @override
  String get takePhoto => 'Fotoğraf çek';

  @override
  String get chooseFromGallery => 'Galeriden seç';

  @override
  String get noRunRecords => 'Bu fotoğraf için kayıtlı tanıma verisi yok';

  @override
  String get recognitionRuns => 'Tanıma çalışmaları';

  @override
  String get shareRunRecords => 'Tanıma verilerini paylaş';

  @override
  String get close => 'Kapat';

  @override
  String get newPaperFromNextEnd => 'Gelecek seriden yeni hedef';

  @override
  String get newPaperDialogTitle => 'Gelecek seriden yeni hedef mi?';

  @override
  String get newPaperDialogBody =>
      'Delik takibi sıfırlanır: yeni hedefteki oklar önceden açılan deliklerle eşleşmez. Geçerli serideki oklar eski hedefte kalır.';

  @override
  String get markNewPaper => 'Yeni hedefi işaretle';

  @override
  String get endSession => 'Seansı bitir';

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
  String get sessionActionsTooltip => 'Seans işlemleri';

  @override
  String get undoLastArrow => 'Son oku geri al';

  @override
  String duplicateSpotMiss(String notation) {
    return 'Çift spot kaçı: $notation idi, M değer';
  }

  @override
  String wasLabel(String notation) {
    return '$notation idi';
  }

  @override
  String get statTotal => 'Toplam';

  @override
  String get statAvg => 'Ort.';

  @override
  String get statSpread => 'Yayılım';

  @override
  String statSpreadCm(String value) {
    return 'yayılım $value cm';
  }

  @override
  String get noEndsYet => 'Henüz seri yok';

  @override
  String get roundComplete => 'Tur tamamlandı';

  @override
  String avgGroupSpread(String value) {
    return 'ortalama grup yayılımı $value cm';
  }

  @override
  String withEquipmentName(String name) {
    return '$name ile';
  }

  @override
  String get arrowValues => 'Ok değerleri';

  @override
  String get restartRound => 'Turu yeniden başlat';

  @override
  String get newPersonalBest => 'Yeni kişisel rekor';

  @override
  String personalBestLabel(int total) {
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Kişisel rekor $totalString';
  }

  @override
  String get tiesAheadOnCountback => 'Rekorunla eşit — eşitlik bozmada önde';

  @override
  String get tiesBehindOnCountback => 'Rekorunla eşit — eşitlik bozmada geride';

  @override
  String get tiesEqualByCountback =>
      'Rekorunla eşit — eşitlik bozmada berabere';

  @override
  String get autoCalibrationUnavailable => 'Otomatik kalibrasyon yok';

  @override
  String get autoCalibrationFailed => 'Otomatik kalibrasyon başarısız';

  @override
  String calibrationFailedHint(String reason) {
    return '$reason — halkanın dört ucuna dokunun';
  }

  @override
  String get calibrationInvalidPoints =>
      'Bu noktalar bir hedef tanımlamıyor — halkanın dört ucuna tekrar dokunun';

  @override
  String get recalibrate => 'yeniden kalibre et';

  @override
  String get looksLikeSpotFace => 'Bu bir 3-spot hedefe benziyor';

  @override
  String get scoreWithoutPhoto => 'Fotosuz puanla';

  @override
  String get ringsDontMatch => 'Halkalar bu hedefle uyuşmuyor';

  @override
  String get selectionQuestion => 'Hangi hedef? Doğru olana dokunun';

  @override
  String selectTargetSemantics(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'Hedef $numberString seç';
  }

  @override
  String get recognizing => 'Tanınıyor…';

  @override
  String get recognitionFailed => 'Tanıma başarısız — puanlamak için dokunun';

  @override
  String arrowsMissing(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ok eksik — nereye gittiklerine dokunun',
      one: '$countString ok eksik — nereye gittiğine dokunun',
    );
    return '$_temp0';
  }

  @override
  String get calibrating => 'Kalibre ediliyor…';

  @override
  String calibrationPrompt(String edge, int index, int total) {
    final intl.NumberFormat indexNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String indexString = indexNumberFormat.format(index);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Dış halkanın $edge kenarına dokunun ($totalString / $indexString)';
  }

  @override
  String get edgeTop => 'üst';

  @override
  String get edgeRight => 'sağ';

  @override
  String get edgeBottom => 'alt';

  @override
  String get edgeLeft => 'sol';

  @override
  String get dataSectionTitle => 'Veriler';

  @override
  String get exportDataTitle => 'Verileri dışa aktar';

  @override
  String get exportDataDescription =>
      'Tüm seansları, fotoğrafları ve tanıma kayıtlarını içeren tek bir arşiv, paylaşım üzerinden kaydedilir. Uygulama ayarları dahil değildir.';

  @override
  String get importDataTitle => 'Verileri içe aktar';

  @override
  String get importDataDescription =>
      'Bir dışa aktarmayı geri yükler, bu cihazda saklanan her şeyin yerine. Uygulama ayarlarına dokunulmaz.';

  @override
  String get importConfirmTitle => 'Tüm veriler değiştirilsin mi?';

  @override
  String get importConfirmBody =>
      'Yedek, bu cihazdaki her seansı, fotoğrafı ve ekipman profilini değiştirir. Geri alınamaz.';

  @override
  String get importConfirmAction => 'Değiştir';

  @override
  String get importSuccess => 'Yedek geri yüklendi';

  @override
  String exportFailed(String error) {
    return 'Dışa aktarma başarısız: $error';
  }

  @override
  String importFailed(String error) {
    return 'İçe aktarma başarısız: $error';
  }

  @override
  String get importNotBackup => 'Bu dosya bir Upshot yedeği değil';

  @override
  String get importNewerSchema =>
      'Yedek daha yeni bir uygulama sürümünden — önce uygulamayı güncelleyin';

  @override
  String get importCorrupt => 'Yedek bozuk';

  @override
  String get importSessionActive =>
      'İçe aktarmadan önce geçerli seansı bitirin';

  @override
  String get adminTitle => 'Yönetim';

  @override
  String get adminDescription =>
      'Hizmet operatörünün araçları: kayıt kodları, bekleyen istekler, cihaz yükseltme';

  @override
  String adminPendingCount(Object count) {
    return '$count kayıt talepsi bekliyor';
  }

  @override
  String get adminConnectionTitle => 'Hizmet bağlantısı';

  @override
  String get adminEndpointLabel => 'Hizmet uç noktası';

  @override
  String get adminTokenLabel => 'Yönetici belirteci';

  @override
  String get adminSecretLabel => 'Yükseltme sırrı';

  @override
  String get adminSecretHint =>
      'Bu cihazın yükseltilmesinden — imzası artı bu sır yönetim yüzeyini açar';

  @override
  String get adminCheckConnection => 'Bağlantıyı denetle';

  @override
  String adminServiceVersion(String version) {
    return 'Hizmet sürümü: $version';
  }

  @override
  String get adminNotConfigured =>
      'Önce uç noktayı ve bir yönetici kimlik bilgisi ayarlayın — belirteç veya bu cihazın yükseltme sırrı';

  @override
  String get adminBadEndpoint => 'Uç nokta geçerli bir URL değil';

  @override
  String get endpointInsecure =>
      'Uç nokta https kullanmalı — düz http yalnızca localhost için';

  @override
  String get adminCodesTitle => 'Kayıt kodları';

  @override
  String get adminMintCodes => 'Kod oluştur';

  @override
  String adminCodeExpires(String date) {
    return '$date tarihine kadar geçerli';
  }

  @override
  String get adminCopyCode => 'Kodu kopyala';

  @override
  String get adminCodeCopied => 'Kod kopyalandı';

  @override
  String get adminPendingTitle => 'Bekleyen istekler';

  @override
  String get adminPendingEmpty =>
      'Bekleyen istek yok. Yeniden kontrol etmek için yenileyin.';

  @override
  String adminPendingSince(String date) {
    return 'İstek tarihi: $date';
  }

  @override
  String get adminRefresh => 'Yenile';

  @override
  String get adminApprove => 'Onayla';

  @override
  String get adminReject => 'Reddet';

  @override
  String get adminPromoteTitle => 'Bir cihazı yükselt';

  @override
  String get adminPromoteDescription =>
      'Kayıtlı bir cihaza cihaz kimliği üzerinden yönetici hakları ver';

  @override
  String get adminPromoteDeviceIdLabel => 'Cihaz kimliği';

  @override
  String get adminPromoteAction => 'Yükselt';

  @override
  String adminPromoted(String adminId) {
    return 'Yükseltildi; yönetici kimliği $adminId';
  }

  @override
  String get adminPromotedSecretTitle => 'Yükseltme sırrı';

  @override
  String get adminPromotedSecretBody =>
      'Bunu yükseltilen cihazın sahibine iletin: onun yönetim ekranındaki Yükseltme sırrı alanına girilir ve yalnızca bu bir kez gösterilir.';

  @override
  String get adminPromotedSecretCopy => 'Sırrı kopyala';

  @override
  String get adminSecretCopied => 'Sır kopyalandı';

  @override
  String adminActionFailed(String error) {
    return 'İşlem başarısız: $error';
  }

  @override
  String get recognitionDataToggleTitle => 'Tanıma verilerini paylaş';

  @override
  String get recognitionDataToggleDescription =>
      'İsteğe bağlı — onay ekranında gönderilecekler tam olarak gösterilir';

  @override
  String get consentPolicyLink => 'Tam gizlilik politikası';

  @override
  String get consentEnable => 'Etkinleştir';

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
  String get aboutAuthorsTitle => 'Yazarlar';

  @override
  String get aboutAcknowledgement => 'Millennium Archers’ın desteğiyle';

  @override
  String get aboutLicenseTitle => 'Lisans';

  @override
  String get aboutSupportTitle => 'Projeyi destekleyin';

  @override
  String get enrollmentTitle => 'Kayıt';

  @override
  String get enrollmentDescription =>
      'Bu cihazı tanıma verisi programına kaydet';

  @override
  String get enrollmentAppTokenLabel => 'Uygulama token\'ı';

  @override
  String get enrollmentStatusTitle => 'Durum';

  @override
  String get enrollmentUnknown => 'Henüz kayıtlı değil';

  @override
  String get enrollmentEnrolled => 'Kayıtlı — bu cihaz katkıda bulunabilir';

  @override
  String get enrollmentPending => 'Onay bekliyor — kararı işletici verir';

  @override
  String get enrollmentRejected =>
      'Reddedildi — yeniden isteyin veya bir kod kullanın';

  @override
  String get enrollmentExpired => 'İstek süresi doldu — yeniden deneyin';

  @override
  String get enrollmentDead =>
      'Bu kimlik hizmette silindi. Silme kalıcıdır: geri dönüşün tek yolu yeni bir kimlikle başlamaktır.';

  @override
  String get enrollmentStartFresh => 'Yeniden başla';

  @override
  String get enrollmentCodeLabel => 'Kayıt kodu';

  @override
  String get enrollmentEnroll => 'Kaydet';

  @override
  String get enrollmentScan => 'Kodu tara';

  @override
  String get enrollmentRequest => 'Erişim iste';

  @override
  String get enrollmentCheck => 'Durumu kontrol et';

  @override
  String get enrollmentContact => 'İşleticiyle iletişime geç';

  @override
  String get enrollmentPendingHint =>
      'Talepler elle incelenir. Kişisel hiçbir şey toplanmaz ya da gerekmez — işletici yalnızca yukarıdaki cihaz kimliğini görür.';

  @override
  String get enrollmentNotConfiguredEndpoint =>
      'Önce uç noktayı (yönetim ekranı) ayarlayın';

  @override
  String get enrollmentNotConfiguredAppToken =>
      'Önce uygulama token\'ını girin';

  @override
  String get enrollmentCodeRequired => 'Önce bir kayıt kodu girin';

  @override
  String get qrScanTitle => 'Kayıt kodunu tara';

  @override
  String enrollmentConfirmTitle(String host) {
    return '$host adresine bağlanılsın mı?';
  }

  @override
  String enrollmentConfirmBody(String host) {
    return 'Bu kayıt kodu $host adresinden geliyor. Katkıda bulunduğunuz çalışma kayıtları ve fotoğraflar oraya gönderilecek.';
  }

  @override
  String get enrollmentConfirmAction => 'Bağlan';

  @override
  String get enrollmentQrUnsupported =>
      'Bu QR kodu uygulamanın daha yeni bir sürümünü gerektiriyor.';

  @override
  String get enrollmentAppTokenRefused =>
      'Hizmet bu uygulamanın token\'ını reddetti. Elle girdiyseniz kontrol edin; değilse bu uygulama sürümü çok eski — güncelleyin.';

  @override
  String get dismissProposal => 'Bu öneriyi reddet';

  @override
  String proposalSemantics(String value) {
    return 'Ok önerisi, değer $value — onaylamak için dokunun';
  }

  @override
  String promotableSemantics(String value) {
    return 'Bilinen delik, değer $value — bu seriye saymak için dokunun';
  }

  @override
  String get enrollmentDeleteData => 'Verilerinizi hizmetten silin';

  @override
  String get enrollmentDeleteDataDescription =>
      'Yüklenen her çalışma kaydı ve fotoğraf hizmetten kalıcı olarak çıkar; bu telefondaki hiçbir şeye dokunulmaz';

  @override
  String get enrollmentDeleteConfirmTitle => 'Her şey silinsin mi?';

  @override
  String get enrollmentDeleteConfirmBody =>
      'Bu cihazın yüklediği tüm çalışma kayıtları ve fotoğraflar hizmetten kalıcı olarak silinir. Bu, bu telefonda saklanan hiçbir şeyi etkilemez.';

  @override
  String get enrollmentDeleteConfirmAction => 'Sil';

  @override
  String enrollmentDeleted(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'Hizmetten $countString nesne silindi';
  }

  @override
  String sheetCalibrationPrompt(
    String edge,
    String spot,
    int index,
    int total,
  ) {
    return '$spot hedefinin dış halkasının $edge kenarına dokunun ($total / $index)';
  }

  @override
  String get sheetSpotTop => 'üst';

  @override
  String get sheetSpotMiddle => 'orta';

  @override
  String get sheetSpotBottom => 'alt';

  @override
  String get sheetSpotBottomLeft => 'sol alt';

  @override
  String get sheetSpotBottomRight => 'sağ alt';

  @override
  String spotsFromLayout(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString hedef sayfa düzenine göre yerleştirildi',
      one: '$countString hedef sayfa düzenine göre yerleştirildi',
    );
    return '$_temp0';
  }

  @override
  String get taskASectionTitle => 'İsabet algılama';

  @override
  String get sessionReflectionTitle => 'Seans yansıması';

  @override
  String get sessionReflectionAddButton => 'Yansıma ekle';

  @override
  String get sessionReflectionEditButton => 'Yansımayı düzenle';

  @override
  String get sessionReflectionViewButton => 'Yansımayı görüntüle';

  @override
  String get sessionReflectionOptionalNote =>
      'Tüm metin alanları isteğe bağlıdır.';

  @override
  String get reflectionFeelingTitle => 'Bugün kendinizi nasıl hissettiniz?';

  @override
  String get reflectionFeelingGreat => 'Harika';

  @override
  String get reflectionFeelingGood => 'İyi';

  @override
  String get reflectionFeelingOkay => 'Fena değil';

  @override
  String get reflectionFeelingBad => 'Kötü';

  @override
  String get reflectionFitnessTitle => 'Kondisyonunuz / enerjiniz nasıldı?';

  @override
  String get reflectionFitnessHigh => 'Yüksek';

  @override
  String get reflectionFitnessGood => 'İyi';

  @override
  String get reflectionFitnessLow => 'Düşük';

  @override
  String get reflectionFitnessExhausted => 'Bitkin';

  @override
  String get reflectionFocusTitle => 'Ana odağınız neydi?';

  @override
  String get reflectionFocusTechnique => 'Teknik';

  @override
  String get reflectionFocusConsistency => 'Tutarlılık';

  @override
  String get reflectionFocusMental => 'Zihinsel odak';

  @override
  String get reflectionFocusScoring => 'Puanlama / performans';

  @override
  String get reflectionFocusPhysical => 'Fiziksel antrenman';

  @override
  String get reflectionFocusOther => 'Diğer';

  @override
  String get reflectionFocusDetailsLabel => 'Odak ayrıntıları';

  @override
  String get reflectionProgressTitle => 'Gelişme kaydettiniz mi?';

  @override
  String get reflectionProgressYes => 'Evet';

  @override
  String get reflectionProgressSome => 'Kısmen';

  @override
  String get reflectionProgressNo => 'Hayır';

  @override
  String reflectionProgressSummary(String progress) {
    return 'Gelişme: $progress';
  }

  @override
  String get reflectionWentWellTitle => 'Neler iyi gitti?';

  @override
  String get reflectionImprovedTitle => 'Neler iyileştirilebilir?';

  @override
  String get reflectionNotesTitle => 'Notlar';

  @override
  String get saveReflection => 'Yansımayı kaydet';

  @override
  String get sessionReflectionLoadFailed => 'Yansıma yüklenemedi.';

  @override
  String get sessionReflectionSaveFailed => 'Yansıma kaydedilemedi.';

  @override
  String get retry => 'Yeniden dene';
}
