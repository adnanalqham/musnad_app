import 'package:flutter/foundation.dart';
import '../../../core/config/musnad_ai_config.dart';
import '../../../domain/entities/ai_models.dart';
import '../../../domain/repositories/musnad_ai_repository.dart';
import '../engine/image_preprocessor.dart';

/// Ephemeral UI controller for 100% On-Device MUSNAD AI.
/// Keeps chat messages and attached image bytes strictly IN MEMORY during the
/// active session (zero persistence of user images/chats, zero network calls).
class MusnadAiController extends ChangeNotifier {
  MusnadAiController(this._repo);

  final MusnadAiRepository _repo;

  bool _isReady = false;
  bool _isInitializing = false;
  AiHealthStatus? _healthStatus;
  String? _initError;

  final List<AiChatMessage> _messages = [];
  bool _isSending = false;

  // Visual search state (in memory only!)
  Uint8List? _selectedImageBytes;
  String? _selectedImageName;
  String _selectedImageMethod = MusnadAiConfig.methodCrop;
  bool _isMatchingImage = false;
  AiImageMatchResponse? _imageMatchResponse;
  String? _imageMatchError;

  // Recommendation state
  bool _isLoadingRecommendations = false;
  AiRecommendationResponse? _recommendationResponse;
  String? _recommendationError;

  int _seq = 0;

  bool get isReady => _isReady;
  bool get isInitializing => _isInitializing;
  AiHealthStatus? get healthStatus => _healthStatus;
  String? get initError => _initError;

  List<AiChatMessage> get messages => List.unmodifiable(_messages);
  bool get isSending => _isSending;

  Uint8List? get selectedImageBytes => _selectedImageBytes;
  String? get selectedImageName => _selectedImageName;
  String get selectedImageMethod => _selectedImageMethod;
  bool get isMatchingImage => _isMatchingImage;
  AiImageMatchResponse? get imageMatchResponse => _imageMatchResponse;
  String? get imageMatchError => _imageMatchError;

  bool get isLoadingRecommendations => _isLoadingRecommendations;
  AiRecommendationResponse? get recommendationResponse => _recommendationResponse;
  String? get recommendationError => _recommendationError;

  String _nextId(String prefix) => '${prefix}_${++_seq}';

