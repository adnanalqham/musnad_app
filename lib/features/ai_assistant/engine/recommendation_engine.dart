import 'dart:typed_data';
import '../../../domain/entities/ai_models.dart';
import 'source_retrieval.dart';
import 'text_preprocessing.dart';
import 'tfidf_index.dart';

const Map<String, String> _relLabelsAr = {
  'has_site': 'موقع أثري تابع للحضارة',
  'belongs_to_civilization': 'ينتمي تاريخياً إلى هذه الحضارة',
  'has_figure': 'شخصية تاريخية موثقة للحضارة',
  'ruled_in': 'حكم أو نشط في هذه الحضارة',
  'has_inscription': 'نقش مسندي مرتبط بهذا السجل',
  'found_or_linked_to_site': 'نقش مرتبط بهذا الموقع',
  'has_book': 'مرجع أو كتاب مرتبط بالحضارة',
  'covers_civilization': 'يتناول هذه الحضارة',
  'has_article': 'مقال بحثي مرتبط بهذا السجل',
  'discusses_civilization': 'مقال يناقش هذه الحضارة',
  'discusses_site': 'مقال يناقش هذا الموقع',
  'media:hero': 'صورة رئيسية موثقة لهذا السجل',
  'media:gallery': 'صورة ضمن معرض هذا الموقع',
  'media:plate': 'لوحة توثيقية لهذا النقش',
  'media:cover_reference': 'صورة مرجعية لهذا الكتاب',
  'media:portrait_or_artifact': 'صورة أثرية مرتبطة بالشخصية',
  'depicts:hero': 'يوثّق بصرياً هذا السجل كصورة رئيسية',
  'depicts:gallery': 'صورة تابعة لمعرض هذا الموقع',
  'depicts:plate': 'يوثّق هذا النقش المسندي',
  'depicts:cover_reference': 'مستخدم كصورة مرجعية للكتاب',
  'depicts:portrait_or_artifact': 'يرتبط بصرياً بهذه الشخصية التاريخية',
};

const Map<String, String> _relLabelsEn = {
  'has_site': 'Documented site within this kingdom',
  'belongs_to_civilization': 'Historically linked to this civilization',
  'has_figure': 'Documented figure of this civilization',
  'ruled_in': 'Active in this civilization',
  'has_inscription': 'Linked Musnad inscription',
  'found_or_linked_to_site': 'Inscription linked to this site',
  'has_book': 'Reference book covering this kingdom',
  'covers_civilization': 'Covers this civilization',
  'has_article': 'Editorial essay linked to this record',
  'discusses_civilization': 'Essay discussing this civilization',
  'discusses_site': 'Essay discussing this site',
  'media:hero': 'Primary documentary plate',
  'media:gallery': 'Gallery photograph for this site',
  'media:plate': 'Documentary inscription plate',
  'media:cover_reference': 'Reference plate for this book',
  'media:portrait_or_artifact': 'Artifact plate linked to this figure',
  'depicts:hero': 'Primary plate depicting this record',
  'depicts:gallery': 'Gallery plate for this site',
  'depicts:plate': 'Plate depicting this inscription',
  'depicts:cover_reference': 'Reference plate used on this book',
  'depicts:portrait_or_artifact': 'Artifact linked to this figure',
};

const Map<String, double> _edgeWeights = {
  'belongs_to_civilization': 1.0,
  'has_site': 1.0,
  'has_inscription': 0.95,
  'found_or_linked_to_site': 0.95,
  'discusses_site': 0.9,
  'has_article': 0.85,
  'discusses_civilization': 0.85,
  'has_book': 0.85,
  'covers_civilization': 0.85,
  'has_figure': 0.85,
  'ruled_in': 0.85,
  'media:plate': 0.75,
  'depicts:plate': 0.75,
  'media:hero': 0.65,
  'depicts:hero': 0.65,
  'media:gallery': 0.65,
  'depicts:gallery': 0.65,
  'media:cover_reference': 0.45,
  'depicts:cover_reference': 0.45,
  'media:portrait_or_artifact': 0.6,
  'depicts:portrait_or_artifact': 0.6,
};

/// Pure-Dart port of `musnad_ai_engine/src/recommendation_engine.py`.
class LocalRecommendationEngine {
  const LocalRecommendationEngine(
    this.index, {
    this.textWeight = 0.65,
    this.relationWeight = 0.35,
  });

  final MusnadLocalIndex index;
  final double textWeight;
  final double relationWeight;

  static double _round4(double v) => (v * 10000).roundToDouble() / 10000.0;

