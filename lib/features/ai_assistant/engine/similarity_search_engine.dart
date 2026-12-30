import 'dart:math' as math;
import 'dart:typed_data';
import '../../../domain/entities/ai_models.dart';
import 'source_retrieval.dart';
import 'text_preprocessing.dart';
import 'tfidf_index.dart';

/// Pure-Dart port of `musnad_ai_engine/src/similarity_search.py`.
/// Classical statistical IR (`0.65 * word + 0.35 * char_wb` + title F1 +
/// artifact dampening + OOV guard). NOT a generative LLM.
class LocalSimilaritySearchEngine {
  const LocalSimilaritySearchEngine(
    this.index, {
    this.wordWeight = 0.65,
    this.charWeight = 0.35,
    this.thresholdAr = 0.14,
    this.thresholdEn = 0.14,
    this.artifactDampening = 0.70,
    this.enforceOovGuard = true,
    this.applyTitlePrior = true,
  });

  final MusnadLocalIndex index;
  final double wordWeight;
  final double charWeight;
  final double thresholdAr;
  final double thresholdEn;
  final double artifactDampening;
  final bool enforceOovGuard;
  final bool applyTitlePrior;

  static double _vocabCoverage(SparseTfidfSpace space, String processed) {
    final tokens = processed
        .split(' ')
        .where((t) => t.length >= 2)
        .toSet();
    if (tokens.isEmpty) return 0.0;
    var known = 0;
    for (final t in tokens) {
      if (space.vocab.containsKey(t)) known++;
    }
    return known / tokens.length;
  }

  static double _round4(double v) => (v * 10000).roundToDouble() / 10000.0;

