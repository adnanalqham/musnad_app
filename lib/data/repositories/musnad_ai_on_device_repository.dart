import 'dart:typed_data';
import '../../core/config/musnad_ai_config.dart';
import '../../domain/entities/ai_models.dart';
import '../../domain/repositories/musnad_ai_repository.dart';
import '../../features/ai_assistant/engine/musnad_local_ai_engine.dart';

/// 100% On-Device implementation of [MusnadAiRepository].
/// Backed exclusively by [MusnadLocalAiEngine] (pure-Dart TF-IDF + Cosine IR,
/// relationship graph recommendations, source provenance lookup, and ONNX
/// Runtime Mobile MobileNetV2-12 FP32 + Classical HSV+Sobel visual matching).
///
/// Zero HTTP calls, zero Python/FastAPI server, zero generative LLM claims.
class MusnadAiOnDeviceRepository implements MusnadAiRepository {
  MusnadAiOnDeviceRepository({MusnadLocalAiEngine? engine})
      : _engine = engine ?? MusnadLocalAiEngine.instance;

  final MusnadLocalAiEngine _engine;

  @override
  Future<AiHealthStatus> checkHealth() async {
    await _engine.ensureTextIndex();
    return _engine.healthStatus;
  }

  @override
  Future<AiSearchResponse> search(
    String query, {
    String lang = 'auto',
    int topK = 5,
    List<String>? entityTypes,
  }) {
    return _engine.search(
      query,
      lang: lang,
      topK: topK,
      entityTypes: entityTypes,
    );
  }

  @override
  Future<AiRecommendationResponse> recommend({
    String? docId,
    String? topic,
    String lang = 'ar',
    int topK = 6,
    bool includeArtifacts = true,
  }) {
    return _engine.recommend(
      docId: docId,
      topic: topic,
      lang: lang,
      topK: topK,
      includeArtifacts: includeArtifacts,
    );
  }

  @override
  Future<AiDocumentDetail?> getDocument(String docId) {
    return _engine.getDocument(docId);
  }

  @override
  Future<AiImageMatchResponse> matchImage(
    Uint8List imageBytes,
    String filename, {
    String method = MusnadAiConfig.methodCrop,
    int topK = 5,
    String lang = 'ar',
  }) {
    return _engine.matchImage(
      imageBytes,
      method: method,
      topK: topK,
      lang: lang,
    );
  }
}
