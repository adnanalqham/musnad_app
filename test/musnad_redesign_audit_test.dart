import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musnad_app/app.dart';
import 'package:musnad_app/core/theme/musnad_theme.dart';
import 'package:musnad_app/data/datasources/musnad_local_datasource.dart';
import 'package:musnad_app/data/repositories/musnad_ai_on_device_repository.dart';
import 'package:musnad_app/data/repositories/sqlite_repositories.dart';
import 'package:musnad_app/database/musnad_database.dart';
import 'package:musnad_app/domain/repositories/content_repositories.dart';
import 'package:musnad_app/domain/repositories/musnad_ai_repository.dart';
import 'package:musnad_app/domain/repositories/saved_repository.dart';
import 'package:musnad_app/features/ai_assistant/presentation/musnad_ai_controller.dart';
import 'package:musnad_app/features/ai_assistant/screens/musnad_ai_chat_screen.dart';
import 'package:musnad_app/features/civilizations/civilization_detail_screen.dart';
import 'package:musnad_app/features/journal/article_detail_screen.dart';
import 'package:musnad_app/features/library/book_detail_screen.dart';
import 'package:musnad_app/features/musnad/inscription_detail_screen.dart';
import 'package:musnad_app/features/pages/static_page_screen.dart';
import 'package:musnad_app/features/search/search_screen.dart';
import 'package:musnad_app/features/settings/settings_screen.dart';
import 'package:musnad_app/features/sites/site_detail_screen.dart';
import 'package:musnad_app/localization/app_locale_controller.dart';
import 'package:musnad_app/localization/app_theme_controller.dart';
import 'package:musnad_app/presentation/saved_controller.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Mobile-viewport (360x800) RTL/LTR + Light/Dark overflow and navigation audit
/// for the simplified consumer redesign of MUSNAD.
void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late MusnadDatabase db;
  late SqliteHeritageRepository heritage;
  late SqliteLibraryRepository library;
  late SqliteJournalRepository journal;
  late SqliteEpigraphyRepository epigraphy;
  late SqliteMediaRepository media;
  late SqliteSearchRepository search;
  late SqlitePagesRepository pages;
  late SqliteSavedRepository saved;
  late MusnadAiOnDeviceRepository aiRepo;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('musnad_redesign_');
    final copyPath = p.join(tempDir.path, 'musnad_redesign.db');
    await File('assets/database/musnad.db').copy(copyPath);
    db = await MusnadDatabase.openAtPath(copyPath);
    final ds = MusnadLocalDataSource(db.db);
    heritage = SqliteHeritageRepository(ds);
    library = SqliteLibraryRepository(ds);
    journal = SqliteJournalRepository(ds);
    epigraphy = SqliteEpigraphyRepository(ds);
    media = SqliteMediaRepository(ds);
    search = SqliteSearchRepository(ds);
    pages = SqlitePagesRepository(ds);
    saved = SqliteSavedRepository(ds);
    aiRepo = MusnadAiOnDeviceRepository();
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  void setPhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  Widget wrap(Widget child, String locale, {bool isDark = false}) {
    return MultiProvider(
      key: ValueKey('wrap_${locale}_$isDark'),
      providers: [
        Provider<HeritageRepository>.value(value: heritage),
        Provider<LibraryRepository>.value(value: library),
        Provider<JournalRepository>.value(value: journal),
        Provider<EpigraphyRepository>.value(value: epigraphy),
        Provider<MediaRepository>.value(value: media),
        Provider<SearchRepository>.value(value: search),
        Provider<PagesRepository>.value(value: pages),
        Provider<SavedRepository>.value(value: saved),
        Provider<MusnadAiRepository>.value(value: aiRepo),
        ChangeNotifierProvider(
          create: (_) => AppLocaleController(saved, initialLocale: locale),
        ),
        ChangeNotifierProvider(
          create: (_) => AppThemeController(saved, initialMode: isDark ? 'dark' : 'light'),
        ),
        ChangeNotifierProvider(create: (_) => SavedController(saved)),
        ChangeNotifierProvider(create: (_) => MusnadAiController(aiRepo)),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: MusnadTheme.build(locale, isDark: isDark),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: child,
      ),
    );
  }

  test('Custom MUSNAD AI SVG emblem exists and matches clean monoline spec', () {
    final svgFile = File('assets/images/brand/musnad_ai_mark.svg');
    expect(svgFile.existsSync(), isTrue);
    final svg = svgFile.readAsStringSync();
    final markupOnly = svg.replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    expect(markupOnly, contains('viewBox="0 0 24 24"'));
    expect(markupOnly, contains('stroke-width="1.75"'));
    expect(markupOnly, contains('stroke="currentColor"'));
    expect(markupOnly.toLowerCase(), isNot(contains('robot')));
    expect(markupOnly.toLowerCase(), isNot(contains('sparkle')));
  });

  testWidgets('Consumer 5-tab shell has zero Drawer, clean Explore (3 tabs), direct Assistant chat, Saved, and Account with real theme toggle', (tester) async {
    setPhoneViewport(tester);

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
          musnadAiRepository: aiRepo,
          initialLocale: 'ar',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(Drawer), findsNothing);
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('استكشف'), findsOneWidget);
    expect(find.text('المساعد'), findsOneWidget);
    expect(find.text('المحفوظات'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Tab 1: Explore (3 clean tabs: الحضارات / المواقع / الآثار)
    await tester.tap(find.text('استكشف'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
    expect(find.text('الحضارات'), findsOneWidget);
    expect(find.text('المواقع'), findsOneWidget);
    expect(find.text('الآثار'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('المواقع'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('الآثار'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
    await tester.pump();
    expect(tester.takeException(), isNull);

    // Tab 2: Direct Assistant Chat (no Hub, no suggestion block, no jargon!)
    await tester.tap(find.text('المساعد'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(MusnadAiChatScreen), findsOneWidget);
    expect(find.text('اسأل عن تاريخ اليمن'), findsOneWidget);
    expect(find.textContaining('TF-IDF'), findsNothing);
    expect(find.textContaining('MobileNet'), findsNothing);
    expect(find.textContaining('FastAPI'), findsNothing);
    expect(tester.takeException(), isNull);

    // Tab 3: Saved
    await tester.tap(find.text('المحفوظات'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);

    // Tab 4: Account (no inventory stats, real Light/Dark toggle!)
    await tester.tap(find.text('حسابي'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('اللغة'), findsOneWidget);
    expect(find.text('المظهر'), findsOneWidget);
    expect(find.text('TF-IDF'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() async {
      await tester.tap(find.text('داكن'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });

  testWidgets('All detail, search, static, and chat screens render zero overflow in AR/EN and Light/Dark on 360px phone', (tester) async {
    setPhoneViewport(tester);

    final screens = <({String name, Widget widget})>[
      (name: 'CivilizationDetail', widget: const CivilizationDetailScreen(civilizationId: 1)),
      (name: 'SiteDetail', widget: const SiteDetailScreen(siteId: 1)),
      (name: 'InscriptionDetail', widget: const InscriptionDetailScreen(inscriptionId: 1)),
      (name: 'BookDetail', widget: const BookDetailScreen(bookId: 1)),
      (name: 'ArticleDetail', widget: const ArticleDetailScreen(articleId: 1)),
      (name: 'SearchScreen', widget: const SearchScreen()),
      (name: 'StaticCredits', widget: const StaticPageScreen(slug: 'credits')),
      (name: 'SettingsScreen', widget: const SettingsScreen()),
      (name: 'AssistantChat', widget: const MusnadAiChatScreen()),
    ];

    for (final cfg in const [
      (locale: 'ar', dark: false),
      (locale: 'en', dark: false),
      (locale: 'ar', dark: true),
    ]) {
      for (final s in screens) {
        await tester.runAsync(() async {
          await tester.pumpWidget(wrap(s.widget, cfg.locale, isDark: cfg.dark));
          await Future<void>.delayed(const Duration(milliseconds: 250));
        });
        await tester.pump();
        final err = tester.takeException();
        expect(
          err,
          isNull,
          reason: '${s.name} [${cfg.locale}, dark=${cfg.dark}] threw: $err',
        );
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    }
  });
}