  AiSearchResponse search(
    String query, {
    String lang = 'auto',
    int topK = 5,
    List<String>? entityTypes,
    double? minScore,
  }) {
    final cleaned = query.trim();
    if (cleaned.isEmpty) {
      return AiSearchResponse(
        query: query,
        detectedLanguage: 'ar',
        hasSufficientEvidence: false,
        topScore: 0,
        thresholdUsed: thresholdAr,
        vocabCoverage: 0,
        messageAr: 'يرجى إدخال سؤال أو كلمة بحث صالحة.',
        messageEn: 'Please enter a valid question or search term.',
      );
    }

    final nDocs = index.docs.length;
    var wordScores = Float64List(nDocs);
    var charScores = Float64List(nDocs);
    final exactScores = Float64List(nDocs);
    var vocabCoverage = 1.0;

    final detected = (lang == 'auto' || lang.isEmpty) ? detectLanguage(cleaned) : lang;
    final codes = extractCodes(cleaned).toSet();
    final hasMusnad = hasMusnadChars(cleaned);
    var effectiveLang = detected;

    if (detected == 'mixed') {
      final arPart = preprocessArabic(cleaned);
      final enPart = preprocessEnglish(cleaned);
      final arW = index.arWord.cosineAll(index.arWord.transform(arPart, isEnglish: false));
      final arC = index.arCharWb.cosineAll(index.arCharWb.transform(arPart, isEnglish: false));
      final enW = index.enWord.cosineAll(index.enWord.transform(enPart, isEnglish: true));
      final enC = index.enCharWb.cosineAll(index.enCharWb.transform(enPart, isEnglish: true));
      for (var i = 0; i < nDocs; i++) {
        wordScores[i] = math.max(arW[i], enW[i]);
        charScores[i] = math.max(arC[i], enC[i]);
      }
      vocabCoverage = math.max(
        _vocabCoverage(index.arWord, arPart),
        _vocabCoverage(index.enWord, enPart),
      );
      effectiveLang = arPart.length >= enPart.length ? 'ar' : 'en';
    } else if (detected == 'ar') {
      final proc = preprocessArabic(cleaned);
      if (proc.isNotEmpty) {
        wordScores = index.arWord.cosineAll(index.arWord.transform(proc, isEnglish: false));
        charScores = index.arCharWb.cosineAll(index.arCharWb.transform(proc, isEnglish: false));
        vocabCoverage = _vocabCoverage(index.arWord, proc);
      }
    } else if (detected == 'en') {
      final proc = preprocessEnglish(cleaned);
      if (proc.isNotEmpty) {
        wordScores = index.enWord.cosineAll(index.enWord.transform(proc, isEnglish: true));
        charScores = index.enCharWb.cosineAll(index.enCharWb.transform(proc, isEnglish: true));
        vocabCoverage = _vocabCoverage(index.enWord, proc);
      }
    }

    var exactHit = false;
    var maxExact = 0.0;
    if (codes.isNotEmpty) {
      for (var i = 0; i < nDocs; i++) {
        if (index.docs[i].codes.any(codes.contains)) {
          exactScores[i] = 1.0;
          maxExact = 1.0;
          exactHit = true;
        }
      }
    }
    if (hasMusnad) {
      final parts = extractMusnadParts(cleaned);
      for (var i = 0; i < nDocs; i++) {
        final mtxt = index.docs[i].musnadText;
        if (mtxt.isEmpty) continue;
        if (parts.any(mtxt.contains)) {
          exactScores[i] = 1.0;
          maxExact = 1.0;
          exactHit = true;
        }
      }
    }
    if (exactHit) vocabCoverage = 1.0;

    final combined = Float64List(nDocs);
    for (var i = 0; i < nDocs; i++) {
      combined[i] = wordWeight * wordScores[i] + charWeight * charScores[i];
    }

    final qProc = effectiveLang == 'ar'
        ? preprocessArabic(cleaned)
        : preprocessEnglish(cleaned);
    if (applyTitlePrior) {
      final qSet = qProc.split(' ').where((t) => t.length >= 2).toSet();
      if (qSet.isNotEmpty) {
        for (var i = 0; i < nDocs; i++) {
          if (combined[i] <= 0) continue;
          final row = index.docs[i];
          final title = effectiveLang == 'ar' ? row.titleAr : row.titleEn;
          final tProc = effectiveLang == 'ar'
              ? preprocessArabic(title)
              : preprocessEnglish(title);
          final tSet = tProc.split(' ').where((t) => t.isNotEmpty).toSet();
          var overlap = 0;
          for (final qt in qSet) {
            if (tSet.contains(qt)) overlap++;
          }
          if (overlap > 0) {
            final qCov = overlap / qSet.length;
            final tPrec = overlap / math.max(1, tSet.length);
            final titleF1 = (2.0 * qCov * tPrec) / (qCov + tPrec);
            combined[i] += 0.14 * titleF1 + 0.06 * qCov;
          }
          if (row.entityType == 'artifact') {
            combined[i] *= artifactDampening;
          }
        }
      }
    }

    for (var i = 0; i < nDocs; i++) {
      if (exactScores[i] * 0.98 > combined[i]) {
        combined[i] = exactScores[i] * 0.98;
      }
    }

    final threshold = minScore ?? (effectiveLang == 'en' ? thresholdEn : thresholdAr);
    final nUniqueQ = qProc.split(' ').where((t) => t.length >= 2).toSet().length;
    final oovRejected = enforceOovGuard &&
        minScore == null &&
        effectiveLang != 'musnad' &&
        ((nUniqueQ == 1 && vocabCoverage < 1.0) ||
            (nUniqueQ >= 2 && vocabCoverage < 0.65)) &&
        maxExact < 1.0;

    final ranked = List<int>.generate(nDocs, (i) => i)
      ..sort((a, b) => combined[b].compareTo(combined[a]));
    final topScore = ranked.isNotEmpty ? combined[ranked.first] : 0.0;
    final allowedTypes = (entityTypes != null && entityTypes.isNotEmpty)
        ? entityTypes.toSet()
        : null;
    final clampedTopK = topK.clamp(1, 25);

    final hits = <AiSearchHit>[];
    if (!oovRejected) {
      for (final i in ranked) {
        final score = combined[i];
        if (score < threshold) break;
        final row = index.docs[i];
        final isPub = effectiveLang == 'en' ? row.enPublished : row.arPublished;
        if (!isPub) continue;
        if (allowedTypes != null && !allowedTypes.contains(row.entityType)) continue;
        final doc = index.documentsById[row.docId];
        if (doc == null) continue;
        final src = retrieveSources(doc, index);
        final media = doc['media'] as Map<String, dynamic>?;
        final pubMap = doc['locale_published'] as Map<String, dynamic>?;
        final displayLoc = (pubMap != null && pubMap[effectiveLang] == false)
            ? 'ar'
            : (effectiveLang == 'en' ? 'en' : 'ar');

        hits.add(AiSearchHit(
          docId: row.docId,
          entityType: row.entityType,
          entityId: row.entityId,
          slug: row.slug,
          titleAr: row.titleAr,
          titleEn: row.titleEn,
          snippet: extractSnippet(doc, cleaned, displayLoc),
          musnadText: (doc['musnad_text']?.toString() ?? '').isEmpty
              ? null
              : doc['musnad_text'].toString(),
          mediaId: (media?['id'] as num?)?.toInt(),
          mediaAssetPath: media?['asset_path']?.toString(),
          mediaThumbPath: media?['thumb_asset_path']?.toString(),
          similarityScore: _round4(math.min(score, 1.0)),
          scoreBreakdown: AiScoreBreakdown(
            wordCosine: _round4(wordScores[i]),
            charCosine: _round4(charScores[i]),
            exactCodeOrMusnad: _round4(exactScores[i]),
          ),
          evidenceLevel: src.evidenceLevel,
          citations: src.citations,
          provenance: src.provenance,
        ));
        if (hits.length >= clampedTopK) break;
      }
    }

    final hasEvidence = hits.isNotEmpty;
    final isShort = nUniqueQ <= 1;
    String? noteAr;
    String? noteEn;
    if (!hasEvidence) {
      noteAr =
          'لم أجد معلومات موثقة كافية في قاعدة بيانات مُسند للإجابة عن هذا السؤال. '
          'جرّب استخدام اسم حضارة أو موقع أثري أو رمز نقش مثل سبأ، معبد برّان، أو FITZ-SAB-01.';
      noteEn =
          'Insufficient documented evidence was found in the MUSNAD database to answer this query. '
          'Try naming a kingdom, site, or inscription code such as Saba, Barran Temple, or FITZ-SAB-01.';
    } else if (isShort && effectiveLang != 'musnad') {
      noteAr = 'السؤال قصير أو عام؛ عُرضت أقرب السجلات الموثقة، ويمكنك التخصيص للحصول على نتيجة أدق.';
      noteEn = 'Short or broad query; closest documented records are shown. Add context for tighter results.';
    }

    return AiSearchResponse(
      query: cleaned,
      detectedLanguage: effectiveLang,
      hasSufficientEvidence: hasEvidence,
      topScore: _round4(math.min(topScore, 1.0)),
      thresholdUsed: _round4(threshold),
      vocabCoverage: _round4(vocabCoverage),
      oovRejected: oovRejected,
      messageAr: noteAr,
      messageEn: noteEn,
      results: hits,
    );
  }
}
