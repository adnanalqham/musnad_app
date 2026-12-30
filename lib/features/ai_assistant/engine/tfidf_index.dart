import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// Compact sparse L2-normalized TF-IDF matrix exported from Python scikit-learn.
class SparseTfidfSpace {
  SparseTfidfSpace({
    required this.nDocs,
    required this.nFeatures,
    required this.ngramMin,
    required this.ngramMax,
    required this.analyzer,
    required this.vocab,
    required this.idf,
    required this.docIndices,
    required this.docValues,
    required this.featureNames,
  });

  final int nDocs;
  final int nFeatures;
  final int ngramMin;
  final int ngramMax;
  final String analyzer; // 'word' | 'char_wb'
  final Map<String, int> vocab;
  final Float64List idf;
  final List<Int32List> docIndices;
  final List<Float32List> docValues;
  final List<String> featureNames;

  // Match scikit-learn tokenizers exactly:
  // ar_word: r"(?u)\b\w+\b" (Unicode letters/digits/underscore; excludes punctuation/Musnad)
  static final RegExp _arWordRe = RegExp(
    r'[\u0621-\u064A\u0660-\u0669\u0671-\u06D3A-Za-z0-9_]+',
  );
  // en_word: r"(?u)\b[a-z0-9][a-z0-9\-]*\b"
  static final RegExp _enWordRe = RegExp(r'\b[a-z0-9][a-z0-9\-]*\b');
  static final RegExp _wsRe = RegExp(r'\s+');

  /// Extract sublinear L2-normalized TF-IDF vector for a preprocessed query string.
  Map<int, double> transform(String processedText, {required bool isEnglish}) {
    final trimmed = processedText.trim();
    if (trimmed.isEmpty) return const {};

    final counts = <int, int>{};

    if (analyzer == 'char_wb') {
      // Exact sklearn char_wb: pad each whitespace-delimited token with single spaces
      for (final word in trimmed.split(_wsRe)) {
        if (word.isEmpty) continue;
        final padded = ' $word ';
        final runes = padded.runes.toList();
        final len = runes.length;
        for (var n = ngramMin; n <= ngramMax; n++) {
          if (len < n) continue;
          for (var i = 0; i <= len - n; i++) {
            final gram = String.fromCharCodes(runes, i, i + n);
            final col = vocab[gram];
            if (col != null) {
              counts[col] = (counts[col] ?? 0) + 1;
            }
          }
        }
      }
    } else {
      final tokenRe = isEnglish ? _enWordRe : _arWordRe;
      final tokens = tokenRe
          .allMatches(trimmed)
          .map((m) => m.group(0)!)
          .toList();
      if (tokens.isEmpty) return const {};

      for (var n = ngramMin; n <= ngramMax; n++) {
        for (var i = 0; i <= tokens.length - n; i++) {
          final term = n == 1 ? tokens[i] : tokens.sublist(i, i + n).join(' ');
          final col = vocab[term];
          if (col != null) {
            counts[col] = (counts[col] ?? 0) + 1;
          }
        }
      }
    }

    if (counts.isEmpty) return const {};

    // sublinear_tf=True -> (1 + ln(tf)) * idf, then L2 normalize
    final weighted = <int, double>{};
    var normSq = 0.0;
    counts.forEach((col, tf) {
      final v = (1.0 + math.log(tf)) * idf[col];
      weighted[col] = v;
      normSq += v * v;
    });
    if (normSq <= 1e-24) return const {};
    final invNorm = 1.0 / math.sqrt(normSq);
    weighted.updateAll((_, v) => v * invNorm);
    return weighted;
  }

  /// Cosine similarity between an L2-normalized sparse query map and every document.
  Float64List cosineAll(Map<int, double> queryVec) {
    final scores = Float64List(nDocs);
    if (queryVec.isEmpty) return scores;
    for (var d = 0; d < nDocs; d++) {
      final idx = docIndices[d];
      final val = docValues[d];
      var dot = 0.0;
      for (var k = 0; k < idx.length; k++) {
        final qv = queryVec[idx[k]];
        if (qv != null) dot += qv * val[k];
      }
      scores[d] = dot;
    }
    return scores;
  }

