import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:musnad_app/core/theme/musnad_theme.dart';
import 'package:musnad_app/data/datasources/musnad_local_datasource.dart';
import 'package:musnad_app/data/repositories/sqlite_repositories.dart';
import 'package:musnad_app/database/musnad_database.dart';
import 'package:musnad_app/domain/entities/ai_models.dart';
import 'package:musnad_app/domain/repositories/content_repositories.dart';
import 'package:musnad_app/domain/repositories/musnad_ai_repository.dart';
import 'package:musnad_app/domain/repositories/saved_repository.dart';
import 'package:musnad_app/features/ai_assistant/presentation/musnad_ai_controller.dart';
import 'package:musnad_app/features/ai_assistant/screens/musnad_ai_chat_screen.dart';
import 'package:musnad_app/localization/app_locale_controller.dart';
import 'package:musnad_app/localization/app_theme_controller.dart';
import 'package:musnad_app/presentation/saved_controller.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeAiRepository implements MusnadAiRepository {
  bool returnInsufficient = false;
  bool throwSearchError = false;
  bool returnImageInsufficient = false;

  @override
  Future<AiHealthStatus> checkHealth() async => const AiHealthStatus(
        status: 'on_device_ready',
        version: 'on-device-1.0',
        retrievalReady: true,
        recommendationReady: true,
        imageMatchingReady: true,
        generativeLlm: false,
      );

  @override
  Future<AiSearchResponse> search(
    String query, {
    String lang = 'auto',
    int topK = 5,
    List<String>? entityTypes,
  }) async {
    if (throwSearchError) throw Exception('Simulated local failure');
    if (returnInsufficient) {
      return const AiSearchResponse(
        query: 'عاصمة فرنسا',
        detectedLanguage: 'ar',
        hasSufficientEvidence: false,
        topScore: 0.08,
        thresholdUsed: 0.14,
        oovRejected: true,
        messageAr: 'لم أجد معلومات موثقة كافية في قاعدة بيانات مُسند.',
        messageEn: 'Insufficient documented evidence in MUSNAD.',
      );
    }
    return const AiSearchResponse(
      query: 'معبد بران',
      detectedLanguage: 'ar',
      hasSufficientEvidence: true,
      topScore: 0.33,
      thresholdUsed: 0.14,
      results: [
        AiSearchHit(
          docId: 'site:1',
          entityType: 'site',
          entityId: 1,
          titleAr: 'معبد برّان (عرش بلقيس)',
          titleEn: 'Barran Temple (Throne of Bilqis)',
          snippet: 'أيقونة مأرب المعمارية بأعمدتها الحجرية الخمسة.',
          mediaId: 1,
          mediaThumbPath: 'assets/images/archive/thumbs/barran-temple-01.webp',
          similarityScore: 0.33,
          evidenceLevel: 'documented_direct',
          citations: [
            AiCitation(
              sourceId: 1,
              title: 'DASI Inscription Corpus',
              authorOrInstitution: 'Università di Pisa',
              year: '2011–present',
            ),
          ],
        ),
      ],
    );
  }

  @override
  Future<AiRecommendationResponse> recommend({
    String? docId,
    String? topic,
    String lang = 'ar',
    int topK = 6,
    bool includeArtifacts = true,
  }) async =>
      const AiRecommendationResponse(language: 'ar', found: true);

  @override
  Future<AiDocumentDetail?> getDocument(String docId) async => null;

  @override
  Future<AiImageMatchResponse> matchImage(
    Uint8List imageBytes,
    String filename, {
    String method = 'mobilenetv2_crop',
    int topK = 5,
    String lang = 'ar',
  }) async {
    if (returnImageInsufficient) {
      return const AiImageMatchResponse(
        method: 'mobilenetv2_crop',
        matchStatus: 'insufficient_evidence',
        hasSufficientEvidence: false,
        topSimilarity: 0.41,
        thresholdUsed: 0.56,
        disclaimerAr: 'مؤشر تقني فقط.',
        disclaimerEn: 'Technical indicator only.',
        messageAr: 'درجة التشابه غير كافية.',
        messageEn: 'Insufficient visual similarity.',
      );
    }
    return const AiImageMatchResponse(
      method: 'mobilenetv2_crop',
      matchStatus: 'high_similarity_candidate',
      hasSufficientEvidence: true,
      topSimilarity: 0.89,
      thresholdUsed: 0.56,
      disclaimerAr: 'التشابه البصري مؤشر تقني وليس توثيقاً مؤكداً.',
      disclaimerEn: 'Visual similarity is a technical indicator only.',
      messageAr: 'مرشح بصري محتمل للمراجعة البشرية فقط.',
      messageEn: 'Candidate for human review only.',
      matches: [
        AiImageMatchItem(
          mediaId: 1,
          docId: 'artifact:1',
          filename: 'barran-temple-01.webp',
          assetPath: 'assets/images/archive/barran-temple-01.webp',
          thumbAssetPath: 'assets/images/archive/thumbs/barran-temple-01.webp',
          titleAr: 'أعمدة معبد برّان',
          titleEn: 'Barran Temple Pillars',
          caption: 'مأرب',
          similarityScore: 0.89,
          similarityBand: 'high_similarity_candidate',
        ),
      ],
    );
  }
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late MusnadDatabase db;
  late _FakeAiRepository fakeAi;
  late SqliteHeritageRepository heritage;
  late SqliteSearchRepository search;
  late SqliteSavedRepository saved;
  late MusnadAiController aiCtrl;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('musnad_ai_chat_ui_');
    final copyPath = p.join(tempDir.path, 'musnad_ai_chat.db');
    await File('assets/database/musnad.db').copy(copyPath);
    db = await MusnadDatabase.openAtPath(copyPath);
    final ds = MusnadLocalDataSource(db.db);
    heritage = SqliteHeritageRepository(ds);
    search = SqliteSearchRepository(ds);
    saved = SqliteSavedRepository(ds);
    fakeAi = _FakeAiRepository();
    aiCtrl = MusnadAiController(fakeAi);
  });

  tearDown(() async {
    await db.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Widget wrapChat({String locale = 'ar'}) {
    return MultiProvider(
      key: ValueKey('chat_$locale'),
      providers: [
        Provider<HeritageRepository>.value(value: heritage),
        Provider<SearchRepository>.value(value: search),
        Provider<SavedRepository>.value(value: saved),
        Provider<MusnadAiRepository>.value(value: fakeAi),
        ChangeNotifierProvider(
          create: (_) => AppLocaleController(saved, initialLocale: locale),
        ),
        ChangeNotifierProvider(create: (_) => AppThemeController(saved)),
        ChangeNotifierProvider(create: (_) => SavedController(saved)),
        ChangeNotifierProvider.value(value: aiCtrl),
      ],
      child: MaterialApp(
        locale: Locale(locale),
        theme: MusnadTheme.build(locale),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const MusnadAiChatScreen(),
      ),
    );
  }

  testWidgets('Empty chat screen is clean and calm in AR RTL and EN LTR', (tester) async {
    await tester.pumpWidget(wrapChat(locale: 'ar'));
    await tester.pump();
    expect(find.text('اسأل عن تاريخ اليمن'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('اسأل عن تاريخ اليمن'))),
      TextDirection.rtl,
    );
    expect(find.textContaining('TF-IDF'), findsNothing);
    expect(find.textContaining('MobileNet'), findsNothing);

    await tester.pumpWidget(wrapChat(locale: 'en'));
    await tester.pump();
    expect(find.text("Ask about Yemen's heritage"), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text("Ask about Yemen's heritage"))),
      TextDirection.ltr,
    );
  });

  testWidgets('Chat shows clean answers, opens sources sheet, and handles insufficient/error states', (tester) async {
    await tester.pumpWidget(wrapChat(locale: 'ar'));
    await tester.pump();

    await aiCtrl.askQuestion('حدثني عن معبد بران', locale: 'ar');
    await tester.pump();
    expect(find.text('معبد برّان (عرش بلقيس)'), findsOneWidget);
    expect(find.text('المصادر (1)'), findsOneWidget);

    // Tap sources pill to reveal clean bottom sheet
    await tester.tap(find.text('المصادر (1)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('DASI Inscription Corpus'), findsOneWidget);
    Navigator.of(tester.element(find.text('DASI Inscription Corpus'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    fakeAi.returnInsufficient = true;
    await aiCtrl.askQuestion('عاصمة فرنسا', locale: 'ar');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.textContaining('لم أجد معلومات موثقة كافية'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('لم أجد معلومات موثقة كافية'), findsOneWidget);

    fakeAi.throwSearchError = true;
    await aiCtrl.askQuestion('سؤال اختبار خطأ', locale: 'ar');
    await tester.pump();
    await tester.scrollUntilVisible(
      find.textContaining('تعذّر معالجة السؤال'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('تعذّر معالجة السؤال'), findsOneWidget);
  });

  testWidgets('Inline image attach and visual result rendering work inside chat', (tester) async {
    final sampleBytes = File('assets/images/archive/barran-temple-01.webp').readAsBytesSync();
    await tester.pumpWidget(wrapChat(locale: 'ar'));
    await tester.pump();

    aiCtrl.selectImage(sampleBytes, 'barran-temple-01.webp');
    await tester.pump();

    fakeAi.returnImageInsufficient = true;
    await aiCtrl.runImageMatch(locale: 'ar', appendToChat: true);
    await tester.pump();
    expect(
      find.text('لم أجد صورة مشابهة بما يكفي في المجموعة المتاحة.'),
      findsOneWidget,
    );

    fakeAi.returnImageInsufficient = false;
    aiCtrl.selectImage(sampleBytes, 'barran-temple-01.webp');
    await aiCtrl.runImageMatch(locale: 'ar', appendToChat: true);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.text('أعمدة معبد برّان'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('أعمدة معبد برّان'), findsOneWidget);
    expect(find.textContaining('ليست تطابقاً مؤكداً'), findsOneWidget);
  });
}
