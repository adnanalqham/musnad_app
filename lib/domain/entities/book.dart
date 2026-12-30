import '../../core/constants/app_constants.dart';
import 'civilization.dart';
import 'media_asset.dart';
import 'taxonomy_and_sources.dart';

class Author {
  const Author({
    required this.id,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    this.bioAr,
    this.bioEn,
    required this.roleType,
    this.contribution = 'author',
  });

  final int id;
  final String slug;
  final String nameAr;
  final String nameEn;
  final String? bioAr;
  final String? bioEn;
  final String roleType;
  final String contribution;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
}

class Publisher {
  const Publisher({
    required this.id,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    this.countryAr,
    this.countryEn,
    this.websiteUrl,
  });

  final int id;
  final String slug;
  final String nameAr;
  final String nameEn;
  final String? countryAr;
  final String? countryEn;
  final String? websiteUrl;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
  String? localizedCountry(String locale) =>
      locale == 'en' ? countryEn : countryAr;
}

class BookLink {
  const BookLink({
    required this.id,
    required this.bookId,
    required this.entityName,
    required this.linkType,
    required this.labelAr,
    required this.labelEn,
    required this.url,
    this.lastVerifiedAt,
    required this.needsVerification,
    required this.isActive,
    required this.sortOrder,
  });

  final int id;
  final int bookId;
  final String entityName;
  final String linkType;
  final String labelAr;
  final String labelEn;
  final String url;
  final String? lastVerifiedAt;
  final bool needsVerification;
  final bool isActive;
  final int sortOrder;

  String localizedLabel(String locale) => locale == 'en' ? labelEn : labelAr;
  String localizedType(String locale) =>
      AppConstants.bookLinkTypeLabel(linkType, locale);
}

class Book {
  const Book({
    required this.id,
    required this.slug,
    this.categoryId,
    this.civilizationId,
    this.publisherId,
    this.coverMediaId,
    required this.titleAr,
    this.originalTitle,
    this.publicationYear,
    required this.language,
    this.isbn,
    this.pages,
    required this.availabilityType,
    this.summaryAr,
    this.summaryEn,
    this.rightsNoteAr,
    this.rightsNoteEn,
    required this.isFeatured,
    required this.workflowStatus,
    this.coverMedia,
    this.category,
    this.civilization,
    this.publisher,
    this.authors = const [],
    this.links = const [],
  });

  final int id;
  final String slug;
  final int? categoryId;
  final int? civilizationId;
  final int? publisherId;
  final int? coverMediaId;
  final String titleAr;
  final String? originalTitle;
  final String? publicationYear;
  final String language;
  final String? isbn;
  final int? pages;
  final String availabilityType;
  final String? summaryAr;
  final String? summaryEn;
  final String? rightsNoteAr;
  final String? rightsNoteEn;
  final bool isFeatured;
  final String workflowStatus;
  final MediaAsset? coverMedia;
  final Category? category;
  final Civilization? civilization;
  final Publisher? publisher;
  final List<Author> authors;
  final List<BookLink> links;

  String displayTitle(String locale) =>
      locale == 'en' ? (originalTitle ?? titleAr) : titleAr;

  String displayYear(String locale) {
    final y = (publicationYear ?? '').trim();
    if (y.isEmpty) return '';
    if (locale == 'ar') {
      return y
          .replaceAll(RegExp(r'–present', caseSensitive: false), '–الآن')
          .replaceAll(RegExp(r'-present', caseSensitive: false), '–الآن')
          .replaceAll(RegExp(r'present', caseSensitive: false), 'الآن');
    }
    return y;
  }

  String? localizedSummary(String locale) =>
      locale == 'en' ? summaryEn : summaryAr;

  String? localizedRightsNote(String locale) =>
      locale == 'en' ? rightsNoteEn : rightsNoteAr;

  String availabilityLabel(String locale) =>
      AppConstants.availabilityLabel(availabilityType, locale);

  String authorsLabel(String locale) =>
      authors.map((a) => a.localizedName(locale)).join(locale == 'en' ? ', ' : '، ');
}