  /// Cosine similarity between document `sourceIdx` and all documents in this space.
  Float64List cosineFromDoc(int sourceIdx) {
    final idx = docIndices[sourceIdx];
    final val = docValues[sourceIdx];
    if (idx.isEmpty) return Float64List(nDocs);
    final qMap = <int, double>{};
    for (var k = 0; k < idx.length; k++) {
      qMap[idx[k]] = val[k];
    }
    return cosineAll(qMap);
  }

  /// Top-contributing shared terms between two sparse vectors for explainability.
  List<String> sharedTerms(Map<int, double> vecA, int docIdx, {int maxTerms = 4}) {
    if (vecA.isEmpty) return const [];
    final idx = docIndices[docIdx];
    final val = docValues[docIdx];
    final pairs = <(double, int)>[];
    for (var k = 0; k < idx.length; k++) {
      final col = idx[k];
      final av = vecA[col];
      if (av != null) {
        pairs.add((av * val[k], col));
      }
    }
    if (pairs.isEmpty) return const [];
    pairs.sort((a, b) => b.$1.compareTo(a.$1));
    final terms = <String>[];
    final seen = <String>{};
    for (final p in pairs) {
      final term = featureNames[p.$2];
      if (term.trim().length < 2 || !seen.add(term)) continue;
      terms.add(term);
      if (terms.length >= maxTerms) break;
    }
    return terms;
  }

  Map<int, double> docVectorMap(int docIdx) {
    final idx = docIndices[docIdx];
    final val = docValues[docIdx];
    final m = <int, double>{};
    for (var k = 0; k < idx.length; k++) {
      m[idx[k]] = val[k];
    }
    return m;
  }

  factory SparseTfidfSpace.fromJson(Map<String, dynamic> json) {
    final nDocs = (json['n_docs'] as num).toInt();
    final nFeatures = (json['n_features'] as num).toInt();
    final range = (json['ngram_range'] as List).cast<num>();
    final analyzer = json['analyzer'].toString();
    final rawVocab = json['vocab'] as Map<String, dynamic>;
    final vocab = <String, int>{};
    final featureNames = List<String>.filled(nFeatures, '');
    rawVocab.forEach((k, v) {
      final col = (v as num).toInt();
      vocab[k] = col;
      if (col >= 0 && col < nFeatures) featureNames[col] = k;
    });

    final rawIdf = json['idf'] as List;
    final idf = Float64List(rawIdf.length);
    for (var i = 0; i < rawIdf.length; i++) {
      idf[i] = (rawIdf[i] as num).toDouble();
    }

    final rawDocs = json['docs'] as List;
    final docIndices = List<Int32List>.generate(nDocs, (i) {
      final row = rawDocs[i] as List;
      final out = Int32List(row.length);
      for (var k = 0; k < row.length; k++) {
        out[k] = ((row[k] as List)[0] as num).toInt();
      }
      return out;
    });
    final docValues = List<Float32List>.generate(nDocs, (i) {
      final row = rawDocs[i] as List;
      final out = Float32List(row.length);
      for (var k = 0; k < row.length; k++) {
        out[k] = ((row[k] as List)[1] as num).toDouble();
      }
      return out;
    });

    return SparseTfidfSpace(
      nDocs: nDocs,
      nFeatures: nFeatures,
      ngramMin: range[0].toInt(),
      ngramMax: range[1].toInt(),
      analyzer: analyzer,
      vocab: vocab,
      idf: idf,
      docIndices: docIndices,
      docValues: docValues,
      featureNames: featureNames,
    );
  }
}

class LocalDocRow {
  const LocalDocRow({
    required this.docId,
    required this.entityType,
    required this.entityId,
    required this.slug,
    required this.titleAr,
    required this.titleEn,
    required this.arPublished,
    required this.enPublished,
    required this.hasCitations,
    required this.hasMedia,
    required this.codes,
    required this.musnadText,
  });

  final String docId;
  final String entityType;
  final int entityId;
  final String slug;
  final String titleAr;
  final String titleEn;
  final bool arPublished;
  final bool enPublished;
  final bool hasCitations;
  final bool hasMedia;
  final Set<String> codes;
  final String musnadText;

