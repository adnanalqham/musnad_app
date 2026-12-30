import 'civilization.dart';
import 'historical_site.dart';
import 'media_asset.dart';

class Inscription {
  const Inscription({
    required this.id,
    required this.code,
    required this.slug,
    this.civilizationId,
    this.historicalSiteId,
    this.mediaId,
    required this.titleAr,
    required this.titleEn,
    required this.scriptType,
    required this.writingDirection,
    this.materialAr,
    this.materialEn,
    this.dateLabelAr,
    this.dateLabelEn,
    this.currentLocationAr,
    this.currentLocationEn,
    this.musnadText,
    this.transliteration,
    this.translationAr,
    this.translationEn,
    this.scholarlyNoteAr,
    this.scholarlyNoteEn,
    this.readingLimitsAr,
    this.readingLimitsEn,
    this.externalCorpusUrl,
    required this.workflowStatus,
    this.media,
    this.civilization,
    this.site,
  });

  final int id;
  final String code;
  final String slug;
  final int? civilizationId;
  final int? historicalSiteId;
  final int? mediaId;
  final String titleAr;
  final String titleEn;
  final String scriptType;
  final String writingDirection;
  final String? materialAr;
  final String? materialEn;
  final String? dateLabelAr;
  final String? dateLabelEn;
  final String? currentLocationAr;
  final String? currentLocationEn;
  final String? musnadText;
  final String? transliteration;
  final String? translationAr;
  final String? translationEn;
  final String? scholarlyNoteAr;
  final String? scholarlyNoteEn;
  final String? readingLimitsAr;
  final String? readingLimitsEn;
  final String? externalCorpusUrl;
  final String workflowStatus;
  final MediaAsset? media;
  final Civilization? civilization;
  final HistoricalSite? site;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String? localizedMaterial(String locale) =>
      locale == 'en' ? materialEn : materialAr;
  String? localizedDate(String locale) =>
      locale == 'en' ? dateLabelEn : dateLabelAr;
  String? localizedLocation(String locale) =>
      locale == 'en' ? currentLocationEn : currentLocationAr;
  String? localizedTranslation(String locale) =>
      locale == 'en' ? translationEn : translationAr;
  String? localizedNote(String locale) =>
      locale == 'en' ? scholarlyNoteEn : scholarlyNoteAr;
  String? localizedLimits(String locale) =>
      locale == 'en' ? readingLimitsEn : readingLimitsAr;
}

class MusnadLetter {
  const MusnadLetter({
    required this.sortOrder,
    required this.glyph,
    required this.codePoint,
    required this.nameEn,
    required this.nameAr,
    required this.translit,
    required this.arabicEquiv,
    required this.isWordDivider,
  });

  final int sortOrder;
  final String glyph;
  final String codePoint;
  final String nameEn;
  final String nameAr;
  final String translit;
  final String arabicEquiv;
  final bool isWordDivider;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
}

class EpigraphyDatabase {
  const EpigraphyDatabase({
    required this.id,
    required this.name,
    required this.institution,
    required this.url,
    required this.descAr,
    required this.descEn,
    required this.sortOrder,
  });

  final int id;
  final String name;
  final String institution;
  final String url;
  final String descAr;
  final String descEn;
  final int sortOrder;

  String localizedDesc(String locale) => locale == 'en' ? descEn : descAr;
}
