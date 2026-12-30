import '../../core/constants/app_constants.dart';
import 'civilization.dart';
import 'media_asset.dart';

class SiteTranslation {
  const SiteTranslation({
    required this.id,
    required this.historicalSiteId,
    required this.locale,
    required this.name,
    this.excerpt,
    this.descriptionHtml,
    this.significanceHtml,
    this.featuresHtml,
    required this.translationStatus,
    this.lastReviewedAt,
  });

  final int id;
  final int historicalSiteId;
  final String locale;
  final String name;
  final String? excerpt;
  final String? descriptionHtml;
  final String? significanceHtml;
  final String? featuresHtml;
  final String translationStatus;
  final String? lastReviewedAt;
}

class SiteGalleryItem {
  const SiteGalleryItem({
    required this.media,
    required this.sortOrder,
    this.captionAr,
    this.captionEn,
  });

  final MediaAsset media;
  final int sortOrder;
  final String? captionAr;
  final String? captionEn;

  String? localizedCaption(String locale) =>
      (locale == 'en' ? captionEn : captionAr) ?? media.localizedCaption(locale);
}

class HistoricalSite {
  const HistoricalSite({
    required this.id,
    required this.slug,
    this.categoryId,
    required this.siteType,
    required this.governorateAr,
    required this.governorateEn,
    this.latitude,
    this.longitude,
    this.coordSourceNote,
    required this.coordIsApproximate,
    this.periodLabelAr,
    this.periodLabelEn,
    this.heroMediaId,
    required this.isFeatured,
    required this.workflowStatus,
    required this.sortOrder,
    this.heroMedia,
    this.translations = const [],
    this.civilizations = const [],
  });

  final int id;
  final String slug;
  final int? categoryId;
  final String siteType;
  final String governorateAr;
  final String governorateEn;
  final double? latitude;
  final double? longitude;
  final String? coordSourceNote;
  final bool coordIsApproximate;
  final String? periodLabelAr;
  final String? periodLabelEn;
  final int? heroMediaId;
  final bool isFeatured;
  final String workflowStatus;
  final int sortOrder;
  final MediaAsset? heroMedia;
  final List<SiteTranslation> translations;
  final List<Civilization> civilizations;

  SiteTranslation? translation(String locale) {
    for (final t in translations) {
      if (t.locale == locale && t.translationStatus == 'published') return t;
    }
    return translations.isNotEmpty ? translations.first : null;
  }

  String localizedName(String locale) => translation(locale)?.name ?? slug;
  String localizedGovernorate(String locale) =>
      locale == 'en' ? governorateEn : governorateAr;
  String? localizedPeriod(String locale) =>
      locale == 'en' ? periodLabelEn : periodLabelAr;
  String siteTypeLabel(String locale) =>
      AppConstants.siteTypeLabel(siteType, locale);

  bool get isOutsideYemen => slug == 'met-south-arabia-collection';
  bool get hasCoordinates => latitude != null && longitude != null;
}
