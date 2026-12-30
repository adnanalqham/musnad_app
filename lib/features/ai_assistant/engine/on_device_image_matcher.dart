import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_onnxruntime/flutter_onnxruntime.dart';
import '../../../domain/entities/ai_models.dart';
import 'classical_descriptor.dart';
import 'image_preprocessor.dart';
import 'source_retrieval.dart';
import 'tfidf_index.dart';

const String _kDisclaimerAr =
    'تنبيه علمي: التشابه البصري (Cosine Similarity) مؤشر تقني تجريبي للمقارنة '
    'الأولية فقط، ولا يثبت أن الصورتين تمثلان الموقع أو القطعة الأثرية نفسها، '
    'ولا يُعدّ توثيقاً أو مصادقة أثرية مؤكدة.';
const String _kDisclaimerEn =
    'Scientific notice: Visual Cosine Similarity is an experimental technical indicator '
    'for preliminary comparison only. It does NOT confirm that two images depict the same '
    'monument or artifact, and is NOT archaeological authentication.';

class ImageIndexBundle {
  const ImageIndexBundle({
    required this.catalog,
    required this.layout,
    required this.thresholds,
    required this.matrices,
  });

  final List<Map<String, dynamic>> catalog;
  final Map<String, ({int rows, int cols})> layout;
  final Map<String, ({double min, double strong})> thresholds;
  final Map<String, Float32List> matrices;

  factory ImageIndexBundle.fromBytes({
    required Uint8List binBytes,
    required Uint8List catalogJsonBytes,
    required Uint8List thresholdsJsonBytes,
  }) {
    final catalog = (jsonDecode(utf8.decode(catalogJsonBytes)) as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map<String, dynamic>))
        .toList();
    final meta = jsonDecode(utf8.decode(thresholdsJsonBytes)) as Map<String, dynamic>;

    final rawLayout = meta['layout'] as Map<String, dynamic>;
    final layout = <String, ({int rows, int cols})>{};
    final matrices = <String, Float32List>{};

    // Copy into owned little-endian Float32Lists safe across isolate boundaries.
    final bd = ByteData.sublistView(binBytes);
    rawLayout.forEach((method, specRaw) {
      final spec = specRaw as Map<String, dynamic>;
      final rows = (spec['rows'] as num).toInt();
      final cols = (spec['cols'] as num).toInt();
      final offset = (spec['byte_offset'] as num).toInt();
      final byteLen = (spec['byte_length'] as num).toInt();
      final count = byteLen ~/ 4;
      final mat = Float32List(count);
      for (var i = 0; i < count; i++) {
        mat[i] = bd.getFloat32(offset + i * 4, Endian.little);
      }
      layout[method] = (rows: rows, cols: cols);
      matrices[method] = mat;
    });

    final rawThresh = meta['thresholds'] as Map<String, dynamic>;
    final thresholds = <String, ({double min, double strong})>{};
    rawThresh.forEach((method, tRaw) {
      final t = tRaw as Map<String, dynamic>;
      thresholds[method] = (
        min: (t['min'] as num).toDouble(),
        strong: (t['strong'] as num).toDouble(),
      );
    });

    return ImageIndexBundle(
      catalog: catalog,
      layout: layout,
      thresholds: thresholds,
      matrices: matrices,
    );
  }
}

/// On-device visual matching engine backed by ONNX Runtime Mobile (MobileNetV2-12
/// FP32) and the pure-Dart Classical HSV+Sobel baseline.
///
/// Precomputed catalog vectors (`image_index.bin`) and the ONNX session are
/// loaded ONCE and reused across queries.
class OnDeviceImageMatcher {
  OnDeviceImageMatcher({
    required this.bundle,
    required this.textIndex,
    this.modelAssetPath = 'assets/ai/mobilenetv2-12-embed.onnx',
    this.intraOpNumThreads = 2,
  });

  final ImageIndexBundle bundle;
  final MusnadLocalIndex textIndex;
  final String modelAssetPath;
  final int intraOpNumThreads;

  OrtSession? _session;
  Future<OrtSession>? _sessionFuture;
  final OnnxRuntime _ort = OnnxRuntime();

  static const Set<String> supportedMethods = {
    'mobilenetv2_crop',
    'mobilenetv2_pad',
    'classical',
  };

  Future<OrtSession> _ensureSession() {
    final existing = _session;
    if (existing != null) return Future.value(existing);
    return _sessionFuture ??= _createSession();
  }

  Future<OrtSession> _createSession() async {
    try {
      final session = await _ort.createSessionFromAsset(
        modelAssetPath,
        options: OrtSessionOptions(
          intraOpNumThreads: intraOpNumThreads,
          useArena: true,
        ),
      );
      _session = session;
      return session;
    } catch (_) {
      _sessionFuture = null;
      rethrow;
    }
  }