  Future<void> initialize() async {
    if (_isReady || _isInitializing) return;
    _isInitializing = true;
    _initError = null;
    notifyListeners();
    try {
      _healthStatus = await _repo.checkHealth();
      _isReady = true;
    } catch (e) {
      _initError = e.toString();
      _isReady = false;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> askQuestion(String rawQuery, {required String locale}) async {
    final query = rawQuery.trim();
    if (query.isEmpty || _isSending) return;

    final now = DateTime.now();
    _messages.add(AiChatMessage(
      id: _nextId('u'),
      role: AiMessageRole.user,
      kind: AiMessageKind.text,
      text: query,
      timestamp: now,
    ));

    final loadingId = _nextId('l');
    _messages.add(AiChatMessage(
      id: loadingId,
      role: AiMessageRole.assistant,
      kind: AiMessageKind.loading,
      text: '',
      timestamp: now,
    ));
    _isSending = true;
    notifyListeners();

    try {
      final resp = await _repo.search(
        query,
        lang: 'auto',
        topK: 5,
      );
      _messages.removeWhere((m) => m.id == loadingId);
      _isReady = true;

      if (!resp.hasSufficientEvidence || resp.results.isEmpty) {
        _messages.add(AiChatMessage(
          id: _nextId('a'),
          role: AiMessageRole.assistant,
          kind: AiMessageKind.insufficientEvidence,
          text: resp.localizedMessage(locale) ??
              (locale == 'en'
                  ? 'Insufficient documented evidence found for this question.'
                  : 'لم تتوفر أدلة موثقة كافية للإجابة عن هذا السؤال.'),
          timestamp: DateTime.now(),
          followUps: _defaultFollowUps(locale),
        ));
      } else {
        final topHit = resp.results.first;
        final mergedCitations = <AiCitation>[];
        final seenSources = <int>{};
        for (final h in resp.results) {
          for (final c in h.citations) {
            if (seenSources.add(c.sourceId)) mergedCitations.add(c);
          }
        }
        _messages.add(AiChatMessage(
          id: _nextId('a'),
          role: AiMessageRole.assistant,
          kind: AiMessageKind.retrievalResult,
          text: topHit.snippet.isNotEmpty
              ? topHit.snippet
              : (resp.localizedMessage(locale) ?? ''),
          timestamp: DateTime.now(),
          hits: resp.results,
          citations: mergedCitations,
          followUps: _followUpsFor(topHit, locale),
        ));
      }
    } catch (e) {
      _messages.removeWhere((m) => m.id == loadingId);
      _messages.add(AiChatMessage(
        id: _nextId('e'),
        role: AiMessageRole.assistant,
        kind: AiMessageKind.error,
        text: locale == 'en'
            ? 'Could not process the question right now.'
            : 'تعذّر معالجة السؤال حالياً.',
        errorDetail: e.toString(),
        timestamp: DateTime.now(),
      ));
    } finally {
      _isSending = false;
      notifyListeners();
    }
  }

  void selectImage(Uint8List bytes, String filename) {
    _selectedImageBytes = bytes;
    _selectedImageName = filename;
    _imageMatchResponse = null;
    _imageMatchError = null;
    notifyListeners();
  }

  void clearSelectedImage() {
    _selectedImageBytes = null;
    _selectedImageName = null;
    _imageMatchResponse = null;
    _imageMatchError = null;
    notifyListeners();
  }

  void setImageMethod(String method) {
    if (method == _selectedImageMethod) return;
    _selectedImageMethod = method;
    _imageMatchResponse = null;
    _imageMatchError = null;
    notifyListeners();
  }

  Future<void> runImageMatch({required String locale, bool appendToChat = false}) async {
    final bytes = _selectedImageBytes;
    final name = _selectedImageName ?? 'query.jpg';
    if (bytes == null || _isMatchingImage) return;

    _isMatchingImage = true;
    _imageMatchError = null;
    _imageMatchResponse = null;
    notifyListeners();

    if (appendToChat) {
      _messages.add(AiChatMessage(
        id: _nextId('ui'),
        role: AiMessageRole.user,
        kind: AiMessageKind.imageQuery,
        text: locale == 'en'
            ? 'Find visually similar records in the archive'
            : 'البحث عن عناصر مشابهة بصرياً في الأرشيف',
        imageBytes: bytes,
        imageName: name,
        timestamp: DateTime.now(),
      ));
    }

    try {
      final resp = await _repo.matchImage(
        bytes,
        name,
        method: _selectedImageMethod,
        topK: 5,
        lang: locale,
      );
      _imageMatchResponse = resp;
      if (appendToChat) {
        _messages.add(AiChatMessage(
          id: _nextId('ai'),
          role: AiMessageRole.assistant,
          kind: AiMessageKind.imageResult,
          text: resp.localizedMessage(locale),
          imageResponse: resp,
          timestamp: DateTime.now(),
        ));
      }
    } on InvalidImageInputException catch (e) {
      final msg = locale == 'en' ? e.messageEn : e.messageAr;
      _imageMatchError = msg;
      if (appendToChat) {
        _messages.add(AiChatMessage(
          id: _nextId('e'),
          role: AiMessageRole.assistant,
          kind: AiMessageKind.error,
          text: msg,
          timestamp: DateTime.now(),
        ));
      }
    } catch (e) {
      final msg = locale == 'en'
          ? 'Could not analyze this image right now.'
          : 'تعذّر تحليل هذه الصورة حالياً.';
      _imageMatchError = msg;
      if (appendToChat) {
        _messages.add(AiChatMessage(
          id: _nextId('e'),
          role: AiMessageRole.assistant,
          kind: AiMessageKind.error,
          text: msg,
          timestamp: DateTime.now(),
        ));
      }
    } finally {
      _isMatchingImage = false;
      notifyListeners();
    }
  }

  Future<AiDocumentDetail?> fetchDocumentDetail(String docId) {
    return _repo.getDocument(docId);
  }

  Future<void> loadRecommendations({
    String? docId,
    String? topic,
    required String locale,
  }) async {
    _isLoadingRecommendations = true;
    _recommendationError = null;
    notifyListeners();
    try {
      final resp = await _repo.recommend(
        docId: docId,
        topic: topic,
        lang: locale,
        topK: 8,
        includeArtifacts: true,
      );
      _recommendationResponse = resp;
    } catch (e) {
      _recommendationError = e.toString();
      _recommendationResponse = null;
    } finally {
      _isLoadingRecommendations = false;
      notifyListeners();
    }
  }

  void clearChat() {
    _messages.clear();
    notifyListeners();
  }

  List<String> _defaultFollowUps(String locale) => locale == 'en'
      ? const [
          'Tell me about Barran Temple in Marib',
          'What is the Kingdom of Saba?',
          'FITZ-SAB-01',
        ]
      : const [
          'حدثني عن معبد برّان',
          'ما هي مملكة سبأ؟',
          'ما دلالة النقوش المسندية؟',
        ];

  List<String> _followUpsFor(AiSearchHit top, String locale) {
    if (locale == 'en') {
      return switch (top.entityType) {
        'site' => [
            'Which civilization built ${top.titleEn}?',
            'Related Musnad inscriptions',
          ],
        'civilization' => [
            'Archaeological sites of ${top.titleEn}',
            'Difference between Saba and Himyar',
          ],
        _ => _defaultFollowUps(locale),
      };
    }
    return switch (top.entityType) {
      'site' => [
          'ما الحضارة المرتبطة بـ ${top.titleAr}؟',
          'ما أبرز النقوش المسندية المرتبطة؟',
        ],
      'civilization' => [
          'ما المواقع الأثرية المرتبطة بـ ${top.titleAr}؟',
          'ما الفرق بين سبأ وحِمير؟',
        ],
      _ => _defaultFollowUps(locale),
    };
  }
}
