import '../../core/constants/app_constants.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/book.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/historical_site.dart';
import '../../domain/entities/inscription.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/taxonomy_and_sources.dart';
import '../../domain/repositories/content_repositories.dart';
import '../../domain/repositories/saved_repository.dart';
import '../datasources/musnad_local_datasource.dart';

class SqliteHeritageRepository implements HeritageRepository {
  SqliteHeritageRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<Civilization>> getCivilizations({
    String? query,
    String? region,
    String locale = 'ar',
  }) =>
      _ds.fetchCivilizations(query: query, region: region, locale: locale);

  @override
  Future<CivilizationDetail?> getCivilizationById(int id) async {
    final civ = await _ds.fetchCivilizationById(id);
    if (civ == null) return null;
    return _buildCivDetail(civ);
  }

  @override
  Future<CivilizationDetail?> getCivilizationBySlug(String slug) async {
    final civ = await _ds.fetchCivilizationBySlug(slug);
    if (civ == null) return null;
    return _buildCivDetail(civ);
  }

  Future<CivilizationDetail> _buildCivDetail(Civilization civ) async {
    final figures = await _ds.fetchFigures(civilizationId: civ.id);
    final sites = await _ds.fetchSites(civilizationId: civ.id);
    final inscriptions = await _ds.fetchInscriptions(civilizationId: civ.id);
    final books = await _ds.fetchBooks(civilizationId: civ.id);
    final articles = await _ds.fetchArticles(locale: 'ar', civilizationId: civ.id);
    final citations = await _ds.fetchCitations(AppConstants.citableCivilization, civ.id);
    return CivilizationDetail(
      civilization: civ,
      figures: figures,
      sites: sites,
      inscriptions: inscriptions,
      books: books,
      articles: articles,
      citations: citations,
    );
  }

  @override
  Future<List<HistoricalSite>> getSites({
    String? query,
    String? siteType,
    String? governorate,
    String? civilizationSlug,
    String locale = 'ar',
  }) =>
      _ds.fetchSites(
        query: query,
        siteType: siteType,
        governorate: governorate,
        civilizationSlug: civilizationSlug,
        locale: locale,
      );

  @override
  Future<List<String>> getGovernorates(String locale) => _ds.fetchGovernorates(locale);

  @override
  Future<SiteDetail?> getSiteById(int id) async {
    final site = await _ds.fetchSiteById(id);
    if (site == null) return null;
    return _buildSiteDetail(site);
  }

  @override
  Future<SiteDetail?> getSiteBySlug(String slug) async {
    final site = await _ds.fetchSiteBySlug(slug);
    if (site == null) return null;
    return _buildSiteDetail(site);
  }

  Future<SiteDetail> _buildSiteDetail(HistoricalSite site) async {
    final gallery = await _ds.fetchSiteGallery(site.id);
    final inscriptions = await _ds.fetchInscriptions(siteId: site.id);
    final articles = await _ds.fetchArticles(locale: 'ar', siteId: site.id);
    final citations = await _ds.fetchCitations(AppConstants.citableSite, site.id);
    return SiteDetail(
      site: site,
      gallery: gallery,
      inscriptions: inscriptions,
      articles: articles,
      citations: citations,
    );
  }

  @override
  Future<List<HistoricalFigure>> getAllFigures() => _ds.fetchFigures();
}

class SqliteLibraryRepository implements LibraryRepository {
  SqliteLibraryRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<Book>> getBooks({
    String? query,
    String? categorySlug,
    String? availabilityType,
    String? language,
    String? civilizationSlug,
    bool featuredOnly = false,
  }) =>
      _ds.fetchBooks(
        query: query,
        categorySlug: categorySlug,
        availabilityType: availabilityType,
        language: language,
        civilizationSlug: civilizationSlug,
        featuredOnly: featuredOnly,
      );

  @override
  Future<BookDetail?> getBookById(int id) async {
    final book = await _ds.fetchBookById(id);
    if (book == null) return null;
    final all = await _ds.fetchBooks();
    final related = all
        .where((b) =>
            b.id != book.id &&
            (b.categoryId == book.categoryId || b.civilizationId == book.civilizationId))
        .take(4)
        .toList();
    final citations = await _ds.fetchCitations(AppConstants.citableBook, book.id);
    return BookDetail(book: book, related: related, citations: citations);
  }

  @override
  Future<List<Category>> getBookCategories() => _ds.fetchCategoriesByScope('book');
}

