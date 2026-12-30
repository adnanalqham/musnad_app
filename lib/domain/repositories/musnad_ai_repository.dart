import 'dart:typed_data';
import '../entities/ai_models.dart';

/// Clean contract separating MUSNAD AI UI from the local on-device engine.
abstract interface class MusnadAiRepository {
  Future<AiHealthStatus> checkHealth();

  Future<AiSearchResponse> search(
    String query, {
    String lang = 'auto',
    int topK = 5,
    List<String>? entityTypes,
  });

  Future<AiRecommendationResponse> recommend({
    String? docId,
    String? topic,
    String lang = 'ar',
    int topK = 6,
    bool includeArtifacts = true,
  });

  Future<AiDocumentDetail?> getDocument(String docId);

  Future<AiImageMatchResponse> matchImage(
    Uint8List imageBytes,
    String filename, {
    String method = 'mobilenetv2_crop',
    int topK = 5,
    String lang = 'ar',
  });
}
