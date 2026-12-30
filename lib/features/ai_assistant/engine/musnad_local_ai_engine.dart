import 'dart:io';
import 'dart:isolate';
import 'package:flutter/services.dart';
import '../../../domain/entities/ai_models.dart';
import 'on_device_image_matcher.dart';
import 'recommendation_engine.dart';
import 'similarity_search_engine.dart';
import 'source_retrieval.dart';
import 'tfidf_index.dart';

/// Unified singleton facade for 100% On-Device MUSNAD AI.
/// - Text index (`tfidf_index.json.gz`, `corpus_documents.json.gz`, `relationship_graph.json`)
///   is decoded ONCE in a background Isolate and cached in memory.
/// - Visual index (`image_index.bin`) and ONNX MobileNetV2-12 FP32 session are loaded lazily ONCE.
/// - Zero network calls, zero Python/FastAPI server, zero generative LLM claims.
class MusnadLocalAiEngine {
  MusnadLocalAiEngine._();

  static final MusnadLocalAiEngine instance = MusnadLocalAiEngine._();

  MusnadLocalIndex? _textIndex;
  Future<MusnadLocalIndex>? _textIndexFuture;
  LocalSimilaritySearchEngine? _searchEngine;
  LocalRecommendationEngine? _recEngine;

  OnDeviceImageMatcher? _imageMatcher;
  Future<OnDeviceImageMatcher>? _imageMatcherFuture;

  Future<MusnadLocalIndex> ensureTextIndex() {
    final cached = _textIndex;
    if (cached != null) return Future.value(cached);
    return _textIndexFuture ??= _loadTextIndex();
  }

  Future<MusnadLocalIndex> _loadTextIndex() async {
    try {
      final tfidfAsset = await rootBundle.load('assets/ai/tfidf_index.json.gz');
      final corpusAsset = await rootBundle.load('assets/ai/corpus_documents.json.gz');
      final graphAsset = await rootBundle.load('assets/ai/relationship_graph.json');

      final tfidfGz = tfidfAsset.buffer.asUint8List(
        tfidfAsset.offsetInBytes,
        tfidfAsset.lengthInBytes,
      );
      final corpusGz = corpusAsset.buffer.asUint8List(
        corpusAsset.offsetInBytes,
        corpusAsset.lengthInBytes,
      );
      final graphBytes = graphAsset.buffer.asUint8List(
        graphAsset.offsetInBytes,
        graphAsset.lengthInBytes,
      );

      final index = await Isolate.run(() {
        return MusnadLocalIndex.fromRawJson(
          tfidfJsonBytes: gzip.decode(tfidfGz),
          corpusJsonBytes: gzip.decode(corpusGz),
          graphJsonBytes: graphBytes,
        );
      });
      _textIndex = index;
      _searchEngine = LocalSimilaritySearchEngine(index);
      _recEngine = LocalRecommendationEngine(index);
      return index;
    } catch (_) {
      _textIndexFuture = null;
      rethrow;
    }
  }

  Future<OnDeviceImageMatcher> ensureImageMatcher() {
    final cached = _imageMatcher;
    if (cached != null) return Future.value(cached);
    return _imageMatcherFuture ??= _loadImageMatcher();
  }

  Future<OnDeviceImageMatcher> _loadImageMatcher() async {
    try {
      final textIndex = await ensureTextIndex();
      final bundle = await OnDeviceImageMatcher.loadBundleFromAssets();
      final matcher = OnDeviceImageMatcher(
        bundle: bundle,
        textIndex: textIndex,
      );
      _imageMatcher = matcher;
      return matcher;
    } catch (_) {
      _imageMatcherFuture = null;
      rethrow;
    }
  }

  Future<AiSearchResponse> search(
    String query, {
    String lang = 'auto',
    int topK = 5,
    List<String>? entityTypes,
  }) async {
    await ensureTextIndex();
    final engine = _searchEngine!;
    // Run synchronously on the cached sparse matrices (sub-5 ms for 67 docs).
    return engine.search(
      query,
      lang: lang,
      topK: topK,
      entityTypes: entityTypes,
    );
  }

  Future<AiRecommendationResponse> recommend({
    String? docId,
    String? topic,
    String lang = 'ar',
    int topK = 6,
    bool includeArtifacts = true,
  }) async {
    await ensureTextIndex();
    return _recEngine!.recommend(
      docId: docId,
      topic: topic,
      lang: lang,
      topK: topK,
      includeArtifacts: includeArtifacts,
    );
  }

  Future<AiDocumentDetail?> getDocument(String docId) async {
    final idx = await ensureTextIndex();
    return buildLocalDocumentDetail(docId, idx);
  }

  Future<AiImageMatchResponse> matchImage(
    Uint8List imageBytes, {
    String method = 'mobilenetv2_crop',
    int topK = 5,
    String lang = 'ar',
  }) async {
    final matcher = await ensureImageMatcher();
    return matcher.matchImageBytes(
      imageBytes,
      method: method,
      topK: topK,
      lang: lang,
    );
  }

  AiHealthStatus get healthStatus => const AiHealthStatus(
        status: 'on_device_ready',
        version: 'on-device-1.0',
        retrievalReady: true,
        recommendationReady: true,
        imageMatchingReady: true,
        generativeLlm: false,
      );

  Future<void> dispose() async {
    await _imageMatcher?.close();
    _imageMatcher = null;
    _imageMatcherFuture = null;
  }
}
