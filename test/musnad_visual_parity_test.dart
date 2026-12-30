import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:musnad_app/features/ai_assistant/engine/classical_descriptor.dart';
import 'package:musnad_app/features/ai_assistant/engine/image_preprocessor.dart';
import 'package:musnad_app/features/ai_assistant/engine/on_device_image_matcher.dart';
import 'package:musnad_app/features/ai_assistant/engine/tfidf_index.dart';

void main() {
  late MusnadLocalIndex textIndex;
  late ImageIndexBundle bundle;
  late OnDeviceImageMatcher matcher;

  setUpAll(() {
    textIndex = MusnadLocalIndex.fromRawJson(
      tfidfJsonBytes: gzip.decode(File('assets/ai/tfidf_index.json.gz').readAsBytesSync()),
      corpusJsonBytes: gzip.decode(File('assets/ai/corpus_documents.json.gz').readAsBytesSync()),
      graphJsonBytes: File('assets/ai/relationship_graph.json').readAsBytesSync(),
    );
    bundle = ImageIndexBundle.fromBytes(
      binBytes: File('assets/ai/image_index.bin').readAsBytesSync(),
      catalogJsonBytes: File('assets/ai/image_catalog.json').readAsBytesSync(),
      thresholdsJsonBytes: File('assets/ai/image_thresholds.json').readAsBytesSync(),
    );
    matcher = OnDeviceImageMatcher(bundle: bundle, textIndex: textIndex);
  });

  test('image_index.bin layout and thresholds match Phase 3 metadata', () {
    expect(bundle.catalog.length, 26);
    expect(bundle.layout['mobilenetv2_crop'], (rows: 26, cols: 1280));
    expect(bundle.layout['mobilenetv2_pad'], (rows: 26, cols: 1280));
    expect(bundle.layout['classical'], (rows: 26, cols: 384));
    expect(bundle.thresholds['mobilenetv2_crop']!.min, closeTo(0.56, 1e-6));
    expect(bundle.thresholds['mobilenetv2_crop']!.strong, closeTo(0.70, 1e-6));
    expect(bundle.thresholds['mobilenetv2_pad']!.min, closeTo(0.63, 1e-6));
    expect(bundle.thresholds['classical']!.min, closeTo(0.76, 1e-6));
  });

  test('image validator rejects empty, oversize, corrupt, and unsupported bytes', () {
    expect(
      () => decodeValidatedImage(Uint8List(0)),
      throwsA(isA<InvalidImageInputException>()),
    );
    expect(
      () => decodeValidatedImage(Uint8List(kMaxImageBytes + 1)),
      throwsA(isA<InvalidImageInputException>()),
    );
    expect(
      () => decodeValidatedImage(Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8])),
      throwsA(isA<InvalidImageInputException>()),
    );
    final svgBytes = Uint8List.fromList('<svg xmlns="http://www.w3.org/2000/svg"></svg>'.codeUnits);
    expect(
      () => decodeValidatedImage(svgBytes),
      throwsA(isA<InvalidImageInputException>()),
    );
  });

  test('Dart classical 384-D descriptor matches archive images and rejects OOD logo', () {
    final samples = <String, int>{
      'assets/images/archive/barran-temple-01.webp': 1,
      'assets/images/archive/barran-temple-03.webp': 3,
      'assets/images/archive/fitzwilliam-sabaean-stone.webp': 4,
      'assets/images/archive/met-bronze-bull-standing.webp': 10,
    };

    for (final entry in samples.entries) {
      final bytes = File(entry.key).readAsBytesSync();
      final res = extractClassicalFromBytes(bytes);
      expect(res.vector.length, 384);
      final match = matcher.matchEmbeddingVector(
        res.vector,
        method: 'classical',
        topK: 3,
        lang: 'ar',
      );
      // Dump summary for inspection
      // ignore: avoid_print
      print(
        'CLASSICAL ${entry.key}: status=${match.matchStatus} '
        'top=${match.matches.isNotEmpty ? match.matches.first.filename : "none"} '
        'score=${match.topSimilarity}',
      );
      expect(match.hasSufficientEvidence, isTrue);
      expect(match.isConfirmedIdentification, isFalse);
      expect(match.topSimilarity, greaterThan(0.95));
      expect(match.matches.first.assetPath, entry.key);
    }

    final logoBytes = File('assets/images/brand/logo.png').readAsBytesSync();
    final logoVec = extractClassicalFromBytes(logoBytes).vector;
    final logoMatch = matcher.matchEmbeddingVector(
      logoVec,
      method: 'classical',
      topK: 3,
      lang: 'ar',
    );
    // ignore: avoid_print
    print(
      'CLASSICAL logo.png (OOD): status=${logoMatch.matchStatus} '
      'top=${logoMatch.topSimilarity}',
    );
    expect(logoMatch.hasSufficientEvidence, isFalse);
    expect(logoMatch.matchStatus, 'insufficient_evidence');
  });

  test('Dart MobileNetV2 preprocessor produces finite NCHW [1,3,224,224] tensors and dumps for ORT parity', () {
    final dumpDir = Platform.environment['MUSNAD_PARITY_DUMP_DIR'];
    final testImages = [
      'assets/images/archive/barran-temple-01.webp',
      'assets/images/archive/barran-temple-03.webp',
      'assets/images/archive/fitzwilliam-sabaean-stone.webp',
      'assets/images/archive/met-bronze-bull-standing.webp',
      'assets/images/brand/logo.png',
    ];

    for (final path in testImages) {
      final bytes = File(path).readAsBytesSync();
      final crop = preprocessBytesForMobileNet(bytes: bytes, mode: 'center_crop');
      final pad = preprocessBytesForMobileNet(bytes: bytes, mode: 'aspect_pad');
      final cls = extractClassicalFromBytes(bytes);

      expect(crop.tensor.length, 3 * 224 * 224);
      expect(pad.tensor.length, 3 * 224 * 224);
      expect(crop.tensor.every((v) => v.isFinite), isTrue);
      expect(pad.tensor.every((v) => v.isFinite), isTrue);

      if (dumpDir != null && dumpDir.isNotEmpty) {
        final dir = Directory(dumpDir)..createSync(recursive: true);
        final stem = path.split('/').last.replaceAll('.', '_');
        File('${dir.path}/${stem}_crop.f32').writeAsBytesSync(crop.tensor.buffer.asUint8List());
        File('${dir.path}/${stem}_pad.f32').writeAsBytesSync(pad.tensor.buffer.asUint8List());
        File('${dir.path}/${stem}_classical.f32').writeAsBytesSync(cls.vector.buffer.asUint8List());
      }
    }

    // Verify self-match + provenance resolution using precomputed matrix row 0
    final row0 = Float32List.fromList(
      bundle.matrices['mobilenetv2_crop']!.sublist(0, 1280),
    );
    final res = matcher.matchEmbeddingVector(
      row0,
      method: 'mobilenetv2_crop',
      topK: 3,
      lang: 'ar',
    );
    expect(res.isConfirmedIdentification, isFalse);
    expect(res.hasSufficientEvidence, isTrue);
    expect(res.matchStatus, 'high_similarity_candidate');
    expect(res.matches.first.mediaId, 1);
    expect(res.matches.first.similarityScore, closeTo(1.0, 0.001));
    expect(res.matches.first.linkedEntities, isNotEmpty);
    expect(res.matches.first.citations, isNotEmpty);
  });
}
