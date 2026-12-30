import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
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
import 'package:musnad_app/features/sites/site_detail_screen.dart';
import 'package:musnad_app/localization/app_locale_controller.dart';
import 'package:musnad_app/localization/app_theme_controller.dart';
import 'package:musnad_app/presentation/saved_controller.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadBundledFonts() async {
  Future<void> loadFamily(String family, List<String> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }

  await loadFamily('IBMPlexSansArabic', [
    'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'assets/fonts/IBMPlexSansArabic-Medium.ttf',
    'assets/fonts/IBMPlexSansArabic-SemiBold.ttf',
    'assets/fonts/IBMPlexSansArabic-Bold.ttf',
  ]);
  await loadFamily('Inter', ['assets/fonts/Inter-Variable.ttf']);
  await loadFamily('Newsreader', ['assets/fonts/Newsreader-Variable.ttf']);
  await loadFamily('NotoSansOldSouthArabian', [
    'assets/fonts/NotoSansOldSouthArabian-Regular.ttf',
  ]);
  final matFont = File(
    r'C:\src\flutter\bin\cache\artifacts\material_fonts\materialicons-regular.otf',
  );
  if (matFont.existsSync()) {
    final loader = FontLoader('MaterialIcons');
    loader.addFont(Future.value(ByteData.sublistView(matFont.readAsBytesSync())));
    await loader.load();
  }
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundaryKey,
  String outPath,
) async {
  await tester.pump();
  await tester.runAsync(() async {
    final boundary =
        boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File(outPath)..parent.createSync(recursive: true);
    await file.writeAsBytes(byteData!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final outDir = Platform.environment['MUSNAD_SCREENSHOT_DIR'];

  testWidgets('Render real phone screenshots of redesigned MUSNAD screens', (tester) async {
    if (outDir == null || outDir.isEmpty) return;

    await _loadBundledFonts();

    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final tempDir = await tester.runAsync(
      () => Directory.systemTemp.createTemp('musnad_shots_'),
    );
    final copyPath = p.join(tempDir!.path, 'musnad_shots.db');
    await tester.runAsync(() => File('assets/database/musnad.db').copy(copyPath));
    final db = await tester.runAsync(() => MusnadDatabase.openAtPath(copyPath));
    final ds = MusnadLocalDataSource(db!.db);
    final heritage = SqliteHeritageRepository(ds);
    final library = SqliteLibraryRepository(ds);
    final journal = SqliteJournalRepository(ds);
    final epigraphy = SqliteEpigraphyRepository(ds);
    final media = SqliteMediaRepository(ds);
    final search = SqliteSearchRepository(ds);
    final pages = SqlitePagesRepository(ds);
    final saved = SqliteSavedRepository(ds);
    final aiRepo = MusnadAiOnDeviceRepository();

    final boundaryKey = GlobalKey();

    Future<void> waitFrames([int ms = 500]) async {
      await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      // One more quick settle so decoded image frames paint
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump();
    }

    // ignore: avoid_print
    print('SHOT: mount app');
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundaryKey,
        child: MusnadApp(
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
      ),
    );
    await waitFrames(700);
    // ignore: avoid_print
    print('SHOT: 01 home');
    await _capture(tester, boundaryKey, '$outDir/01_home_ar_light.png');

    await tester.tap(find.text('استكشف'));
    await waitFrames(400);
    await tester.runAsync(() async {
      final ctx = boundaryKey.currentContext;
      if (ctx != null) {
        for (final f in [
          'assets/images/archive/met-sabaean-votive-plaque.webp',
          'assets/images/archive/shibam-hadhramaut-01.webp',
          'assets/images/archive/barran-temple-01.webp',
          'assets/images/archive/barran-temple-02.webp',
          'assets/images/archive/zafar-himyar-01.webp',
        ]) {
          if (File(f).existsSync()) {
            await precacheImage(AssetImage(f), ctx);
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    });
    await waitFrames(400);
    // ignore: avoid_print
    print('SHOT: 02 explore');
    await _capture(tester, boundaryKey, '$outDir/02_explore_ar_light.png');

    await tester.tap(find.text('المساعد'));
    await waitFrames(300);
    // ignore: avoid_print
    print('SHOT: 03 assistant empty');
    await _capture(tester, boundaryKey, '$outDir/03_assistant_empty_ar.png');

    final chatCtx = tester.element(find.byType(MusnadAiChatScreen));
    await tester.runAsync(() async {
      await chatCtx.read<MusnadAiController>().askQuestion('حدثني عن معبد برّان', locale: 'ar');
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    await waitFrames(250);
    // ignore: avoid_print
    print('SHOT: 04 assistant answer');
    await _capture(tester, boundaryKey, '$outDir/04_assistant_answer_ar.png');

    await tester.tap(find.text('حسابي'));
    await waitFrames(250);
    // ignore: avoid_print
    print('SHOT: 05 account light');
    await _capture(tester, boundaryKey, '$outDir/05_account_ar_light.png');

    await tester.runAsync(() async {
      await tester.tap(find.text('داكن'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.tap(find.text('الرئيسية'));
    await waitFrames(400);
    // ignore: avoid_print
    print('SHOT: 06 home dark');
    await _capture(tester, boundaryKey, '$outDir/06_home_ar_dark.png');

    final siteKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: siteKey,
        child: MultiProvider(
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
            ChangeNotifierProvider(create: (_) => AppLocaleController(saved, initialLocale: 'ar')),
            ChangeNotifierProvider(create: (_) => AppThemeController(saved)),
            ChangeNotifierProvider(create: (_) => SavedController(saved)),
            ChangeNotifierProvider(create: (_) => MusnadAiController(aiRepo)),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('ar'),
            theme: MusnadTheme.build('ar', isDark: false),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const SiteDetailScreen(siteId: 1),
          ),
        ),
      ),
    );
    await waitFrames(600);
    // ignore: avoid_print
    print('SHOT: 07 site detail');
    await _capture(tester, siteKey, '$outDir/07_site_detail_ar.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await waitFrames(300);
    await tester.runAsync(() async {
      await db.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });
    // ignore: avoid_print
    print('SHOT: DONE');
  });
}
