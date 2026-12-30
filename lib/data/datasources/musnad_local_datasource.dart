import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../../core/utils/arabic_normalizer.dart';
import '../../database/database_tables.dart';
import '../../domain/entities/article_and_saved.dart';
import '../../domain/entities/book.dart';
import '../../domain/entities/civilization.dart';
import '../../domain/entities/historical_site.dart';
import '../../domain/entities/inscription.dart';
import '../../domain/entities/media_asset.dart';
import '../../domain/entities/taxonomy_and_sources.dart';
import '../models/db_mappers.dart';

/// Single SQLite data source housing ALL SQL queries.
/// Zero SQL ever leaks into widgets or domain layers.
class MusnadLocalDataSource {
  MusnadLocalDataSource(this._db);
  final Database _db;

  Future<MediaAsset?> fetchMediaById(int? id) async {
    if (id == null) return null;
    final rows = await _db.query(
      DatabaseTables.mediaAssets,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DbMappers.mediaFromRow(rows.first);
  }

  Future<List<MediaAsset>> fetchDocumentaryAssets({
    String? institution,
    String? query,
  }) async {
    final whereParts = <String>['is_documentary = 1', 'is_ai_generated = 0'];
    final args = <Object?>[];
    if (institution != null && institution.trim().isNotEmpty) {
      whereParts.add('source_institution = ?');
      args.add(institution.trim());
    }
    final rows = await _db.query(
      DatabaseTables.mediaAssets,
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'id ASC',
    );
    var list = rows.map(DbMappers.mediaFromRow).toList();
    if (query != null && query.trim().isNotEmpty) {
      final norm = normalizeSearchText(query);
      list = list.where((m) {
        final blob = normalizeSearchText(
          '${m.titleAr} ${m.titleEn} ${m.creator ?? ''} ${m.sourceInstitution ?? ''} ${m.captionAr ?? ''} ${m.captionEn ?? ''} ${m.locationNote ?? ''}',
        );
        return blob.contains(norm);
      }).toList();
    }
    return list;
  }

  Future<List<String>> fetchMediaInstitutions() async {
    final rows = await _db.rawQuery(
      'SELECT DISTINCT source_institution FROM ${DatabaseTables.mediaAssets} '
      'WHERE is_documentary = 1 AND is_ai_generated = 0 AND source_institution IS NOT NULL '
      'ORDER BY source_institution ASC',
    );
    return rows.map((r) => r['source_institution'] as String).toList();
  }

  Future<List<SourceCitation>> fetchCitations(
    String citableType,
    int citableId,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT c.id, c.source_id, c.citable_type, c.citable_id, c.locator,
             c.note_ar, c.note_en, c.sort_order,
             s.id AS s_id, s.slug AS s_slug, s.title AS s_title,
             s.author_or_institution AS s_author_or_institution,
             s.year AS s_year, s.source_type AS s_source_type,
             s.publisher AS s_publisher, s.isbn_or_doi AS s_isbn_or_doi,
             s.url AS s_url, s.accessed_at AS s_accessed_at,
             s.notes_ar AS s_notes_ar, s.notes_en AS s_notes_en,
             s.is_verified AS s_is_verified
      FROM ${DatabaseTables.sourceCitations} c
      JOIN ${DatabaseTables.sources} s ON s.id = c.source_id
      WHERE c.citable_type = ? AND c.citable_id = ?
      ORDER BY c.sort_order ASC, c.id ASC
      ''',
      [citableType, citableId],
    );
    return rows.map((r) {
      return SourceCitation(
        id: (r['id'] as num).toInt(),
        sourceId: (r['source_id'] as num).toInt(),
        citableType: r['citable_type'] as String,
        citableId: (r['citable_id'] as num).toInt(),
        locator: r['locator'] as String?,
        noteAr: r['note_ar'] as String?,
        noteEn: r['note_en'] as String?,
        sortOrder: ((r['sort_order'] as num?) ?? 0).toInt(),
        source: DbMappers.sourceFromRow(r, prefix: 's_'),
      );
    }).toList();
  }

  Future<List<Category>> fetchCategoriesByScope(String scope) async {
    final rows = await _db.query(
      DatabaseTables.categories,
      where: 'scope = ?',
      whereArgs: [scope],
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(DbMappers.categoryFromRow).toList();
  }

  Future<List<TagItem>> fetchAllTags() async {
    final rows = await _db.query(
      DatabaseTables.tags,
      orderBy: 'name_ar ASC',
    );
    return rows.map(DbMappers.tagFromRow).toList();
  }

  // ---- Civilizations ----

  Future<Civilization> _hydrateCivilization(Map<String, Object?> row) async {
    final id = (row['id'] as num).toInt();
    final trRows = await _db.query(
      DatabaseTables.civilizationTranslations,
      where: 'civilization_id = ?',
      whereArgs: [id],
    );
    final media = await fetchMediaById((row['hero_media_id'] as num?)?.toInt());
    final sitesCount = Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM ${DatabaseTables.civilizationSite} WHERE civilization_id = ?',
            [id],
          ),
        ) ??
        0;
    final insCount = Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM ${DatabaseTables.inscriptions} WHERE civilization_id = ? AND workflow_status = ?',
            [id, 'published'],
          ),
        ) ??
        0;
    final booksCount = Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM ${DatabaseTables.books} WHERE civilization_id = ? AND workflow_status = ?',
            [id, 'published'],
          ),
        ) ??
        0;
    return Civilization(
      id: id,
      slug: row['slug'] as String,
      heroMediaId: (row['hero_media_id'] as num?)?.toInt(),
      periodStartLabel: row['period_start_label'] as String?,
      periodEndLabel: row['period_end_label'] as String?,
      periodIsApproximate: ((row['period_is_approximate'] as num?) ?? 1) == 1,
      regionAr: row['region_ar'] as String?,
      regionEn: row['region_en'] as String?,
      capitalAr: row['capital_ar'] as String?,
      capitalEn: row['capital_en'] as String?,
      accentColor: (row['accent_color'] as String?) ?? '#8E3028',
      workflowStatus: row['workflow_status'] as String,
      sortOrder: ((row['sort_order'] as num?) ?? 0).toInt(),
      heroMedia: media,
      translations: trRows.map(DbMappers.civTranslationFromRow).toList(),
      sitesCount: sitesCount,
      inscriptionsCount: insCount,
      booksCount: booksCount,
    );
  }

  Future<List<Civilization>> fetchCivilizations({
    String? query,
    String? region,
    String locale = 'ar',
  }) async {
    final rows = await _db.query(
      DatabaseTables.civilizations,
      where: 'workflow_status = ?',
      whereArgs: ['published'],
      orderBy: 'sort_order ASC, id ASC',
    );
    var items = <Civilization>[];
    for (final r in rows) {
      items.add(await _hydrateCivilization(r));
    }
    if (region != null && region.trim().isNotEmpty) {
      final normReg = normalizeSearchText(region);
      items = items.where((c) {
        final reg = normalizeSearchText(c.localizedRegion(locale) ?? '');
        return reg.contains(normReg);
      }).toList();
    }
    if (query != null && query.trim().isNotEmpty) {
      final normQ = normalizeSearchText(query);
      items = items.where((c) {
        final tr = c.translation(locale);
        final blob = normalizeSearchText(
          '${tr?.name ?? ''} ${tr?.summary ?? ''} ${c.regionAr ?? ''} ${c.regionEn ?? ''} ${c.capitalAr ?? ''} ${c.capitalEn ?? ''}',
        );
        return blob.contains(normQ);
      }).toList();
    }
    return items;
  }

  Future<Civilization?> fetchCivilizationById(int id) async {
    final rows = await _db.query(
      DatabaseTables.civilizations,
      where: 'id = ? AND workflow_status = ?',
      whereArgs: [id, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateCivilization(rows.first);
  }

  Future<Civilization?> fetchCivilizationBySlug(String slug) async {
    final rows = await _db.query(
      DatabaseTables.civilizations,
      where: 'slug = ? AND workflow_status = ?',
      whereArgs: [slug, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateCivilization(rows.first);
  }

  Future<List<HistoricalFigure>> fetchFigures({int? civilizationId}) async {
    final rows = await _db.query(
      DatabaseTables.historicalFigures,
      where: civilizationId != null
          ? 'civilization_id = ? AND workflow_status = ?'
          : 'workflow_status = ?',
      whereArgs: civilizationId != null ? [civilizationId, 'published'] : ['published'],
      orderBy: 'id ASC',
    );
    final result = <HistoricalFigure>[];
    for (final r in rows) {
      final media = await fetchMediaById((r['media_id'] as num?)?.toInt());
      result.add(HistoricalFigure(
        id: (r['id'] as num).toInt(),
        civilizationId: (r['civilization_id'] as num?)?.toInt(),
        mediaId: (r['media_id'] as num?)?.toInt(),
        slug: r['slug'] as String,
        nameAr: r['name_ar'] as String,
        nameEn: r['name_en'] as String,
        epithetAr: r['epithet_ar'] as String?,
        epithetEn: r['epithet_en'] as String?,
        eraLabelAr: r['era_label_ar'] as String?,
        eraLabelEn: r['era_label_en'] as String?,
        isDateDisputed: ((r['is_date_disputed'] as num?) ?? 1) == 1,
        bioAr: r['bio_ar'] as String?,
        bioEn: r['bio_en'] as String?,
        workflowStatus: r['workflow_status'] as String,
        media: media,
      ));
    }
    return result;
  }

  // ---- Historical Sites ----

  Future<HistoricalSite> _hydrateSite(Map<String, Object?> row) async {
    final id = (row['id'] as num).toInt();
    final trRows = await _db.query(
      DatabaseTables.siteTranslations,
      where: 'historical_site_id = ?',
      whereArgs: [id],
    );
    final media = await fetchMediaById((row['hero_media_id'] as num?)?.toInt());
    final civRows = await _db.rawQuery(
      '''
      SELECT c.* FROM ${DatabaseTables.civilizations} c
      JOIN ${DatabaseTables.civilizationSite} cs ON cs.civilization_id = c.id
      WHERE cs.historical_site_id = ? AND c.workflow_status = 'published'
      ORDER BY c.sort_order ASC
      ''',
      [id],
    );
    final civs = <Civilization>[];
    for (final cr in civRows) {
      final cid = (cr['id'] as num).toInt();
      final cTrRows = await _db.query(
        DatabaseTables.civilizationTranslations,
        where: 'civilization_id = ?',
        whereArgs: [cid],
      );
      civs.add(Civilization(
        id: cid,
        slug: cr['slug'] as String,
        periodIsApproximate: ((cr['period_is_approximate'] as num?) ?? 1) == 1,
        accentColor: (cr['accent_color'] as String?) ?? '#8E3028',
        workflowStatus: cr['workflow_status'] as String,
        sortOrder: ((cr['sort_order'] as num?) ?? 0).toInt(),
        translations: cTrRows.map(DbMappers.civTranslationFromRow).toList(),
      ));
    }
    return HistoricalSite(
      id: id,
      slug: row['slug'] as String,
      categoryId: (row['category_id'] as num?)?.toInt(),
      siteType: row['site_type'] as String,
      governorateAr: row['governorate_ar'] as String,
      governorateEn: row['governorate_en'] as String,
      latitude: (row['latitude'] as num?)?.toDouble(),
      longitude: (row['longitude'] as num?)?.toDouble(),
      coordSourceNote: row['coord_source_note'] as String?,
      coordIsApproximate: ((row['coord_is_approximate'] as num?) ?? 1) == 1,
      periodLabelAr: row['period_label_ar'] as String?,
      periodLabelEn: row['period_label_en'] as String?,
      heroMediaId: (row['hero_media_id'] as num?)?.toInt(),
      isFeatured: ((row['is_featured'] as num?) ?? 0) == 1,
      workflowStatus: row['workflow_status'] as String,
      sortOrder: ((row['sort_order'] as num?) ?? 0).toInt(),
      heroMedia: media,
      translations: trRows.map(DbMappers.siteTranslationFromRow).toList(),
      civilizations: civs,
    );
  }

  Future<List<HistoricalSite>> fetchSites({
    String? query,
    String? siteType,
    String? governorate,
    String? civilizationSlug,
    int? civilizationId,
    String locale = 'ar',
  }) async {
    final whereParts = <String>['s.workflow_status = ?'];
    final args = <Object?>['published'];
    var join = '';

    if (civilizationSlug != null && civilizationSlug.trim().isNotEmpty) {
      join =
          'JOIN ${DatabaseTables.civilizationSite} cs ON cs.historical_site_id = s.id '
          'JOIN ${DatabaseTables.civilizations} c ON c.id = cs.civilization_id ';
      whereParts.add('c.slug = ?');
      args.add(civilizationSlug.trim());
    } else if (civilizationId != null) {
      join =
          'JOIN ${DatabaseTables.civilizationSite} cs ON cs.historical_site_id = s.id ';
      whereParts.add('cs.civilization_id = ?');
      args.add(civilizationId);
    }

    if (siteType != null && siteType.trim().isNotEmpty) {
      whereParts.add('s.site_type = ?');
      args.add(siteType.trim());
    }
    if (governorate != null && governorate.trim().isNotEmpty) {
      final col = locale == 'en' ? 's.governorate_en' : 's.governorate_ar';
      whereParts.add('$col = ?');
      args.add(governorate.trim());
    }

    final rows = await _db.rawQuery(
      'SELECT DISTINCT s.* FROM ${DatabaseTables.historicalSites} s $join '
      'WHERE ${whereParts.join(' AND ')} ORDER BY s.sort_order ASC, s.id ASC',
      args,
    );
    var items = <HistoricalSite>[];
    for (final r in rows) {
      items.add(await _hydrateSite(r));
    }
    if (query != null && query.trim().isNotEmpty) {
      final normQ = normalizeSearchText(query);
      items = items.where((site) {
        final tr = site.translation(locale);
        final blob = normalizeSearchText(
          '${tr?.name ?? ''} ${tr?.excerpt ?? ''} ${site.governorateAr} ${site.governorateEn} ${site.periodLabelAr ?? ''} ${site.periodLabelEn ?? ''}',
        );
        return blob.contains(normQ);
      }).toList();
    }
    return items;
  }

  Future<List<String>> fetchGovernorates(String locale) async {
    final col = locale == 'en' ? 'governorate_en' : 'governorate_ar';
    final rows = await _db.rawQuery(
      'SELECT DISTINCT $col FROM ${DatabaseTables.historicalSites} '
      'WHERE workflow_status = ? ORDER BY $col ASC',
      ['published'],
    );
    return rows.map((r) => r[col] as String).toList();
  }

  Future<HistoricalSite?> fetchSiteById(int id) async {
    final rows = await _db.query(
      DatabaseTables.historicalSites,
      where: 'id = ? AND workflow_status = ?',
      whereArgs: [id, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSite(rows.first);
  }

  Future<HistoricalSite?> fetchSiteBySlug(String slug) async {
    final rows = await _db.query(
      DatabaseTables.historicalSites,
      where: 'slug = ? AND workflow_status = ?',
      whereArgs: [slug, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSite(rows.first);
  }

  Future<List<SiteGalleryItem>> fetchSiteGallery(int siteId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT m.*, sm.sort_order AS sm_sort, sm.caption_ar AS sm_cap_ar, sm.caption_en AS sm_cap_en
      FROM ${DatabaseTables.siteMedia} sm
      JOIN ${DatabaseTables.mediaAssets} m ON m.id = sm.media_asset_id
      WHERE sm.historical_site_id = ?
      ORDER BY sm.sort_order ASC
      ''',
      [siteId],
    );
    return rows.map((r) {
      return SiteGalleryItem(
        media: DbMappers.mediaFromRow(r),
        sortOrder: ((r['sm_sort'] as num?) ?? 0).toInt(),
        captionAr: r['sm_cap_ar'] as String?,
        captionEn: r['sm_cap_en'] as String?,
      );
    }).toList();
  }