  static Future<ImageIndexBundle> loadBundleFromAssets() async {
    final binData = await rootBundle.load('assets/ai/image_index.bin');
    final catData = await rootBundle.load('assets/ai/image_catalog.json');
    final thrData = await rootBundle.load('assets/ai/image_thresholds.json');
    final binBytes = binData.buffer.asUint8List(binData.offsetInBytes, binData.lengthInBytes);
    final catBytes = catData.buffer.asUint8List(catData.offsetInBytes, catData.lengthInBytes);
    final thrBytes = thrData.buffer.asUint8List(thrData.offsetInBytes, thrData.lengthInBytes);
    return Isolate.run(
      () => ImageIndexBundle.fromBytes(
        binBytes: binBytes,
        catalogJsonBytes: catBytes,
        thresholdsJsonBytes: thrBytes,
      ),
    );
  }

  Future<AiImageMatchResponse> matchImageBytes(
    Uint8List imageBytes, {
    String method = 'mobilenetv2_crop',
    int topK = 5,
    String lang = 'ar',
    double? minScore,
  }) async {
    if (!supportedMethods.contains(method)) {
      throw ArgumentError(
        "Unknown method '$method'. Choose from: mobilenetv2_crop, mobilenetv2_pad, classical.",
      );
    }

    late Float32List queryVec;
    if (method == 'classical') {
      final extracted = await Isolate.run(
        () => extractClassicalFromBytes(imageBytes),
      );
      queryVec = extracted.vector;
    } else {
      final mode = method == 'mobilenetv2_pad' ? 'aspect_pad' : 'center_crop';
      final pre = await Isolate.run(
        () => preprocessBytesForMobileNet(bytes: imageBytes, mode: mode),
      );
      final session = await _ensureSession();
      final inputName =
          session.inputNames.isNotEmpty ? session.inputNames.first : 'input';
      OrtValue? inputTensor;
      Map<String, OrtValue>? outputs;
      try {
        inputTensor = await OrtValue.fromList(pre.tensor, [1, 3, 224, 224]);
        outputs = await session.run({inputName: inputTensor});
        final outVal = outputs.values.first;
        final rawList = await outVal.asFlattenedList();
        final floats = List<double>.generate(
          rawList.length,
          (i) => (rawList[i] as num).toDouble(),
          growable: false,
        );
        queryVec = l2NormalizeFloat32(floats);
      } finally {
        if (outputs != null) {
          for (final v in outputs.values) {
            await v.dispose();
          }
        }
        await inputTensor?.dispose();
      }
    }

    return matchEmbeddingVector(
      queryVec,
      method: method,
      topK: topK,
      lang: lang,
      minScore: minScore,
    );
  }

