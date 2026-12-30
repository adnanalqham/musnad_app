import '../../core/constants/app_constants.dart';
import 'media_asset.dart';

class TimelineEntry {
  const TimelineEntry({
    required this.period,
    required this.event,
    this.source,
  });

  final String period;
  final String event;
  final String? source;
}

class CivilizationTranslation {
  const CivilizationTranslation({
    required this.id,
    required this.civilizationId,
    required this.locale,
    required this.name,
    this.tagline,
    this.summary,
    this.overviewHtml,
    this.geographyHtml,
    this.timeline = const [],
    this.languageScriptHtml,
    this.economyArchitectureHtml,
    required this.translationStatus,
    this.lastReviewedAt,
  });

  final int id;
  final int civilizationId;
  final String locale;
  final String name;
  final String? tagline;
  final String? summary;
  final String? overviewHtml;
  final String? geographyHtml;
  final List<TimelineEntry> timeline;
  final String? languageScriptHtml;
  final String? economyArchitectureHtml;
  final String translationStatus;
  final String? lastReviewedAt;
}

class HistoricalFigure {
  const HistoricalFigure({
    required this.id,
    this.civilizationId,
    this.mediaId,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    this.epithetAr,
    this.epithetEn,
    this.eraLabelAr,
    this.eraLabelEn,
    required this.isDateDisputed,
    this.bioAr,
    this.bioEn,
    required this.workflowStatus,
    this.media,
  });

  final int id;
  final int? civilizationId;
  final int? mediaId;
  final String slug;
  final String nameAr;
  final String nameEn;
  final String? epithetAr;
  final String? epithetEn;
  final String? eraLabelAr;
  final String? eraLabelEn;
  final bool isDateDisputed;
  final String? bioAr;
  final String? bioEn;
  final String workflowStatus;
  final MediaAsset? media;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
  String? localizedEpithet(String locale) =>
      locale == 'en' ? epithetEn : epithetAr;
  String? localizedEra(String locale) =>
      locale == 'en' ? eraLabelEn : eraLabelAr;
  String? localizedBio(String locale) => locale == 'en' ? bioEn : bioAr;
}

class Civilization {
  const Civilization({
    required this.id,
    required this.slug,
    this.heroMediaId,
    this.periodStartLabel,
    this.periodEndLabel,
    required this.periodIsApproximate,
    this.regionAr,
    this.regionEn,
    this.capitalAr,
    this.capitalEn,
    required this.accentColor,
    required this.workflowStatus,
    required this.sortOrder,
    this.heroMedia,
    this.translations = const [],
    this.sitesCount = 0,
    this.inscriptionsCount = 0,
    this.booksCount = 0,
  });

  final int id;
  final String slug;
  final int? heroMediaId;
  final String? periodStartLabel;
  final String? periodEndLabel;
  final bool periodIsApproximate;
  final String? regionAr;
  final String? regionEn;
  final String? capitalAr;
  final String? capitalEn;
  final String accentColor;
  final String workflowStatus;
  final int sortOrder;
  final MediaAsset? heroMedia;
  final List<CivilizationTranslation> translations;
  final int sitesCount;
  final int inscriptionsCount;
  final int booksCount;

  CivilizationTranslation? translation(String locale) {
    for (final t in translations) {
      if (t.locale == locale && t.translationStatus == 'published') return t;
    }
    return translations.isNotEmpty ? translations.first : null;
  }

  String localizedName(String locale) => translation(locale)?.name ?? slug;
  String? localizedRegion(String locale) =>
      locale == 'en' ? regionEn : regionAr;
  String? localizedCapital(String locale) =>
      locale == 'en' ? capitalEn : capitalAr;

  String localizedPeriod(String locale) {
    var start = (periodStartLabel ?? '').trim();
    var end = (periodEndLabel ?? '').trim();
    if (locale == 'ar') {
      start = AppConstants.formatPeriodPartAr(start);
      end = AppConstants.formatPeriodPartAr(end);
    }
    final range = end.isNotEmpty ? '$start – $end' : start;
    if (range.isEmpty) return '';
    if (periodIsApproximate) {
      return locale == 'en' ? 'c. $range' : 'نحو $range';
    }
    return range;
  }
}
