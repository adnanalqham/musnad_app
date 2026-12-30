import 'dart:convert';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/book.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/historical_site.dart';
import '../../domain/entities/inscription.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/taxonomy_and_sources.dart';

/// Pure mapping functions from SQLite rows to domain entities.
abstract final class DbMappers {
  static MediaAsset mediaFromRow(Map<String, Object?> r, {String prefix = ''}) {
    return MediaAsset(
      id: (r['${prefix}id'] as num).toInt(),
      uuid: r['${prefix}uuid'] as String,
      titleAr: r['${prefix}title_ar'] as String,
      titleEn: r['${prefix}title_en'] as String,
      path: r['${prefix}path'] as String,
      webpPath: r['${prefix}webp_path'] as String?,
      thumbPath: r['${prefix}thumb_path'] as String?,
      assetPath: r['${prefix}asset_path'] as String,
      thumbAssetPath: r['${prefix}thumb_asset_path'] as String,
      isDirectlyLinked: ((r['${prefix}is_directly_linked'] as num?) ?? 1) == 1,
      mimeType: r['${prefix}mime_type'] as String,
      fileSize: ((r['${prefix}file_size'] as num?) ?? 0).toInt(),
      width: (r['${prefix}width'] as num?)?.toInt(),
      height: (r['${prefix}height'] as num?)?.toInt(),
      sourceUrl: r['${prefix}source_url'] as String?,
      sourceInstitution: r['${prefix}source_institution'] as String?,
      creator: r['${prefix}creator'] as String?,
      licenseName: r['${prefix}license_name'] as String?,
      licenseUrl: r['${prefix}license_url'] as String?,
      attributionText: r['${prefix}attribution_text'] as String?,
      accessedAt: r['${prefix}accessed_at'] as String?,
      altAr: r['${prefix}alt_ar'] as String?,
      altEn: r['${prefix}alt_en'] as String?,
      captionAr: r['${prefix}caption_ar'] as String?,
      captionEn: r['${prefix}caption_en'] as String?,
      locationNote: r['${prefix}location_note'] as String?,
      isDocumentary: ((r['${prefix}is_documentary'] as num?) ?? 1) == 1,
      isAiGenerated: ((r['${prefix}is_ai_generated'] as num?) ?? 0) == 1,
    );
  }

  static Category categoryFromRow(Map<String, Object?> r) {
    return Category(
      id: (r['id'] as num).toInt(),
      scope: r['scope'] as String,
      slug: r['slug'] as String,
      nameAr: r['name_ar'] as String,
      nameEn: r['name_en'] as String,
      descriptionAr: r['description_ar'] as String?,
      descriptionEn: r['description_en'] as String?,
      parentId: (r['parent_id'] as num?)?.toInt(),
      sortOrder: ((r['sort_order'] as num?) ?? 0).toInt(),
    );
  }

  static TagItem tagFromRow(Map<String, Object?> r) {
    return TagItem(
      id: (r['id'] as num).toInt(),
      slug: r['slug'] as String,
      nameAr: r['name_ar'] as String,
      nameEn: r['name_en'] as String,
    );
  }

  static SourceRecord sourceFromRow(Map<String, Object?> r, {String prefix = ''}) {
    return SourceRecord(
      id: (r['${prefix}id'] as num).toInt(),
      slug: r['${prefix}slug'] as String,
      title: r['${prefix}title'] as String,
      authorOrInstitution: r['${prefix}author_or_institution'] as String,
      year: r['${prefix}year'] as String?,
      sourceType: r['${prefix}source_type'] as String,
      publisher: r['${prefix}publisher'] as String?,
      isbnOrDoi: r['${prefix}isbn_or_doi'] as String?,
      url: r['${prefix}url'] as String?,
      accessedAt: r['${prefix}accessed_at'] as String?,
      notesAr: r['${prefix}notes_ar'] as String?,
      notesEn: r['${prefix}notes_en'] as String?,
      isVerified: ((r['${prefix}is_verified'] as num?) ?? 0) == 1,
    );
  }

