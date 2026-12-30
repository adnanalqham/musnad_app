import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'core/theme/musnad_theme.dart';
import 'data/repositories/musnad_ai_on_device_repository.dart';
import 'domain/repositories/content_repositories.dart';
import 'domain/repositories/musnad_ai_repository.dart';
import 'domain/repositories/saved_repository.dart';
import 'features/ai_assistant/presentation/musnad_ai_controller.dart';
import 'features/shell/main_shell.dart';
import 'localization/app_locale_controller.dart';
import 'localization/app_theme_controller.dart';
import 'presentation/saved_controller.dart';

class MusnadApp extends StatelessWidget {
  const MusnadApp({
    super.key,
    required this.heritageRepository,
    required this.libraryRepository,
    required this.journalRepository,
    required this.epigraphyRepository,
    required this.mediaRepository,
    required this.searchRepository,
    required this.pagesRepository,
    required this.savedRepository,
    required this.initialLocale,
    this.initialThemeMode = 'light',
    this.musnadAiRepository,
  });

  final HeritageRepository heritageRepository;
  final LibraryRepository libraryRepository;
  final JournalRepository journalRepository;
  final EpigraphyRepository epigraphyRepository;
  final MediaRepository mediaRepository;
  final SearchRepository searchRepository;
  final PagesRepository pagesRepository;
  final SavedRepository savedRepository;
  final MusnadAiRepository? musnadAiRepository;
  final String initialLocale;
  final String initialThemeMode;

  @override
  Widget build(BuildContext context) {
    final aiRepo = musnadAiRepository ?? MusnadAiOnDeviceRepository();
    return MultiProvider(
      providers: [
        Provider<HeritageRepository>.value(value: heritageRepository),
        Provider<LibraryRepository>.value(value: libraryRepository),
        Provider<JournalRepository>.value(value: journalRepository),
        Provider<EpigraphyRepository>.value(value: epigraphyRepository),
        Provider<MediaRepository>.value(value: mediaRepository),
        Provider<SearchRepository>.value(value: searchRepository),
        Provider<PagesRepository>.value(value: pagesRepository),
        Provider<SavedRepository>.value(value: savedRepository),
        Provider<MusnadAiRepository>.value(value: aiRepo),
        ChangeNotifierProvider<AppLocaleController>(
          create: (_) => AppLocaleController(
            savedRepository,
            initialLocale: initialLocale,
          ),
        ),
        ChangeNotifierProvider<AppThemeController>(
          create: (_) => AppThemeController(
            savedRepository,
            initialMode: initialThemeMode,
          ),
        ),
        ChangeNotifierProvider<SavedController>(
          create: (_) => SavedController(savedRepository)..refresh(),
        ),
        ChangeNotifierProvider<MusnadAiController>(
          create: (_) => MusnadAiController(aiRepo)..initialize(),
        ),
      ],
      child: Consumer2<AppLocaleController, AppThemeController>(
        builder: (context, localeCtrl, themeCtrl, _) {
          final loc = localeCtrl.localeCode;
          return MaterialApp(
            title: loc == 'en' ? 'MUSNAD' : 'مُسند',
            debugShowCheckedModeBanner: false,
            theme: MusnadTheme.build(loc, isDark: false),
            darkTheme: MusnadTheme.build(loc, isDark: true),
            themeMode: themeCtrl.themeMode,
            locale: Locale(loc),
            supportedLocales: const [
              Locale('ar'),
              Locale('en'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
