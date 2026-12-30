import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:musnad_app/features/ai_assistant/engine/recommendation_engine.dart';
import 'package:musnad_app/features/ai_assistant/engine/similarity_search_engine.dart';
import 'package:musnad_app/features/ai_assistant/engine/source_retrieval.dart';
import 'package:musnad_app/features/ai_assistant/engine/tfidf_index.dart';

void main() {
  late MusnadLocalIndex index;
  late LocalSimilaritySearchEngine searchEngine;
  late LocalRecommendationEngine recEngine;
  late Map<String, dynamic> evalDataset;
  late Map<String, dynamic> pyResults;

  setUpAll(() {
    final tfidfGz = File('assets/ai/tfidf_index.json.gz').readAsBytesSync();
    final corpusGz = File('assets/ai/corpus_documents.json.gz').readAsBytesSync();
    final graphBytes = File('assets/ai/relationship_graph.json').readAsBytesSync();

    index = MusnadLocalIndex.fromRawJson(
      tfidfJsonBytes: gzip.decode(tfidfGz),
      corpusJsonBytes: gzip.decode(corpusGz),
      graphJsonBytes: graphBytes,
    );
    searchEngine = LocalSimilaritySearchEngine(index);
    recEngine = LocalRecommendationEngine(index);

    evalDataset = jsonDecode(
      File('musnad_ai_engine/tests/evaluation_dataset.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    pyResults = jsonDecode(
      File('musnad_ai_engine/data/phase2_evaluation_results.json').readAsStringSync(),
    ) as Map<String, dynamic>;
  });

  test('Dart TF-IDF index matches exported corpus counts', () {
    expect(index.docs.length, 67);
    expect(index.documentsById.length, 67);
    expect(index.arWord.nFeatures, 6366);
    expect(index.arCharWb.nFeatures, 14893);
    expect(index.enWord.nFeatures, 5086);
    expect(index.enCharWb.nFeatures, 12954);
  });

  test('Dart retrieval matches Python Phase 2 oracle across all 21 queries', () {
    final pyHybrid = pyResults['production_hybrid'] as Map<String, dynamic>;
    final pyPerQuery = (pyHybrid['per_query'] as List).cast<Map<String, dynamic>>();
    final pyById = {for (final row in pyPerQuery) row['id'].toString(): row};
    final queries = (evalDataset['retrieval_queries'] as List).cast<Map<String, dynamic>>();

    var sumP1 = 0.0;
    var sumP3 = 0.0;
    var sumP5 = 0.0;
    var sumR3 = 0.0;
    var sumR5 = 0.0;
    var sumRR = 0.0;
    var mismatches = <String>[];

    for (final q in queries) {
      final id = q['id'].toString();
      final queryText = q['query'].toString();
      final lang = q['lang'].toString();
      final relevant = (q['relevant_doc_ids'] as List).map((e) => e.toString()).toSet();
      final pyRow = pyById[id]!;
      final pyTop5 = (pyRow['top_5_doc_ids'] as List).map((e) => e.toString()).toList();
      final pyTopScore = (pyRow['top_score'] as num).toDouble();

      // evaluate_phase2.py passes min_score=0.01 for top-5 ranking metrics
      final res = searchEngine.search(queryText, lang: lang, topK: 5, minScore: 0.01);
      final dartTop5 = res.results.map((r) => r.docId).toList();
      final dartTopScore = res.topScore;

      final scoreDiff = (dartTopScore - pyTopScore).abs();
      final top5Match = dartTop5.join(',') == pyTop5.join(',');
      if (!top5Match || scoreDiff > 0.002) {
        mismatches.add(
          '$id | score diff=$scoreDiff (dart=$dartTopScore py=$pyTopScore) | '
          'dart=$dartTop5 | py=$pyTop5',
        );
      }

      double hitCount(int k) =>
          dartTop5.take(k).where(relevant.contains).length.toDouble();
      sumP1 += hitCount(1) / 1.0;
      sumP3 += hitCount(3) / 3.0;
      sumP5 += hitCount(5) / 5.0;
      sumR3 += hitCount(3) / relevant.length;
      sumR5 += hitCount(5) / relevant.length;
      var rr = 0.0;
      for (var i = 0; i < dartTop5.length; i++) {
        if (relevant.contains(dartTop5[i])) {
          rr = 1.0 / (i + 1);
          break;
        }
      }
      sumRR += rr;
    }

    final n = queries.length.toDouble();
    final dartP1 = sumP1 / n;
    final dartP3 = sumP3 / n;
    final dartP5 = sumP5 / n;
    final dartR3 = sumR3 / n;
    final dartR5 = sumR5 / n;
    final dartMRR = sumRR / n;

    // ignore: avoid_print
    print(
      'DART IR: P@1=${dartP1.toStringAsFixed(4)} '
      'P@3=${dartP3.toStringAsFixed(4)} P@5=${dartP5.toStringAsFixed(4)} '
      'R@3=${dartR3.toStringAsFixed(4)} R@5=${dartR5.toStringAsFixed(4)} '
      'MRR=${dartMRR.toStringAsFixed(4)}',
    );
    if (mismatches.isNotEmpty) {
      // ignore: avoid_print
      print('MISMATCHES (${mismatches.length}):\n${mismatches.join('\n')}');
    }

    expect(mismatches, isEmpty, reason: mismatches.join('\n'));
    expect((dartP1 - (pyHybrid['precision_at_1'] as num).toDouble()).abs(), lessThan(0.001));
    expect((dartMRR - (pyHybrid['mrr'] as num).toDouble()).abs(), lessThan(0.001));
  });

  test('Dart OOD rejection matches Python Phase 2 oracle (8/8)', () {
    final pyOod = (pyResults['out_of_domain']['details'] as List).cast<Map<String, dynamic>>();
    final pyById = {for (final r in pyOod) r['id'].toString(): r};
    final oodQueries = (evalDataset['out_of_domain_queries'] as List).cast<Map<String, dynamic>>();

    var rejected = 0;
    final diffs = <String>[];
    for (final q in oodQueries) {
      final id = q['id'].toString();
      final res = searchEngine.search(q['query'].toString(), lang: q['lang'].toString());
      final pyRow = pyById[id]!;
      final pyScore = (pyRow['top_score'] as num).toDouble();
      if (!res.hasSufficientEvidence) rejected++;
      final diff = (res.topScore - pyScore).abs();
      if (res.hasSufficientEvidence || diff > 0.002) {
        diffs.add(
          '$id | hasEvidence=${res.hasSufficientEvidence} '
          'oov=${res.oovRejected} scoreDiff=$diff '
          '(dart=${res.topScore} py=$pyScore)',
        );
      }
    }
    // ignore: avoid_print
    print('DART OOD rejected: $rejected/${oodQueries.length}');
    expect(diffs, isEmpty, reason: diffs.join('\n'));
    expect(rejected, 8);
  });

  test('Dart recommendations match Python Phase 2 oracle (4/4)', () {
    final pyRecs = (pyResults['recommendation_evaluation'] as List).cast<Map<String, dynamic>>();
    final pyById = {for (final r in pyRecs) r['id'].toString(): r};
    final cases = (evalDataset['recommendation_cases'] as List).cast<Map<String, dynamic>>();

    final diffs = <String>[];
    for (final c in cases) {
      final id = c['id'].toString();
      final pyRow = pyById[id]!;
      final pyTop5 = (pyRow['top_5'] as List).map((e) => e.toString()).toList();
      final pyTop1 = pyRow['top_1_scores'] as Map<String, dynamic>;
      final res = recEngine.recommend(
        docId: c['doc_id'].toString(),
        lang: c['lang'].toString(),
        topK: 5,
      );
      final dartTop5 = res.recommendations.map((r) => r.docId).toList();
      final top1 = res.recommendations.first;
      final combDiff = (top1.combinedScore - (pyTop1['combined'] as num).toDouble()).abs();
      final textDiff = (top1.textSimilarity - (pyTop1['text_similarity'] as num).toDouble()).abs();
      if (dartTop5.join(',') != pyTop5.join(',') || combDiff > 0.002 || textDiff > 0.002) {
        diffs.add(
          '$id | dart=$dartTop5 py=$pyTop5 | '
          'comb=(${top1.combinedScore} vs ${pyTop1['combined']}) '
          'text=(${top1.textSimilarity} vs ${pyTop1['text_similarity']})',
        );
      }
    }
    expect(diffs, isEmpty, reason: diffs.join('\n'));
  });

  test('Dart topic recommendation and local document detail work offline', () {
    final topicRec = recEngine.recommend(topic: 'طريق اللبان', lang: 'ar', topK: 5);
    expect(topicRec.found, isTrue);
    expect(topicRec.recommendations, isNotEmpty);

    final site1 = buildLocalDocumentDetail('site:1', index);
    expect(site1, isNotNull);
    expect(site1!.evidenceLevel, 'documented_direct');
    expect(site1.resolvedCitations.length, greaterThanOrEqualTo(2));
    expect(site1.relations, isNotEmpty);

    final insc1 = buildLocalDocumentDetail('inscription:1', index);
    expect(insc1, isNotNull);
    expect(insc1!.provenance, isNotNull);

    expect(buildLocalDocumentDetail('nonexistent:999', index), isNull);
  });
}