  // ---- Inscriptions & Musnad ----

  Future<Inscription> _hydrateInscription(Map<String, Object?> r) async {
    final media = await fetchMediaById((r['media_id'] as num?)?.toInt());
    Civilization? civ;
    final civId = (r['civilization_id'] as num?)?.toInt();
    if (civId != null) {
      final cr = await _db.query(
        DatabaseTables.civilizations,
        where: 'id = ?',
        whereArgs: [civId],
        limit: 1,
      );
      if (cr.isNotEmpty) {
        final trRows = await _db.query(
          DatabaseTables.civilizationTranslations,
          where: 'civilization_id = ?',
          whereArgs: [civId],
        );
        civ = Civilization(
          id: civId,
          slug: cr.first['slug'] as String,
          periodIsApproximate: ((cr.first['period_is_approximate'] as num?) ?? 1) == 1,
          accentColor: (cr.first['accent_color'] as String?) ?? '#8E3028',
          workflowStatus: cr.first['workflow_status'] as String,
          sortOrder: ((cr.first['sort_order'] as num?) ?? 0).toInt(),
          translations: trRows.map(DbMappers.civTranslationFromRow).toList(),
        );
      }
    }
    HistoricalSite? site;
    final siteId = (r['historical_site_id'] as num?)?.toInt();
    if (siteId != null) {
      final sr = await _db.query(
        DatabaseTables.historicalSites,
        where: 'id = ?',
        whereArgs: [siteId],
        limit: 1,
      );
      if (sr.isNotEmpty) {
        final trRows = await _db.query(
          DatabaseTables.siteTranslations,
          where: 'historical_site_id = ?',
          whereArgs: [siteId],
        );
        site = HistoricalSite(
          id: siteId,
          slug: sr.first['slug'] as String,
          siteType: sr.first['site_type'] as String,
          governorateAr: sr.first['governorate_ar'] as String,
          governorateEn: sr.first['governorate_en'] as String,
          coordIsApproximate: ((sr.first['coord_is_approximate'] as num?) ?? 1) == 1,
          isFeatured: ((sr.first['is_featured'] as num?) ?? 0) == 1,
          workflowStatus: sr.first['workflow_status'] as String,
          sortOrder: ((sr.first['sort_order'] as num?) ?? 0).toInt(),
          translations: trRows.map(DbMappers.siteTranslationFromRow).toList(),
        );
      }
    }
    return Inscription(
      id: (r['id'] as num).toInt(),
      code: r['code'] as String,
      slug: r['slug'] as String,
      civilizationId: civId,
      historicalSiteId: siteId,
      mediaId: (r['media_id'] as num?)?.toInt(),
      titleAr: r['title_ar'] as String,
      titleEn: r['title_en'] as String,
      scriptType: r['script_type'] as String,
      writingDirection: r['writing_direction'] as String,
      materialAr: r['material_ar'] as String?,
      materialEn: r['material_en'] as String?,
      dateLabelAr: r['date_label_ar'] as String?,
      dateLabelEn: r['date_label_en'] as String?,
      currentLocationAr: r['current_location_ar'] as String?,
      currentLocationEn: r['current_location_en'] as String?,
      musnadText: r['musnad_text'] as String?,
      transliteration: r['transliteration'] as String?,
      translationAr: r['translation_ar'] as String?,
      translationEn: r['translation_en'] as String?,
      scholarlyNoteAr: r['scholarly_note_ar'] as String?,
      scholarlyNoteEn: r['scholarly_note_en'] as String?,
      readingLimitsAr: r['reading_limits_ar'] as String?,
      readingLimitsEn: r['reading_limits_en'] as String?,
      externalCorpusUrl: r['external_corpus_url'] as String?,
      workflowStatus: r['workflow_status'] as String,
      media: media,
      civilization: civ,
      site: site,
    );
  }

