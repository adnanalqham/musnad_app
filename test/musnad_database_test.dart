import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musnad_app/app.dart';
import 'package:musnad_app/core/constants/app_constants.dart';
import 'package:musnad_app/data/datasources/musnad_local_datasource.dart';
import 'package:musnad_app/data/repositories/sqlite_repositories.dart';
import 'package:musnad_app/database/musnad_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late MusnadDatabase musnadDb;
  late MusnadLocalDataSource ds;
  late SqliteHeritageRepository heritage;
  late SqliteLibraryRepository library;
  late SqliteJournalRepository journal;
  late SqliteEpigraphyRepository epigraphy;
  late SqliteMediaRepository media;
  late SqliteSearchRepository search;
  late SqlitePagesRepository pages;
  late SqliteSavedRepository saved;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('musnad_test_');
    final copyPath = p.join(tempDir.path, 'musnad_test.db');
    await File('assets/database/musnad.db').copy(copyPath);

    musnadDb = await MusnadDatabase.openAtPath(copyPath);
    ds = MusnadLocalDataSource(musnadDb.db);
    heritage = SqliteHeritageRepository(ds);
    library = SqliteLibraryRepository(ds);
    journal = SqliteJournalRepository(ds);
    epigraphy = SqliteEpigraphyRepository(ds);
    media = SqliteMediaRepository(ds);
    search = SqliteSearchRepository(ds);
    pages = SqlitePagesRepository(ds);
    saved = SqliteSavedRepository(ds);
  });

  tearDown(() async {
    await musnadDb.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('offline SQLite contains exact extracted heritage counts', () async {
    final civs = await heritage.getCivilizations(locale: 'ar');
    final sites = await heritage.getSites(locale: 'ar');
    final figures = await heritage.getAllFigures();
    final books = await library.getBooks();
    final articlesAr = await journal.getArticles(locale: 'ar');
    final articlesEn = await journal.getArticles(locale: 'en');
    final inscriptions = await epigraphy.getInscriptions();
    final alphabet = await epigraphy.getAlphabet(includeDivider: true);
    final dbs = await epigraphy.getEpigraphyDatabases();
    final assets = await media.getDocumentaryAssets();
    final verifiedSources = await pages.getVerifiedSources();

    expect(civs.length, 6);
    expect(sites.length, 10);
    expect(figures.length, 6);
    expect(books.length, 8);
    expect(articlesAr.length, 6);
    // Article #6 EN translation is 'draft' and must NOT be exposed as published!
    expect(articlesEn.length, 5);
    expect(inscriptions.length, 5);
    expect(alphabet.length, 30); // 29 letters + 1 word divider
    expect(dbs.length, 4);
    expect(assets.length, 26);
    expect(assets.every((m) => m.isDocumentary && !m.isAiGenerated), isTrue);
    expect(verifiedSources.length, 8);
  });

  test('every media_assets entry maps to an existing local WebP asset', () async {
    final assets = await media.getDocumentaryAssets();
    for (final m in assets) {
      expect(File(m.assetPath).existsSync(), isTrue, reason: 'Missing ${m.assetPath}');
      expect(File(m.thumbAssetPath).existsSync(), isTrue, reason: 'Missing ${m.thumbAssetPath}');
    }
  });

  test('normalized Arabic, English, code, and Musnad search works offline', () async {
    final marib = await search.search('مارب', locale: 'ar');
    expect(marib.isNotEmpty, isTrue);

    final saba = await search.search('سبا', locale: 'ar');
    expect(saba.any((r) => r.entityType == AppConstants.entityCivilization), isTrue);

    final shibam = await search.search('Shibam', locale: 'en');
    expect(shibam.any((r) => r.entityType == AppConstants.entitySite), isTrue);

    final code = await search.search('FITZ-SAB-01', locale: 'en');
    expect(code.any((r) => r.entityType == AppConstants.entityInscription), isTrue);

    final musnadGlyph = await search.search('\u{10A6A}\u{10A68}\u{10A71}', locale: 'ar');
    expect(musnadGlyph.any((r) => r.entityType == AppConstants.entityInscription), isTrue);
  });

  test('relationships link civilizations, sites, inscriptions, books, and citations', () async {
    final saba = await heritage.getCivilizationBySlug('saba');
    expect(saba, isNotNull);
    expect(saba!.sites, isNotEmpty);
    expect(saba.citations, isNotEmpty);

    final barran = await heritage.getSiteBySlug('barran-temple-marib');
    expect(barran, isNotNull);
    expect(barran!.gallery, isNotEmpty);
    expect(barran.citations, isNotEmpty);

    final bookDetail = await library.getBookById(1);
    expect(bookDetail, isNotNull);
    expect(bookDetail!.book.authors, isNotEmpty);
    expect(bookDetail.book.links, isNotEmpty);
  });

  test('local favorites, tagged bookmarks, and locale preferences persist', () async {
    final added = await saved.toggleFavorite(AppConstants.entitySite, 1);
    expect(added, isTrue);
    expect(await saved.isFavorite(AppConstants.entitySite, 1), isTrue);
    final favs = await saved.getFavorites();
    expect(favs.length, 1);
    expect(favs.first.titleAr, isNotEmpty);

    await saved.saveBookmark(
      entityType: AppConstants.entityInscription,
      entityId: 1,
      tag: 'بحث',
      note: 'مراجعة تاريخ النقش لاحقاً',
    );
    final bms = await saved.getBookmarks(tag: 'بحث');
    expect(bms.length, 1);
    expect(bms.first.note, contains('مراجعة'));

    await saved.setPreference('locale', 'en');
    expect(await saved.getPreference('locale'), 'en');
  });

  testWidgets('MusnadApp renders Arabic RTL and switches cleanly to English LTR', (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MusnadApp(
          heritageRepository: heritage,
          libraryRepository: library,
          journalRepository: journal,
          epigraphyRepository: epigraphy,
          mediaRepository: media,
          searchRepository: search,
          pagesRepository: pages,
          savedRepository: saved,
          initialLocale: 'ar',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('مُسند'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.byType(NavigationBar))),
      TextDirection.rtl,
    );

    // Navigate to Account tab ('حسابي') and switch language to EN
    await tester.tap(find.text('حسابي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() async {
      await tester.tap(find.text('EN'));
      await Future<void>.delayed(const Duration(milliseconds: 700));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Account'), findsWidgets);
    expect(
      Directionality.of(tester.element(find.byType(NavigationBar))),
      TextDirection.ltr,
    );

    // Toggle Dark mode and verify persistence
    await tester.runAsync(() async {
      await tester.tap(find.text('Dark'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await tester.pump();
    final pref = await tester.runAsync(() => saved.getPreference('theme_mode'));
    expect(pref, 'dark');

    // Unmount cleanly and drain async AI init / SQLite queries before tearDown closes DB
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump();
  });
}
