import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'data/datasources/musnad_local_datasource.dart';
import 'data/repositories/sqlite_repositories.dart';
import 'database/musnad_database.dart';
import 'localization/app_theme_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Keep edge-to-edge museum obsidian/ivory system bars calm and legible
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFFFFFEFC),
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Open bundled offline SQLite database (zero remote connections)
  final musnadDb = await MusnadDatabase.instance();
  final dataSource = MusnadLocalDataSource(musnadDb.db);

  final savedRepository = SqliteSavedRepository(dataSource);
  final savedLocale = await savedRepository.getPreference('locale') ?? 'ar';
  final savedTheme =
      await savedRepository.getPreference(AppThemeController.prefKey) ?? 'light';

  runApp(
    MusnadApp(
      heritageRepository: SqliteHeritageRepository(dataSource),
      libraryRepository: SqliteLibraryRepository(dataSource),
      journalRepository: SqliteJournalRepository(dataSource),
      epigraphyRepository: SqliteEpigraphyRepository(dataSource),
      mediaRepository: SqliteMediaRepository(dataSource),
      searchRepository: SqliteSearchRepository(dataSource),
      pagesRepository: SqlitePagesRepository(dataSource),
      savedRepository: savedRepository,
      initialLocale: savedLocale,
      initialThemeMode: savedTheme,
    ),
  );
}
