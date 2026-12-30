import '../../../domain/entities/ai_models.dart';
import 'text_preprocessing.dart';
import 'tfidf_index.dart';

final RegExp _sentSplitRe = RegExp(r'(?<=[.!?؟])\s+');

const Set<String> _inheritableRelations = {
  'belongs_to_civilization',
  'ruled_in',
  'found_or_linked_to_site',
  'covers_civilization',
};

/// Pure-Dart port of `musnad_ai_engine/src/source_retrieval.py`.
String extractSnippet(
  Map<String, dynamic> doc,
  String query,
  String locale, {
  int maxChars = 260,
}) {
  var loc = (locale == 'ar' || locale == 'en') ? locale : 'ar';
  final pubMap = doc['locale_published'] as Map<String, dynamic>?;
  if (pubMap != null && pubMap[loc] == false) loc = 'ar';

  final summary = (doc['summary_$loc']?.toString() ?? '').trim();
  final body = (doc['text_$loc']?.toString() ?? '').trim();
  final pool = body.length >= 40 ? body : summary;
  if (pool.isEmpty) return summary;

  final sentences = pool
      .split(_sentSplitRe)
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  if (sentences.isEmpty) {
    return pool.length <= maxChars ? pool : pool.substring(0, maxChars).trim();
  }

  final qTokens = (loc == 'ar' ? preprocessArabic(query) : preprocessEnglish(query))
      .split(' ')
      .where((t) => t.isNotEmpty)
      .toSet();

  var bestSent = summary.isNotEmpty ? summary : sentences.first;
  var bestOverlap = -1;
  if (qTokens.isNotEmpty) {
    final limit = sentences.length < 30 ? sentences.length : 30;
    for (var i = 0; i < limit; i++) {
      final sent = sentences[i];
      final normSent =
          loc == 'ar' ? normalizeArabicText(sent) : sent.toLowerCase();
      var overlap = 0;
      for (final t in qTokens) {
        if (t.isNotEmpty && normSent.contains(t)) overlap++;
      }
      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        bestSent = sent;
      }
    }
  }

  if (bestSent.length <= maxChars) return bestSent;
  final cut = bestSent.substring(0, maxChars - 1);
  final lastSpace = cut.lastIndexOf(' ');
  return '${lastSpace > 0 ? cut.substring(0, lastSpace) : cut}…';
}

({
  String evidenceLevel,
  List<AiCitation> citations,
  Map<String, dynamic>? provenance,
}) retrieveSources(
  Map<String, dynamic> doc,
  MusnadLocalIndex index,
) {
  final directRaw = (doc['citations'] as List?)
          ?.whereType<Map<String, dynamic>>()
          .toList() ??
      const [];
  if (directRaw.isNotEmpty) {
    return (
      evidenceLevel: 'documented_direct',
      citations: directRaw.map(AiCitation.fromJson).toList(),
      provenance: null,
    );
  }

  final docId = doc['doc_id'].toString();
  final inherited = <AiCitation>[];
  final seenSources = <int>{};
  for (final edge in index.graph[docId] ?? const <LocalGraphEdge>[]) {
    if (!_inheritableRelations.contains(edge.relation)) continue;
    final target = index.documentsById[edge.target];
    if (target == null) continue;
    for (final citRaw
        in (target['citations'] as List?)?.whereType<Map<String, dynamic>>() ??
            const <Map<String, dynamic>>[]) {
      final sid = (citRaw['source_id'] as num?)?.toInt() ?? 0;
      if (!seenSources.add(sid)) continue;
      inherited.add(
        AiCitation.fromJson({
          ...citRaw,
          'inherited_from': target['doc_id'],
          'inherited_from_title_ar': target['title_ar'],
          'inherited_from_title_en': target['title_en'],
        }),
      );
    }
  }

  final meta = doc['metadata'] as Map<String, dynamic>? ?? const {};
  final entityType = doc['entity_type']?.toString() ?? '';
  Map<String, dynamic>? provenance;
  if (entityType == 'book') {
    provenance = {
      'type': 'bibliographic_record',
      'publisher_ar': meta['publisher_ar'],
      'publisher_en': meta['publisher_en'],
      'publication_year': meta['publication_year'],
      'isbn': meta['isbn'],
      'availability_type': meta['availability_type'],
      'external_links': meta['external_links'] ?? const [],
    };
  } else if (entityType == 'inscription') {
    provenance = {
      'type': 'epigraphic_record',
      'code': meta['code'],
      'current_location_ar': meta['current_location_ar'],
      'current_location_en': meta['current_location_en'],
      'external_corpus_url': meta['external_corpus_url'],
      'reading_limits_ar': meta['reading_limits_ar'],
      'reading_limits_en': meta['reading_limits_en'],
    };
  } else if (entityType == 'artifact') {
    provenance = {
      'type': 'media_provenance',
      'creator': meta['creator'],
      'source_institution': meta['source_institution'],
      'license_name': meta['license_name'],
      'source_url': meta['source_url'],
      'accessed_at': meta['accessed_at'],
    };
  }

  return (
    evidenceLevel: inherited.isNotEmpty ? 'documented_inherited' : 'provenance_only',
    citations: inherited.take(5).toList(),
    provenance: provenance,
  );
}

AiDocumentDetail? buildLocalDocumentDetail(
  String docId,
  MusnadLocalIndex index,
) {
  final doc = index.documentsById[docId];
  if (doc == null) return null;
  final src = retrieveSources(doc, index);
  final edges = index.graph[docId] ?? const <LocalGraphEdge>[];
  return AiDocumentDetail(
    docId: doc['doc_id'].toString(),
    entityType: doc['entity_type'].toString(),
    entityId: (doc['entity_id'] as num?)?.toInt() ?? 0,
    titleAr: doc['title_ar']?.toString() ?? '',
    titleEn: doc['title_en']?.toString() ?? '',
    summaryAr: doc['summary_ar']?.toString() ?? '',
    summaryEn: doc['summary_en']?.toString() ?? '',
    evidenceLevel: src.evidenceLevel,
    resolvedCitations: src.citations,
    provenance: src.provenance,
    relations: edges.map((e) {
      final tgt = index.documentsById[e.target];
      return AiDocumentRelation(
        targetDocId: e.target,
        relation: e.relation,
        targetTitleAr: tgt?['title_ar']?.toString(),
        targetTitleEn: tgt?['title_en']?.toString(),
        targetType: tgt?['entity_type']?.toString(),
      );
    }).toList(),
  );
}
