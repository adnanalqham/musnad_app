import 'civilization.dart';
import 'historical_site.dart';
import 'media_asset.dart';
import 'taxonomy_and_sources.dart';

class PublicAuthor {
  const PublicAuthor({
    required this.id,
    this.displayNameAr,
    this.displayNameEn,
    this.titleAr,
    this.titleEn,
    this.bioAr,
    this.bioEn,
  });

  final int id;
  final String? displayNameAr;
  final String? displayNameEn;
  final String? titleAr;
  final String? titleEn;
  final String? bioAr;
  final String? bioEn;

  String localizedName(String locale) => locale == 'en'
      ? (displayNameEn ?? displayNameAr ?? 'MUSNAD Editorial')
      : (displayNameAr ?? displayNameEn ?? 'هيئة التحرير');

  String? localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
}

class ArticleTranslation {
  const ArticleTranslation({
    required this.id,
    required this.articleId,
    required this.locale,
    required this.title,
    this.excerpt,
    this.bodyHtml,
    required this.translationStatus,
    this.lastReviewedAt,
  });

  final int id;
  final int articleId;
  final String locale;
  final String title;
  final String? excerpt;
  final String? bodyHtml;
  final String translationStatus;
  final String? lastReviewedAt;
}

class Article {
  const Article({
    required this.id,
    required this.slug,
    this.categoryId,
    this.civilizationId,
    this.historicalSiteId,
    this.authorUserId,
    this.heroMediaId,
    required this.isFeatured,
    required this.workflowStatus,
    required this.readingMinutes,
    this.publishedAt,
    this.lastReviewedAt,
    this.category,
    this.civilization,
    this.site,
    this.author,
    this.heroMedia,
    this.translations = const [],
    this.tags = const [],
  });

  final int id;
  final String slug;
  final int? categoryId;
  final int? civilizationId;
  final int? historicalSiteId;
  final int? authorUserId;
  final int? heroMediaId;
  final bool isFeatured;
  final String workflowStatus;
  final int readingMinutes;
  final String? publishedAt;
  final String? lastReviewedAt;
  final Category? category;
  final Civilization? civilization;
  final HistoricalSite? site;
  final PublicAuthor? author;
  final MediaAsset? heroMedia;
  final List<ArticleTranslation> translations;
  final List<TagItem> tags;

  ArticleTranslation? publishedTranslation(String locale) {
    for (final t in translations) {
      if (t.locale == locale && t.translationStatus == 'published') return t;
    }
    return null;
  }

  bool hasPublishedTranslation(String locale) =>
      publishedTranslation(locale) != null;

  String formattedDate() {
    if (publishedAt == null || publishedAt!.isEmpty) return '';
    return publishedAt!.split(' ').first.split('T').first;
  }
}

class PageRecord {
  const PageRecord({
    required this.id,
    required this.slug,
    required this.titleAr,
    required this.titleEn,
    this.subtitleAr,
    this.subtitleEn,
    this.bodyArHtml,
    this.bodyEnHtml,
    required this.isPublished,
    required this.showInFooter,
    this.lastReviewedAt,
  });

  final int id;
  final String slug;
  final String titleAr;
  final String titleEn;
  final String? subtitleAr;
  final String? subtitleEn;
  final String? bodyArHtml;
  final String? bodyEnHtml;
  final bool isPublished;
  final bool showInFooter;
  final String? lastReviewedAt;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String? localizedSubtitle(String locale) =>
      locale == 'en' ? subtitleEn : subtitleAr;
  String? localizedBody(String locale) =>
      locale == 'en' ? bodyEnHtml : bodyArHtml;
}

class SearchResultItem {
  const SearchResultItem({
    required this.entityType,
    required this.entityId,
    this.slug,
    required this.titleAr,
    required this.titleEn,
    this.subtitleAr,
    this.subtitleEn,
    this.thumbAssetPath,
    required this.localeArPublished,
    required this.localeEnPublished,
  });

  final String entityType;
  final int entityId;
  final String? slug;
  final String titleAr;
  final String titleEn;
  final String? subtitleAr;
  final String? subtitleEn;
  final String? thumbAssetPath;
  final bool localeArPublished;
  final bool localeEnPublished;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String? localizedSubtitle(String locale) =>
      locale == 'en' ? subtitleEn : subtitleAr;
}

class SavedFavorite {
  const SavedFavorite({
    required this.entityType,
    required this.entityId,
    required this.createdAt,
    this.titleAr,
    this.titleEn,
    this.subtitleAr,
    this.subtitleEn,
    this.thumbAssetPath,
  });

  final String entityType;
  final int entityId;
  final String createdAt;
  final String? titleAr;
  final String? titleEn;
  final String? subtitleAr;
  final String? subtitleEn;
  final String? thumbAssetPath;

  String localizedTitle(String locale) =>
      locale == 'en' ? (titleEn ?? titleAr ?? '') : (titleAr ?? titleEn ?? '');
  String? localizedSubtitle(String locale) =>
      locale == 'en' ? subtitleEn : subtitleAr;
}

class SavedBookmark {
  const SavedBookmark({
    required this.entityType,
    required this.entityId,
    required this.tag,
    required this.note,
    required this.createdAt,
    required this.updatedAt,
    this.titleAr,
    this.titleEn,
    this.subtitleAr,
    this.subtitleEn,
    this.thumbAssetPath,
  });

  final String entityType;
  final int entityId;
  final String tag;
  final String note;
  final String createdAt;
  final String updatedAt;
  final String? titleAr;
  final String? titleEn;
  final String? subtitleAr;
  final String? subtitleEn;
  final String? thumbAssetPath;

  String localizedTitle(String locale) =>
      locale == 'en' ? (titleEn ?? titleAr ?? '') : (titleAr ?? titleEn ?? '');
  String? localizedSubtitle(String locale) =>
      locale == 'en' ? subtitleEn : subtitleAr;
}