  AiRecommendationResponse recommend({
    String? docId,
    String? topic,
    String lang = 'ar',
    int topK = 6,
    List<String>? targetTypes,
    bool includeArtifacts = true,
  }) {
    final cleanTopic = topic?.trim() ?? '';
    if ((docId == null || docId.isEmpty) && cleanTopic.isEmpty) {
      throw ArgumentError('Either docId or topic must be provided.');
    }

    var effLang = lang;
    if (lang == 'auto' || lang.isEmpty) {
      effLang = cleanTopic.isNotEmpty ? detectLanguage(cleanTopic) : 'ar';
    }
    if (effLang != 'ar' && effLang != 'en') effLang = 'ar';

    final isEn = effLang == 'en';
    final wSpace = isEn ? index.enWord : index.arWord;
    final cSpace = isEn ? index.enCharWb : index.arCharWb;
    final nDocs = index.docs.length;

    int? sourceIdx;
    final directRels = <String, List<String>>{};
    late Float64List textSim;
    late Map<int, double> queryWVec;

    if (docId != null && docId.isNotEmpty) {
      sourceIdx = index.docIdToIdx[docId];
      if (sourceIdx == null) {
        return AiRecommendationResponse(
          docId: docId,
          topic: topic,
          language: effLang,
          found: false,
          noteAr: 'لم يُعثر على المعرف $docId في فهرس مُسند.',
          noteEn: 'Document ID $docId was not found in the MUSNAD index.',
        );
      }
      final wSim = wSpace.cosineFromDoc(sourceIdx);
      final cSim = cSpace.cosineFromDoc(sourceIdx);
      textSim = Float64List(nDocs);
      for (var i = 0; i < nDocs; i++) {
        textSim[i] = 0.65 * wSim[i] + 0.35 * cSim[i];
      }
      queryWVec = wSpace.docVectorMap(sourceIdx);
      for (final e in index.graph[docId] ?? const <LocalGraphEdge>[]) {
        directRels.putIfAbsent(e.target, () => <String>[]).add(e.relation);
      }
    } else {
      final proc = isEn ? preprocessEnglish(cleanTopic) : preprocessArabic(cleanTopic);
      if (proc.isEmpty) {
        textSim = Float64List(nDocs);
        queryWVec = const {};
      } else {
        queryWVec = wSpace.transform(proc, isEnglish: isEn);
        final qCVec = cSpace.transform(proc, isEnglish: isEn);
        final wSim = wSpace.cosineAll(queryWVec);
        final cSim = cSpace.cosineAll(qCVec);
        textSim = Float64List(nDocs);
        for (var i = 0; i < nDocs; i++) {
          textSim[i] = 0.65 * wSim[i] + 0.35 * cSim[i];
        }
      }
    }

    final allowedTypes = (targetTypes != null && targetTypes.isNotEmpty)
        ? targetTypes.toSet()
        : null;

    final cands = <(double, int, double, double, List<String>)>[];
    for (var j = 0; j < nDocs; j++) {
      if (sourceIdx != null && j == sourceIdx) continue;
      final row = index.docs[j];
      final pub = isEn ? row.enPublished : row.arPublished;
      if (!pub) continue;
      if (!includeArtifacts && row.entityType == 'artifact') continue;
      if (allowedTypes != null && !allowedTypes.contains(row.entityType)) continue;

      final rels = directRels[row.docId] ?? const <String>[];
      var relScore = 0.0;
      for (final r in rels) {
        final w = _edgeWeights[r] ?? 0.5;
        if (w > relScore) relScore = w;
      }
      final tScore = textSim[j];
      final combined = sourceIdx != null
          ? (textWeight * tScore + relationWeight * relScore)
          : tScore;

      if (combined < 0.08 && rels.isEmpty) continue;
      cands.add((combined, j, tScore, relScore, rels));
    }

    cands.sort((a, b) => b.$1.compareTo(a.$1));
    final limit = topK.clamp(1, 20);
    final items = <AiRecommendationItem>[];

    for (final c in cands.take(limit)) {
      final combined = c.$1;
      final j = c.$2;
      final tScore = c.$3;
      final relScore = c.$4;
      final rels = c.$5;

      final row = index.docs[j];
      final doc = index.documentsById[row.docId]!;
      final src = retrieveSources(doc, index);
      final terms = wSpace.sharedTerms(queryWVec, j, maxTerms: 4);
      final isLinked = rels.isNotEmpty;

      final partsAr = <String>[];
      final partsEn = <String>[];
      if (isLinked) {
        final rAr = rels.take(2).map((r) => _relLabelsAr[r] ?? r).join('، ');
        final rEn = rels.take(2).map((r) => _relLabelsEn[r] ?? r).join(', ');
        partsAr.add('علاقة تاريخية/أرشيفية موثقة ($rAr)');
        partsEn.add('Documented database relation ($rEn)');
      }
      if (tScore >= 0.08) {
        final ts = tScore.toStringAsFixed(2);
        if (terms.isNotEmpty) {
          partsAr.add('تشابه نصي TF-IDF ($ts) في المصطلحات: ${terms.take(3).join('، ')}');
          partsEn.add('TF-IDF textual similarity ($ts) via shared terms: ${terms.take(3).join(', ')}');
        } else {
          partsAr.add('تشابه لفظي/حرفي TF-IDF ($ts)');
          partsEn.add('TF-IDF lexical/char similarity ($ts)');
        }
      }

      final media = doc['media'] as Map<String, dynamic>?;
      items.add(AiRecommendationItem(
        docId: row.docId,
        entityType: row.entityType,
        entityId: row.entityId,
        slug: row.slug,
        titleAr: row.titleAr,
        titleEn: row.titleEn,
        summary: doc['summary_$effLang']?.toString() ??
            doc['summary_ar']?.toString() ??
            '',
        mediaId: (media?['id'] as num?)?.toInt(),
        mediaAssetPath: media?['asset_path']?.toString(),
        combinedScore: _round4(combined),
        textSimilarity: _round4(tScore),
        graphRelationScore: _round4(relScore),
        isHistoricallyLinked: isLinked,
        relationTypes: rels,
        sharedTerms: terms,
        reasonAr: partsAr.isNotEmpty ? partsAr.join(' + ') : 'تشابه نصي عام',
        reasonEn: partsEn.isNotEmpty ? partsEn.join(' + ') : 'General textual similarity',
        citations: src.citations.take(3).toList(),
      ));
    }

    return AiRecommendationResponse(
      docId: docId,
      topic: topic,
      language: effLang,
      found: true,
      noteAr:
          'يُفصل محلياً بين درجة التشابه النصي (TF-IDF Cosine) والعلاقة التاريخية الموثقة في قاعدة البيانات دون خلط بينهما.',
      noteEn:
          'TF-IDF textual similarity and documented database relationships are scored and reported separately on-device.',
      recommendations: items,
    );
  }
}