  factory LocalDocRow.fromJson(Map<String, dynamic> j) {
    return LocalDocRow(
      docId: j['doc_id'].toString(),
      entityType: j['entity_type'].toString(),
      entityId: (j['entity_id'] as num).toInt(),
      slug: j['slug']?.toString() ?? '',
      titleAr: j['title_ar']?.toString() ?? '',
      titleEn: j['title_en']?.toString() ?? '',
      arPublished: j['ar_published'] == true,
      enPublished: j['en_published'] == true,
      hasCitations: j['has_citations'] == true,
      hasMedia: j['has_media'] == true,
      codes: (j['codes'] as List?)?.map((e) => e.toString()).toSet() ?? const {},
      musnadText: j['musnad_text']?.toString() ?? '',
    );
  }
}

class LocalGraphEdge {
  const LocalGraphEdge({required this.target, required this.relation});
  final String target;
  final String relation;
}

/// Complete in-memory dual-language TF-IDF + Corpus + Graph index loaded ONCE.
class MusnadLocalIndex {
  MusnadLocalIndex({
    required this.docs,
    required this.docIdToIdx,
    required this.documentsById,
    required this.graph,
    required this.arWord,
    required this.arCharWb,
    required this.enWord,
    required this.enCharWb,
    required this.metadata,
  });

  final List<LocalDocRow> docs;
  final Map<String, int> docIdToIdx;
  final Map<String, Map<String, dynamic>> documentsById;
  final Map<String, List<LocalGraphEdge>> graph;
  final SparseTfidfSpace arWord;
  final SparseTfidfSpace arCharWb;
  final SparseTfidfSpace enWord;
  final SparseTfidfSpace enCharWb;
  final Map<String, dynamic> metadata;

  /// Parses raw decompressed JSON bytes (safe to run inside `Isolate.run`).
  factory MusnadLocalIndex.fromRawJson({
    required List<int> tfidfJsonBytes,
    required List<int> corpusJsonBytes,
    required List<int> graphJsonBytes,
  }) {
    final tfidfMap = jsonDecode(utf8.decode(tfidfJsonBytes)) as Map<String, dynamic>;
    final corpusList = jsonDecode(utf8.decode(corpusJsonBytes)) as List<dynamic>;
    final graphMap = jsonDecode(utf8.decode(graphJsonBytes)) as Map<String, dynamic>;

    final docs = (tfidfMap['docs'] as List)
        .map((e) => LocalDocRow.fromJson(e as Map<String, dynamic>))
        .toList();
    final docIdToIdx = <String, int>{};
    for (var i = 0; i < docs.length; i++) {
      docIdToIdx[docs[i].docId] = i;
    }

    final documentsById = <String, Map<String, dynamic>>{};
    for (final raw in corpusList) {
      final d = Map<String, dynamic>.from(raw as Map<String, dynamic>);
      documentsById[d['doc_id'].toString()] = d;
    }

    final graph = <String, List<LocalGraphEdge>>{};
    graphMap.forEach((srcId, edges) {
      graph[srcId] = (edges as List)
          .whereType<Map<String, dynamic>>()
          .map((e) => LocalGraphEdge(
                target: e['target'].toString(),
                relation: e['relation'].toString(),
              ))
          .toList();
    });

    return MusnadLocalIndex(
      docs: docs,
      docIdToIdx: docIdToIdx,
      documentsById: documentsById,
      graph: graph,
      arWord: SparseTfidfSpace.fromJson(tfidfMap['ar_word'] as Map<String, dynamic>),
      arCharWb: SparseTfidfSpace.fromJson(tfidfMap['ar_char_wb'] as Map<String, dynamic>),
      enWord: SparseTfidfSpace.fromJson(tfidfMap['en_word'] as Map<String, dynamic>),
      enCharWb: SparseTfidfSpace.fromJson(tfidfMap['en_char_wb'] as Map<String, dynamic>),
      metadata: Map<String, dynamic>.from(tfidfMap['metadata'] as Map? ?? const {}),
    );
  }
}