  Future<List<Inscription>> fetchInscriptions({
    int? civilizationId,
    int? siteId,
  }) async {
    final whereParts = <String>['workflow_status = ?'];
    final args = <Object?>['published'];
    if (civilizationId != null) {
      whereParts.add('civilization_id = ?');
      args.add(civilizationId);
    }
    if (siteId != null) {
      whereParts.add('historical_site_id = ?');
      args.add(siteId);
    }
    final rows = await _db.query(
      DatabaseTables.inscriptions,
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'id ASC',
    );
    final result = <Inscription>[];
    for (final r in rows) {
      result.add(await _hydrateInscription(r));
    }
    return result;
  }

  Future<Inscription?> fetchInscriptionById(int id) async {
    final rows = await _db.query(
      DatabaseTables.inscriptions,
      where: 'id = ? AND workflow_status = ?',
      whereArgs: [id, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateInscription(rows.first);
  }

  Future<List<MusnadLetter>> fetchAlphabet({bool includeDivider = true}) async {
    final rows = await _db.query(
      DatabaseTables.musnadAlphabet,
      where: includeDivider ? null : 'is_word_divider = 0',
      orderBy: 'sort_order ASC',
    );
    return rows.map(DbMappers.musnadLetterFromRow).toList();
  }

  Future<List<EpigraphyDatabase>> fetchEpigraphyDatabases() async {
    final rows = await _db.query(
      DatabaseTables.epigraphyDatabases,
      orderBy: 'sort_order ASC, id ASC',
    );
    return rows.map(DbMappers.epigraphyDbFromRow).toList();
  }

  // ---- Books & Library ----

  Future<Book> _hydrateBook(Map<String, Object?> r) async {
    final id = (r['id'] as num).toInt();
    final cover = await fetchMediaById((r['cover_media_id'] as num?)?.toInt());
    Category? category;
    final catId = (r['category_id'] as num?)?.toInt();
    if (catId != null) {
      final cr = await _db.query(DatabaseTables.categories, where: 'id = ?', whereArgs: [catId], limit: 1);
      if (cr.isNotEmpty) category = DbMappers.categoryFromRow(cr.first);
    }
    Publisher? publisher;
    final pubId = (r['publisher_id'] as num?)?.toInt();
    if (pubId != null) {
      final pr = await _db.query(DatabaseTables.publishers, where: 'id = ?', whereArgs: [pubId], limit: 1);
      if (pr.isNotEmpty) publisher = DbMappers.publisherFromRow(pr.first);
    }
    Civilization? civ;
    final civId = (r['civilization_id'] as num?)?.toInt();
    if (civId != null) {
      final cr = await _db.query(DatabaseTables.civilizations, where: 'id = ?', whereArgs: [civId], limit: 1);
      if (cr.isNotEmpty) {
        final trRows = await _db.query(
          DatabaseTables.civilizationTranslations,
          where: 'civilization_id = ?',
          whereArgs: [civId],
        );
        civ = Civilization(
          id: civId,
          slug: cr.first['slug'] as String,
          periodIsApproximate: ((cr.first['period_is_approximate'] as num?) ?? 1) == 1,
          accentColor: (cr.first['accent_color'] as String?) ?? '#8E3028',
          workflowStatus: cr.first['workflow_status'] as String,
          sortOrder: ((cr.first['sort_order'] as num?) ?? 0).toInt(),
          translations: trRows.map(DbMappers.civTranslationFromRow).toList(),
        );
      }
    }
    final authorRows = await _db.rawQuery(
      '''
      SELECT a.*, ba.contribution
      FROM ${DatabaseTables.authors} a
      JOIN ${DatabaseTables.bookAuthor} ba ON ba.author_id = a.id
      WHERE ba.book_id = ?
      ORDER BY a.id ASC
      ''',
      [id],
    );
    final linkRows = await _db.query(
      DatabaseTables.bookLinks,
      where: 'book_id = ? AND is_active = 1',
      whereArgs: [id],
      orderBy: 'sort_order ASC, id ASC',
    );
    return Book(
      id: id,
      slug: r['slug'] as String,
      categoryId: catId,
      civilizationId: civId,
      publisherId: pubId,
      coverMediaId: (r['cover_media_id'] as num?)?.toInt(),
      titleAr: r['title_ar'] as String,
      originalTitle: r['original_title'] as String?,
      publicationYear: r['publication_year'] as String?,
      language: r['language'] as String,
      isbn: r['isbn'] as String?,
      pages: (r['pages'] as num?)?.toInt(),
      availabilityType: r['availability_type'] as String,
      summaryAr: r['summary_ar'] as String?,
      summaryEn: r['summary_en'] as String?,
      rightsNoteAr: r['rights_note_ar'] as String?,
      rightsNoteEn: r['rights_note_en'] as String?,
      isFeatured: ((r['is_featured'] as num?) ?? 0) == 1,
      workflowStatus: r['workflow_status'] as String,
      coverMedia: cover,
      category: category,
      civilization: civ,
      publisher: publisher,
      authors: authorRows.map(DbMappers.authorFromRow).toList(),
      links: linkRows.map(DbMappers.bookLinkFromRow).toList(),
    );
  }

  Future<List<Book>> fetchBooks({
    String? query,
    String? categorySlug,
    String? availabilityType,
    String? language,
    String? civilizationSlug,
    int? civilizationId,
    bool featuredOnly = false,
  }) async {
    final whereParts = <String>['b.workflow_status = ?'];
    final args = <Object?>['published'];
    final joins = <String>[];

    if (categorySlug != null && categorySlug.trim().isNotEmpty) {
      joins.add('JOIN ${DatabaseTables.categories} cat ON cat.id = b.category_id');
      whereParts.add('cat.slug = ?');
      args.add(categorySlug.trim());
    }
    if (civilizationSlug != null && civilizationSlug.trim().isNotEmpty) {
      joins.add('JOIN ${DatabaseTables.civilizations} civ ON civ.id = b.civilization_id');
      whereParts.add('civ.slug = ?');
      args.add(civilizationSlug.trim());
    } else if (civilizationId != null) {
      whereParts.add('b.civilization_id = ?');
      args.add(civilizationId);
    }
    if (availabilityType != null && availabilityType.trim().isNotEmpty) {
      whereParts.add('b.availability_type = ?');
      args.add(availabilityType.trim());
    }
    if (language != null && language.trim().isNotEmpty) {
      whereParts.add('b.language = ?');
      args.add(language.trim());
    }
    if (featuredOnly) {
      whereParts.add('b.is_featured = 1');
    }

    final rows = await _db.rawQuery(
      'SELECT b.* FROM ${DatabaseTables.books} b ${joins.join(' ')} '
      'WHERE ${whereParts.join(' AND ')} '
      'ORDER BY b.is_featured DESC, b.published_at DESC, b.id ASC',
      args,
    );
    var list = <Book>[];
    for (final r in rows) {
      list.add(await _hydrateBook(r));
    }
    if (query != null && query.trim().isNotEmpty) {
      final normQ = normalizeSearchText(query);
      list = list.where((b) {
        final blob = normalizeSearchText(
          '${b.titleAr} ${b.originalTitle ?? ''} ${b.summaryAr ?? ''} ${b.summaryEn ?? ''} '
          '${b.authors.map((a) => '${a.nameAr} ${a.nameEn}').join(' ')} '
          '${b.publisher?.nameAr ?? ''} ${b.publisher?.nameEn ?? ''} ${b.isbn ?? ''}',
        );
        return blob.contains(normQ);
      }).toList();
    }
    return list;
  }

  Future<Book?> fetchBookById(int id) async {
    final rows = await _db.query(
      DatabaseTables.books,
      where: 'id = ? AND workflow_status = ?',
      whereArgs: [id, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateBook(rows.first);
  }

  // ---- Articles & Journal ----

  Future<Article> _hydrateArticle(Map<String, Object?> r) async {
    final id = (r['id'] as num).toInt();
    final trRows = await _db.query(
      DatabaseTables.articleTranslations,
      where: 'article_id = ?',
      whereArgs: [id],
    );
    final media = await fetchMediaById((r['hero_media_id'] as num?)?.toInt());
    Category? category;
    final catId = (r['category_id'] as num?)?.toInt();
    if (catId != null) {
      final cr = await _db.query(DatabaseTables.categories, where: 'id = ?', whereArgs: [catId], limit: 1);
      if (cr.isNotEmpty) category = DbMappers.categoryFromRow(cr.first);
    }
    PublicAuthor? author;
    final authId = (r['author_user_id'] as num?)?.toInt();
    if (authId != null) {
      final ar = await _db.query(DatabaseTables.authorsPublic, where: 'id = ?', whereArgs: [authId], limit: 1);
      if (ar.isNotEmpty) author = DbMappers.publicAuthorFromRow(ar.first);
    }
    final tagRows = await _db.rawQuery(
      '''
      SELECT t.* FROM ${DatabaseTables.tags} t
      JOIN ${DatabaseTables.articleTag} at ON at.tag_id = t.id
      WHERE at.article_id = ?
      ORDER BY t.id ASC
      ''',
      [id],
    );
    Civilization? civ;
    final civId = (r['civilization_id'] as num?)?.toInt();
    if (civId != null) {
      final cr = await _db.query(DatabaseTables.civilizations, where: 'id = ?', whereArgs: [civId], limit: 1);
      if (cr.isNotEmpty) {
        final ctr = await _db.query(DatabaseTables.civilizationTranslations, where: 'civilization_id = ?', whereArgs: [civId]);
        civ = Civilization(
          id: civId,
          slug: cr.first['slug'] as String,
          periodIsApproximate: ((cr.first['period_is_approximate'] as num?) ?? 1) == 1,
          accentColor: (cr.first['accent_color'] as String?) ?? '#8E3028',
          workflowStatus: cr.first['workflow_status'] as String,
          sortOrder: ((cr.first['sort_order'] as num?) ?? 0).toInt(),
          translations: ctr.map(DbMappers.civTranslationFromRow).toList(),
        );
      }
    }
    HistoricalSite? site;
    final siteId = (r['historical_site_id'] as num?)?.toInt();
    if (siteId != null) {
      final sr = await _db.query(DatabaseTables.historicalSites, where: 'id = ?', whereArgs: [siteId], limit: 1);
      if (sr.isNotEmpty) {
        final str = await _db.query(DatabaseTables.siteTranslations, where: 'historical_site_id = ?', whereArgs: [siteId]);
        site = HistoricalSite(
          id: siteId,
          slug: sr.first['slug'] as String,
          siteType: sr.first['site_type'] as String,
          governorateAr: sr.first['governorate_ar'] as String,
          governorateEn: sr.first['governorate_en'] as String,
          coordIsApproximate: ((sr.first['coord_is_approximate'] as num?) ?? 1) == 1,
          isFeatured: ((sr.first['is_featured'] as num?) ?? 0) == 1,
          workflowStatus: sr.first['workflow_status'] as String,
          sortOrder: ((sr.first['sort_order'] as num?) ?? 0).toInt(),
          translations: str.map(DbMappers.siteTranslationFromRow).toList(),
        );
      }
    }
    return Article(
      id: id,
      slug: r['slug'] as String,
      categoryId: catId,
      civilizationId: civId,
      historicalSiteId: siteId,
      authorUserId: authId,
      heroMediaId: (r['hero_media_id'] as num?)?.toInt(),
      isFeatured: ((r['is_featured'] as num?) ?? 0) == 1,
      workflowStatus: r['workflow_status'] as String,
      readingMinutes: ((r['reading_minutes'] as num?) ?? 6).toInt(),
      publishedAt: r['published_at'] as String?,
      lastReviewedAt: r['last_reviewed_at'] as String?,
      category: category,
      civilization: civ,
      site: site,
      author: author,
      heroMedia: media,
      translations: trRows.map(DbMappers.articleTranslationFromRow).toList(),
      tags: tagRows.map(DbMappers.tagFromRow).toList(),
    );
  }

  Future<List<Article>> fetchArticles({
    required String locale,
    String? query,
    String? categorySlug,
    String? tagSlug,
    int? civilizationId,
    int? siteId,
  }) async {
    final whereParts = <String>['a.workflow_status = ?'];
    final args = <Object?>['published'];
    final joins = <String>[
      'JOIN ${DatabaseTables.articleTranslations} tr ON tr.article_id = a.id',
    ];
    whereParts.add('tr.locale = ?');
    args.add(locale);
    whereParts.add('tr.translation_status = ?');
    args.add('published');

    if (categorySlug != null && categorySlug.trim().isNotEmpty) {
      joins.add('JOIN ${DatabaseTables.categories} cat ON cat.id = a.category_id');
      whereParts.add('cat.slug = ?');
      args.add(categorySlug.trim());
    }
    if (tagSlug != null && tagSlug.trim().isNotEmpty) {
      joins.add('JOIN ${DatabaseTables.articleTag} atg ON atg.article_id = a.id');
      joins.add('JOIN ${DatabaseTables.tags} tg ON tg.id = atg.tag_id');
      whereParts.add('tg.slug = ?');
      args.add(tagSlug.trim());
    }
    if (civilizationId != null) {
      whereParts.add('a.civilization_id = ?');
      args.add(civilizationId);
    }
    if (siteId != null) {
      whereParts.add('a.historical_site_id = ?');
      args.add(siteId);
    }

    final rows = await _db.rawQuery(
      'SELECT DISTINCT a.* FROM ${DatabaseTables.articles} a ${joins.join(' ')} '
      'WHERE ${whereParts.join(' AND ')} '
      'ORDER BY a.is_featured DESC, a.published_at DESC, a.id DESC',
      args,
    );
    var items = <Article>[];
    for (final r in rows) {
      items.add(await _hydrateArticle(r));
    }
    if (query != null && query.trim().isNotEmpty) {
      final normQ = normalizeSearchText(query);
      items = items.where((a) {
        final tr = a.publishedTranslation(locale);
        final blob = normalizeSearchText(
          '${tr?.title ?? ''} ${tr?.excerpt ?? ''} ${tr?.bodyHtml ?? ''}',
        );
        return blob.contains(normQ);
      }).toList();
    }
    return items;
  }

  Future<Article?> fetchArticleById(int id) async {
    final rows = await _db.query(
      DatabaseTables.articles,
      where: 'id = ? AND workflow_status = ?',
      whereArgs: [id, 'published'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateArticle(rows.first);
  }

  // ---- Search ----

  Future<List<SearchResultItem>> search(
    String query, {
    String? entityType,
    String locale = 'ar',
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    final hasMusnad = containsMusnadChars(trimmed);
    final norm = normalizeSearchText(trimmed);

    final whereParts = <String>[];
    final args = <Object?>[];

    if (entityType != null && entityType.isNotEmpty) {
      whereParts.add('entity_type = ?');
      args.add(entityType);
    }

    if (hasMusnad) {
      whereParts.add('search_raw_musnad LIKE ?');
      args.add('%$trimmed%');
    } else {
      final tokens = norm.split(' ').where((t) => t.isNotEmpty).toList();
      for (final tok in tokens) {
        whereParts.add('(search_text_norm LIKE ? OR search_raw_musnad LIKE ?)');
        args.add('%$tok%');
        args.add('%$tok%');
      }
    }

    final rows = await _db.query(
      DatabaseTables.searchIndex,
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: '''
        CASE entity_type
          WHEN 'civilization' THEN 1
          WHEN 'site' THEN 2
          WHEN 'inscription' THEN 3
          WHEN 'article' THEN 4
          WHEN 'book' THEN 5
          WHEN 'figure' THEN 6
          WHEN 'artifact' THEN 7
          ELSE 9
        END ASC, id ASC
      ''',
      limit: 80,
    );
    return rows.map(DbMappers.searchResultFromRow).toList();
  }

  // ---- Pages & Sources & Settings ----

  Future<List<PageRecord>> fetchFooterPages() async {
    final rows = await _db.query(
      DatabaseTables.pages,
      where: 'is_published = 1 AND show_in_footer = 1',
      orderBy: 'id ASC',
    );
    return rows.map(DbMappers.pageFromRow).toList();
  }

  Future<PageRecord?> fetchPageBySlug(String slug) async {
    final rows = await _db.query(
      DatabaseTables.pages,
      where: 'slug = ? AND is_published = 1',
      whereArgs: [slug],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DbMappers.pageFromRow(rows.first);
  }

  Future<List<SourceRecord>> fetchVerifiedSources() async {
    final rows = await _db.query(
      DatabaseTables.sources,
      where: 'is_verified = 1',
      orderBy: 'year ASC, id ASC',
    );
    return rows.map((r) => DbMappers.sourceFromRow(r)).toList();
  }

  Future<Map<String, String>> fetchSettings() async {
    final rows = await _db.query(DatabaseTables.settings);
    return {
      for (final r in rows) r['key'] as String: (r['value'] as String?) ?? '',
    };
  }

  // ---- Favorites, Bookmarks & Preferences ----

  Future<Set<String>> fetchFavoriteKeys() async {
    final rows = await _db.query(
      DatabaseTables.favorites,
      columns: ['entity_type', 'entity_id'],
    );
    return {
      for (final r in rows) '${r['entity_type']}:${r['entity_id']}',
    };
  }

  Future<bool> isFavorite(String entityType, int entityId) async {
    final rows = await _db.query(
      DatabaseTables.favorites,
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<bool> toggleFavorite(String entityType, int entityId) async {
    final exists = await isFavorite(entityType, entityId);
    if (exists) {
      await _db.delete(
        DatabaseTables.favorites,
        where: 'entity_type = ? AND entity_id = ?',
        whereArgs: [entityType, entityId],
      );
      return false;
    } else {
      await _db.insert(
        DatabaseTables.favorites,
        {
          'entity_type': entityType,
          'entity_id': entityId,
          'created_at': DateTime.now().toUtc().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      return true;
    }
  }

  Future<List<SavedFavorite>> fetchFavorites({String? entityType}) async {
    final args = <Object?>[];
    var where = '';
    if (entityType != null && entityType.isNotEmpty) {
      where = 'WHERE f.entity_type = ?';
      args.add(entityType);
    }
    final rows = await _db.rawQuery(
      '''
      SELECT f.entity_type, f.entity_id, f.created_at,
             si.title_ar, si.title_en, si.subtitle_ar, si.subtitle_en, si.thumb_asset_path
      FROM ${DatabaseTables.favorites} f
      LEFT JOIN ${DatabaseTables.searchIndex} si
        ON si.entity_type = f.entity_type AND si.entity_id = f.entity_id
      $where
      ORDER BY f.created_at DESC
      ''',
      args,
    );
    return rows.map((r) {
      return SavedFavorite(
        entityType: r['entity_type'] as String,
        entityId: (r['entity_id'] as num).toInt(),
        createdAt: r['created_at'] as String,
        titleAr: r['title_ar'] as String?,
        titleEn: r['title_en'] as String?,
        subtitleAr: r['subtitle_ar'] as String?,
        subtitleEn: r['subtitle_en'] as String?,
        thumbAssetPath: r['thumb_asset_path'] as String?,
      );
    }).toList();
  }

  Future<SavedBookmark?> fetchBookmark(String entityType, int entityId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT b.entity_type, b.entity_id, b.tag, b.note, b.created_at, b.updated_at,
             si.title_ar, si.title_en, si.subtitle_ar, si.subtitle_en, si.thumb_asset_path
      FROM ${DatabaseTables.bookmarks} b
      LEFT JOIN ${DatabaseTables.searchIndex} si
        ON si.entity_type = b.entity_type AND si.entity_id = b.entity_id
      WHERE b.entity_type = ? AND b.entity_id = ?
      LIMIT 1
      ''',
      [entityType, entityId],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    return SavedBookmark(
      entityType: r['entity_type'] as String,
      entityId: (r['entity_id'] as num).toInt(),
      tag: (r['tag'] as String?) ?? '',
      note: (r['note'] as String?) ?? '',
      createdAt: r['created_at'] as String,
      updatedAt: r['updated_at'] as String,
      titleAr: r['title_ar'] as String?,
      titleEn: r['title_en'] as String?,
      subtitleAr: r['subtitle_ar'] as String?,
      subtitleEn: r['subtitle_en'] as String?,
      thumbAssetPath: r['thumb_asset_path'] as String?,
    );
  }

  Future<Map<String, SavedBookmark>> fetchBookmarkMap() async {
    final list = await fetchBookmarks();
    return {
      for (final b in list) '${b.entityType}:${b.entityId}': b,
    };
  }

  Future<void> upsertBookmark({
    required String entityType,
    required int entityId,
    required String tag,
    required String note,
  }) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await _db.query(
      DatabaseTables.bookmarks,
      columns: ['id', 'created_at'],
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      await _db.update(
        DatabaseTables.bookmarks,
        {
          'tag': tag.trim(),
          'note': note.trim(),
          'updated_at': now,
        },
        where: 'entity_type = ? AND entity_id = ?',
        whereArgs: [entityType, entityId],
      );
    } else {
      await _db.insert(
        DatabaseTables.bookmarks,
        {
          'entity_type': entityType,
          'entity_id': entityId,
          'tag': tag.trim(),
          'note': note.trim(),
          'created_at': now,
          'updated_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
  }

  Future<void> deleteBookmark(String entityType, int entityId) async {
    await _db.delete(
      DatabaseTables.bookmarks,
      where: 'entity_type = ? AND entity_id = ?',
      whereArgs: [entityType, entityId],
    );
  }

  Future<List<SavedBookmark>> fetchBookmarks({String? tag}) async {
    final args = <Object?>[];
    var where = '';
    if (tag != null && tag.trim().isNotEmpty) {
      where = 'WHERE b.tag = ?';
      args.add(tag.trim());
    }
    final rows = await _db.rawQuery(
      '''
      SELECT b.entity_type, b.entity_id, b.tag, b.note, b.created_at, b.updated_at,
             si.title_ar, si.title_en, si.subtitle_ar, si.subtitle_en, si.thumb_asset_path
      FROM ${DatabaseTables.bookmarks} b
      LEFT JOIN ${DatabaseTables.searchIndex} si
        ON si.entity_type = b.entity_type AND si.entity_id = b.entity_id
      $where
      ORDER BY b.updated_at DESC
      ''',
      args,
    );
    return rows.map((r) {
      return SavedBookmark(
        entityType: r['entity_type'] as String,
        entityId: (r['entity_id'] as num).toInt(),
        tag: (r['tag'] as String?) ?? '',
        note: (r['note'] as String?) ?? '',
        createdAt: r['created_at'] as String,
        updatedAt: r['updated_at'] as String,
        titleAr: r['title_ar'] as String?,
        titleEn: r['title_en'] as String?,
        subtitleAr: r['subtitle_ar'] as String?,
        subtitleEn: r['subtitle_en'] as String?,
        thumbAssetPath: r['thumb_asset_path'] as String?,
      );
    }).toList();
  }

  Future<List<String>> fetchBookmarkTags() async {
    final rows = await _db.rawQuery(
      "SELECT DISTINCT tag FROM ${DatabaseTables.bookmarks} WHERE tag != '' ORDER BY tag ASC",
    );
    return rows.map((r) => r['tag'] as String).toList();
  }

  Future<String?> fetchPreference(String key) async {
    final rows = await _db.query(
      DatabaseTables.appPreferences,
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> savePreference(String key, String value) async {
    await _db.insert(
      DatabaseTables.appPreferences,
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}

/// Expose AppConstants reference to avoid unused import warnings if refactored.
String citableTypeFor(String entityType) {
  return switch (entityType) {
    AppConstants.entityCivilization => AppConstants.citableCivilization,
    AppConstants.entitySite => AppConstants.citableSite,
    AppConstants.entityArticle => AppConstants.citableArticle,
    AppConstants.entityBook => AppConstants.citableBook,
    AppConstants.entityInscription => AppConstants.citableInscription,
    AppConstants.entityFigure => AppConstants.citableFigure,
    _ => entityType,
  };
}