class SqliteJournalRepository implements JournalRepository {
  SqliteJournalRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<Article>> getArticles({
    required String locale,
    String? query,
    String? categorySlug,
    String? tagSlug,
  }) =>
      _ds.fetchArticles(
        locale: locale,
        query: query,
        categorySlug: categorySlug,
        tagSlug: tagSlug,
      );

  @override
  Future<ArticleDetail?> getArticleById(int id, {required String locale}) async {
    final article = await _ds.fetchArticleById(id);
    if (article == null) return null;
    final all = await _ds.fetchArticles(locale: locale);
    final related = all.where((a) => a.id != id).take(3).toList();
    final citations = await _ds.fetchCitations(AppConstants.citableArticle, id);
    return ArticleDetail(article: article, related: related, citations: citations);
  }

  @override
  Future<List<Category>> getArticleCategories() => _ds.fetchCategoriesByScope('article');

  @override
  Future<List<TagItem>> getTags() => _ds.fetchAllTags();
}

class SqliteEpigraphyRepository implements EpigraphyRepository {
  SqliteEpigraphyRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<MusnadLetter>> getAlphabet({bool includeDivider = true}) =>
      _ds.fetchAlphabet(includeDivider: includeDivider);

  @override
  Future<List<EpigraphyDatabase>> getEpigraphyDatabases() =>
      _ds.fetchEpigraphyDatabases();

  @override
  Future<List<Inscription>> getInscriptions() => _ds.fetchInscriptions();

  @override
  Future<InscriptionDetail?> getInscriptionById(int id) async {
    final ins = await _ds.fetchInscriptionById(id);
    if (ins == null) return null;
    final citations = await _ds.fetchCitations(AppConstants.citableInscription, id);
    return InscriptionDetail(inscription: ins, citations: citations);
  }
}

class SqliteMediaRepository implements MediaRepository {
  SqliteMediaRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<MediaAsset>> getDocumentaryAssets({String? institution, String? query}) =>
      _ds.fetchDocumentaryAssets(institution: institution, query: query);

  @override
  Future<List<String>> getInstitutions() => _ds.fetchMediaInstitutions();

  @override
  Future<MediaAsset?> getAssetById(int id) => _ds.fetchMediaById(id);
}

class SqliteSearchRepository implements SearchRepository {
  SqliteSearchRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<SearchResultItem>> search(
    String query, {
    String? entityType,
    String locale = 'ar',
  }) =>
      _ds.search(query, entityType: entityType, locale: locale);
}

class SqlitePagesRepository implements PagesRepository {
  SqlitePagesRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<List<PageRecord>> getFooterPages() => _ds.fetchFooterPages();

  @override
  Future<PageRecord?> getPageBySlug(String slug) => _ds.fetchPageBySlug(slug);

  @override
  Future<List<SourceRecord>> getVerifiedSources() => _ds.fetchVerifiedSources();

  @override
  Future<Map<String, String>> getSettings() => _ds.fetchSettings();
}

class SqliteSavedRepository implements SavedRepository {
  SqliteSavedRepository(this._ds);
  final MusnadLocalDataSource _ds;

  @override
  Future<Set<String>> getFavoriteKeys() => _ds.fetchFavoriteKeys();

  @override
  Future<bool> isFavorite(String entityType, int entityId) =>
      _ds.isFavorite(entityType, entityId);

  @override
  Future<bool> toggleFavorite(String entityType, int entityId) =>
      _ds.toggleFavorite(entityType, entityId);

  @override
  Future<List<SavedFavorite>> getFavorites({String? entityType}) =>
      _ds.fetchFavorites(entityType: entityType);

  @override
  Future<Map<String, SavedBookmark>> getBookmarkMap() => _ds.fetchBookmarkMap();

  @override
  Future<SavedBookmark?> getBookmark(String entityType, int entityId) =>
      _ds.fetchBookmark(entityType, entityId);

  @override
  Future<void> saveBookmark({
    required String entityType,
    required int entityId,
    required String tag,
    required String note,
  }) =>
      _ds.upsertBookmark(
        entityType: entityType,
        entityId: entityId,
        tag: tag,
        note: note,
      );

  @override
  Future<void> removeBookmark(String entityType, int entityId) =>
      _ds.deleteBookmark(entityType, entityId);

  @override
  Future<List<SavedBookmark>> getBookmarks({String? tag}) =>
      _ds.fetchBookmarks(tag: tag);

  @override
  Future<List<String>> getBookmarkTags() => _ds.fetchBookmarkTags();

  @override
  Future<String?> getPreference(String key) => _ds.fetchPreference(key);

  @override
  Future<void> setPreference(String key, String value) =>
      _ds.savePreference(key, value);
}
