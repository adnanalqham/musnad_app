import '../entities/article_and_saved.dart';
import '../entities/book.dart';
import '../entities/civilization.dart';
import '../entities/historical_site.dart';
import '../entities/inscription.dart';
import '../entities/media_asset.dart';
import '../entities/taxonomy_and_sources.dart';

abstract interface class HeritageRepository {
  Future<List<Civilization>> getCivilizations({String? query, String? region, String locale = 'ar'});
  Future<CivilizationDetail?> getCivilizationById(int id);
  Future<CivilizationDetail?> getCivilizationBySlug(String slug);

  Future<List<HistoricalSite>> getSites({
    String? query,
    String? siteType,
    String? governorate,
    String? civilizationSlug,
    String locale = 'ar',
  });
  Future<List<String>> getGovernorates(String locale);
  Future<SiteDetail?> getSiteById(int id);
  Future<SiteDetail?> getSiteBySlug(String slug);
  Future<List<HistoricalFigure>> getAllFigures();
}

class CivilizationDetail {
  const CivilizationDetail({
    required this.civilization,
    required this.figures,
    required this.sites,
    required this.inscriptions,
    required this.books,
    required this.articles,
    required this.citations,
  });

  final Civilization civilization;
  final List<HistoricalFigure> figures;
  final List<HistoricalSite> sites;
  final List<Inscription> inscriptions;
  final List<Book> books;
  final List<Article> articles;
  final List<SourceCitation> citations;
}

class SiteDetail {
  const SiteDetail({
    required this.site,
    required this.gallery,
    required this.inscriptions,
    required this.articles,
    required this.citations,
  });

  final HistoricalSite site;
  final List<SiteGalleryItem> gallery;
  final List<Inscription> inscriptions;
  final List<Article> articles;
  final List<SourceCitation> citations;
}

abstract interface class LibraryRepository {
  Future<List<Book>> getBooks({
    String? query,
    String? categorySlug,
    String? availabilityType,
    String? language,
    String? civilizationSlug,
    bool featuredOnly = false,
  });
  Future<BookDetail?> getBookById(int id);
  Future<List<Category>> getBookCategories();
}

class BookDetail {
  const BookDetail({
    required this.book,
    required this.related,
    required this.citations,
  });

  final Book book;
  final List<Book> related;
  final List<SourceCitation> citations;
}

abstract interface class JournalRepository {
  Future<List<Article>> getArticles({
    required String locale,
    String? query,
    String? categorySlug,
    String? tagSlug,
  });
  Future<ArticleDetail?> getArticleById(int id, {required String locale});
  Future<List<Category>> getArticleCategories();
  Future<List<TagItem>> getTags();
}

class ArticleDetail {
  const ArticleDetail({
    required this.article,
    required this.related,
    required this.citations,
  });

  final Article article;
  final List<Article> related;
  final List<SourceCitation> citations;
}

abstract interface class EpigraphyRepository {
  Future<List<MusnadLetter>> getAlphabet({bool includeDivider = true});
  Future<List<EpigraphyDatabase>> getEpigraphyDatabases();
  Future<List<Inscription>> getInscriptions();
  Future<InscriptionDetail?> getInscriptionById(int id);
}

class InscriptionDetail {
  const InscriptionDetail({
    required this.inscription,
    required this.citations,
  });

  final Inscription inscription;
  final List<SourceCitation> citations;
}

abstract interface class MediaRepository {
  Future<List<MediaAsset>> getDocumentaryAssets({String? institution, String? query});
  Future<List<String>> getInstitutions();
  Future<MediaAsset?> getAssetById(int id);
}

abstract interface class SearchRepository {
  Future<List<SearchResultItem>> search(String query, {String? entityType, String locale = 'ar'});
}

abstract interface class PagesRepository {
  Future<List<PageRecord>> getFooterPages();
  Future<PageRecord?> getPageBySlug(String slug);
  Future<List<SourceRecord>> getVerifiedSources();
  Future<Map<String, String>> getSettings();
}