  static CivilizationTranslation civTranslationFromRow(Map<String, Object?> r) {
    final timelineRaw = r['timeline_json'] as String?;
    final timeline = <TimelineEntry>[];
    if (timelineRaw != null && timelineRaw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(timelineRaw);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              timeline.add(TimelineEntry(
                period: item['period']?.toString() ?? '',
                event: item['event']?.toString() ?? '',
                source: item['source']?.toString(),
              ));
            }
          }
        }
      } catch (_) {
        // Leave timeline empty if malformed
      }
    }
    return CivilizationTranslation(
      id: (r['id'] as num).toInt(),
      civilizationId: (r['civilization_id'] as num).toInt(),
      locale: r['locale'] as String,
      name: r['name'] as String,
      tagline: r['tagline'] as String?,
      summary: r['summary'] as String?,
      overviewHtml: r['overview_html'] as String?,
      geographyHtml: r['geography_html'] as String?,
      timeline: timeline,
      languageScriptHtml: r['language_script_html'] as String?,
      economyArchitectureHtml: r['economy_architecture_html'] as String?,
      translationStatus: r['translation_status'] as String,
      lastReviewedAt: r['last_reviewed_at'] as String?,
    );
  }

  static SiteTranslation siteTranslationFromRow(Map<String, Object?> r) {
    return SiteTranslation(
      id: (r['id'] as num).toInt(),
      historicalSiteId: (r['historical_site_id'] as num).toInt(),
      locale: r['locale'] as String,
      name: r['name'] as String,
      excerpt: r['excerpt'] as String?,
      descriptionHtml: r['description_html'] as String?,
      significanceHtml: r['significance_html'] as String?,
      featuresHtml: r['features_html'] as String?,
      translationStatus: r['translation_status'] as String,
      lastReviewedAt: r['last_reviewed_at'] as String?,
    );
  }

  static ArticleTranslation articleTranslationFromRow(Map<String, Object?> r) {
    return ArticleTranslation(
      id: (r['id'] as num).toInt(),
      articleId: (r['article_id'] as num).toInt(),
      locale: r['locale'] as String,
      title: r['title'] as String,
      excerpt: r['excerpt'] as String?,
      bodyHtml: r['body_html'] as String?,
      translationStatus: r['translation_status'] as String,
      lastReviewedAt: r['last_reviewed_at'] as String?,
    );
  }

  static MusnadLetter musnadLetterFromRow(Map<String, Object?> r) {
    return MusnadLetter(
      sortOrder: (r['sort_order'] as num).toInt(),
      glyph: r['glyph'] as String,
      codePoint: r['code_point'] as String,
      nameEn: r['name_en'] as String,
      nameAr: r['name_ar'] as String,
      translit: r['translit'] as String,
      arabicEquiv: r['arabic_equiv'] as String,
      isWordDivider: ((r['is_word_divider'] as num?) ?? 0) == 1,
    );
  }

  static EpigraphyDatabase epigraphyDbFromRow(Map<String, Object?> r) {
    return EpigraphyDatabase(
      id: (r['id'] as num).toInt(),
      name: r['name'] as String,
      institution: r['institution'] as String,
      url: r['url'] as String,
      descAr: r['desc_ar'] as String,
      descEn: r['desc_en'] as String,
      sortOrder: ((r['sort_order'] as num?) ?? 0).toInt(),
    );
  }

  static Author authorFromRow(Map<String, Object?> r) {
    return Author(
      id: (r['id'] as num).toInt(),
      slug: r['slug'] as String,
      nameAr: r['name_ar'] as String,
      nameEn: r['name_en'] as String,
      bioAr: r['bio_ar'] as String?,
      bioEn: r['bio_en'] as String?,
      roleType: (r['role_type'] as String?) ?? 'author',
      contribution: (r['contribution'] as String?) ?? 'author',
    );
  }

  static Publisher publisherFromRow(Map<String, Object?> r) {
    return Publisher(
      id: (r['id'] as num).toInt(),
      slug: r['slug'] as String,
      nameAr: r['name_ar'] as String,
      nameEn: r['name_en'] as String,
      countryAr: r['country_ar'] as String?,
      countryEn: r['country_en'] as String?,
      websiteUrl: r['website_url'] as String?,
    );
  }

  static BookLink bookLinkFromRow(Map<String, Object?> r) {
    return BookLink(
      id: (r['id'] as num).toInt(),
      bookId: (r['book_id'] as num).toInt(),
      entityName: r['entity_name'] as String,
      linkType: r['link_type'] as String,
      labelAr: r['label_ar'] as String,
      labelEn: r['label_en'] as String,
      url: r['url'] as String,
      lastVerifiedAt: r['last_verified_at'] as String?,
      needsVerification: ((r['needs_verification'] as num?) ?? 0) == 1,
      isActive: ((r['is_active'] as num?) ?? 1) == 1,
      sortOrder: ((r['sort_order'] as num?) ?? 0).toInt(),
    );
  }

  static PublicAuthor publicAuthorFromRow(Map<String, Object?> r) {
    return PublicAuthor(
      id: (r['id'] as num).toInt(),
      displayNameAr: r['display_name_ar'] as String?,
      displayNameEn: r['display_name_en'] as String?,
      titleAr: r['title_ar'] as String?,
      titleEn: r['title_en'] as String?,
      bioAr: r['bio_ar'] as String?,
      bioEn: r['bio_en'] as String?,
    );
  }

  static PageRecord pageFromRow(Map<String, Object?> r) {
    return PageRecord(
      id: (r['id'] as num).toInt(),
      slug: r['slug'] as String,
      titleAr: r['title_ar'] as String,
      titleEn: r['title_en'] as String,
      subtitleAr: r['subtitle_ar'] as String?,
      subtitleEn: r['subtitle_en'] as String?,
      bodyArHtml: r['body_ar_html'] as String?,
      bodyEnHtml: r['body_en_html'] as String?,
      isPublished: ((r['is_published'] as num?) ?? 1) == 1,
      showInFooter: ((r['show_in_footer'] as num?) ?? 0) == 1,
      lastReviewedAt: r['last_reviewed_at'] as String?,
    );
  }

  static SearchResultItem searchResultFromRow(Map<String, Object?> r) {
    return SearchResultItem(
      entityType: r['entity_type'] as String,
      entityId: (r['entity_id'] as num).toInt(),
      slug: r['slug'] as String?,
      titleAr: r['title_ar'] as String,
      titleEn: r['title_en'] as String,
      subtitleAr: r['subtitle_ar'] as String?,
      subtitleEn: r['subtitle_en'] as String?,
      thumbAssetPath: r['thumb_asset_path'] as String?,
      localeArPublished: ((r['locale_ar_published'] as num?) ?? 1) == 1,
      localeEnPublished: ((r['locale_en_published'] as num?) ?? 1) == 1,
    );
  }
}