  /// Ranks catalog plates via exact cosine similarity (dot product of L2-norm vectors)
  /// and enforces Phase 3 calibrated uncertainty thresholds.
  AiImageMatchResponse matchEmbeddingVector(
    Float32List queryVec, {
    required String method,
    int topK = 5,
    String lang = 'ar',
    double? minScore,
    Set<int>? excludeMediaIds,
  }) {
    final matrix = bundle.matrices[method];
    final dims = bundle.layout[method];
    final defaults = bundle.thresholds[method];
    if (matrix == null || dims == null || defaults == null) {
      throw ArgumentError("Missing image index for method '$method'.");
    }
    if (queryVec.length != dims.cols) {
      throw ArgumentError(
        'Embedding dimension mismatch: expected ${dims.cols}, got ${queryVec.length}.',
      );
    }

    final rows = dims.rows;
    final cols = dims.cols;
    final sims = Float64List(rows);
    for (var r = 0; r < rows; r++) {
      final base = r * cols;
      var dot = 0.0;
      for (var c = 0; c < cols; c++) {
        dot += matrix[base + c] * queryVec[c];
      }
      sims[r] = dot;
    }

    final order = List<int>.generate(rows, (i) => i)
      ..sort((a, b) => sims[b].compareTo(sims[a]));
    final threshold = minScore ?? defaults.min;
    final strongThreshold = defaults.strong;
    final effLang = lang == 'en' ? 'en' : 'ar';
    final limit = topK.clamp(1, 10);

    final matches = <AiImageMatchItem>[];
    var topScore = double.negativeInfinity;

    for (final idx in order) {
      final entry = bundle.catalog[idx];
      final mediaId = (entry['media_id'] as num).toInt();
      if (excludeMediaIds != null && excludeMediaIds.contains(mediaId)) continue;
      final score = sims[idx];
      if (topScore == double.negativeInfinity) topScore = score;
      if (score < threshold) break;

      final ctx = _resolveLinkedContext(entry);
      final caption = entry['caption_$effLang']?.toString() ?? '';
      matches.add(AiImageMatchItem(
        mediaId: mediaId,
        docId: entry['doc_id'].toString(),
        filename: entry['filename'].toString(),
        assetPath: entry['asset_path'].toString(),
        thumbAssetPath: entry['thumb_asset_path'].toString(),
        titleAr: entry['title_ar']?.toString() ?? '',
        titleEn: entry['title_en']?.toString() ?? '',
        caption: caption,
        similarityScore: _round4(score),
        similarityBand: score >= strongThreshold
            ? 'high_similarity_candidate'
            : 'low_similarity_candidate',
        linkedEntities: ctx.linkedEntities,
        citations: ctx.citations,
        creator: entry['creator']?.toString(),
        institution: entry['source_institution']?.toString(),
        licenseName: entry['license_name']?.toString(),
      ));
      if (matches.length >= limit) break;
    }

    if (topScore == double.negativeInfinity) topScore = 0.0;

    final String status;
    final String msgAr;
    final String msgEn;
    if (matches.isEmpty) {
      status = 'insufficient_evidence';
      msgAr =
          'درجة التشابه البصري غير كافية لإرجاع أي تطابق محتمل من أرشيف مُسند. '
          'قد لا تكون الصورة ممثلةً لعنصر موجود في الأرشيف الحالي أو قد تختلف ظروف التصوير كثيراً.';
      msgEn =
          'Visual similarity is insufficient to return a reliable candidate from the MUSNAD archive. '
          'The image may not correspond to any cataloged plate or may differ significantly in lighting or framing.';
    } else if (topScore >= strongThreshold) {
      status = 'high_similarity_candidate';
      msgAr =
          'تم العثور على صور ذات تشابه بصري مرتفع نسبياً في أرشيف مُسند '
          '(مرشحات محتملة فقط للمراجعة البشرية وليست تطابقاً مؤكداً).';
      msgEn =
          'Candidates with relatively high visual similarity were found in the MUSNAD archive '
          '(preliminary candidates for human review only, not confirmed identification).';
    } else {
      status = 'low_similarity_candidate';
      msgAr =
          'تم العثور على مرشحات بتشابه بصري منخفض/متوسط فقط؛ '
          'لا تكفي هذه النتيجة للترجيح التاريخي وتحتاج تحققاً بشرياً مباشراً.';
      msgEn =
          'Only low/moderate visual similarity candidates were found; '
          'this is insufficient for historical attribution and requires human verification.';
    }

    return AiImageMatchResponse(
      method: method,
      matchStatus: status,
      hasSufficientEvidence: matches.isNotEmpty,
      topSimilarity: _round4(topScore),
      thresholdUsed: _round4(threshold),
      disclaimerAr: _kDisclaimerAr,
      disclaimerEn: _kDisclaimerEn,
      messageAr: msgAr,
      messageEn: msgEn,
      matches: matches,
    );
  }

  ({
    List<AiImageLinkedEntity> linkedEntities,
    List<AiCitation> citations,
  }) _resolveLinkedContext(Map<String, dynamic> mediaEntry) {
    final linked = <AiImageLinkedEntity>[];
    final citations = <AiCitation>[];
    final seenSrc = <int>{};

    final links = (mediaEntry['linked_entities'] as List?)
            ?.whereType<Map<String, dynamic>>() ??
        const <Map<String, dynamic>>[];

    for (final link in links) {
      final key = '${link['entity_type']}:${link['entity_id']}';
      final doc = textIndex.documentsById[key];
      if (doc == null) continue;
      linked.add(AiImageLinkedEntity(
        docId: key,
        entityType: doc['entity_type'].toString(),
        entityId: (doc['entity_id'] as num).toInt(),
        titleAr: doc['title_ar']?.toString() ?? '',
        titleEn: doc['title_en']?.toString() ?? '',
        summaryAr: doc['summary_ar']?.toString() ?? '',
        summaryEn: doc['summary_en']?.toString() ?? '',
        role: link['role']?.toString(),
      ));
      final src = retrieveSources(doc, textIndex);
      for (final cit in src.citations) {
        if (seenSrc.add(cit.sourceId)) {
          citations.add(AiCitation(
            sourceId: cit.sourceId,
            title: cit.title,
            authorOrInstitution: cit.authorOrInstitution,
            year: cit.year,
            sourceType: cit.sourceType,
            url: cit.url,
            locator: cit.locator,
            noteAr: cit.noteAr,
            noteEn: cit.noteEn,
            inheritedFrom: cit.inheritedFrom,
            inheritedFromTitleAr: cit.inheritedFromTitleAr,
            inheritedFromTitleEn: cit.inheritedFromTitleEn,
            linkedVia: key,
          ));
        }
      }
    }

    return (
      linkedEntities: linked,
      citations: citations.take(6).toList(),
    );
  }

  static double _round4(double v) => (v * 10000).roundToDouble() / 10000.0;

  Future<void> close() async {
    final s = _session;
    _session = null;
    _sessionFuture = null;
    if (s != null) {
      await s.close();
    }
  }
}
