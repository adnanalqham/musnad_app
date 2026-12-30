import 'dart:typed_data';

class AiCitation {
  const AiCitation({
    required this.sourceId,
    required this.title,
    required this.authorOrInstitution,
    this.year,
    this.sourceType,
    this.url,
    this.locator,
    this.noteAr,
    this.noteEn,
    this.inheritedFrom,
    this.inheritedFromTitleAr,
    this.inheritedFromTitleEn,
    this.linkedVia,
  });

  final int sourceId;
  final String title;
  final String authorOrInstitution;
  final String? year;
  final String? sourceType;
  final String? url;
  final String? locator;
  final String? noteAr;
  final String? noteEn;
  final String? inheritedFrom;
  final String? inheritedFromTitleAr;
  final String? inheritedFromTitleEn;
  final String? linkedVia;

  bool get isInherited => inheritedFrom != null && inheritedFrom!.isNotEmpty;

  String? localizedInheritedTitle(String locale) =>
      locale == 'en' ? inheritedFromTitleEn : inheritedFromTitleAr;

  factory AiCitation.fromJson(Map<String, dynamic> json) {
    return AiCitation(
      sourceId: (json['source_id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      authorOrInstitution: json['author_or_institution']?.toString() ?? '',
      year: json['year']?.toString(),
      sourceType: json['source_type']?.toString(),
      url: json['url']?.toString(),
      locator: json['locator']?.toString(),
      noteAr: json['note_ar']?.toString(),
      noteEn: json['note_en']?.toString(),
      inheritedFrom: json['inherited_from']?.toString(),
      inheritedFromTitleAr: json['inherited_from_title_ar']?.toString(),
      inheritedFromTitleEn: json['inherited_from_title_en']?.toString(),
      linkedVia: json['linked_via']?.toString(),
    );
  }
}

class AiScoreBreakdown {
  const AiScoreBreakdown({
    this.wordCosine = 0,
    this.charCosine = 0,
    this.exactCodeOrMusnad = 0,
  });

  final double wordCosine;
  final double charCosine;
  final double exactCodeOrMusnad;

  factory AiScoreBreakdown.fromJson(Map<String, dynamic> json) {
    return AiScoreBreakdown(
      wordCosine: (json['word_cosine'] as num?)?.toDouble() ?? 0,
      charCosine: (json['char_cosine'] as num?)?.toDouble() ?? 0,
      exactCodeOrMusnad: (json['exact_code_or_musnad'] as num?)?.toDouble() ?? 0,
    );
  }
}

class AiSearchHit {
  const AiSearchHit({
    required this.docId,
    required this.entityType,
    required this.entityId,
    this.slug,
    required this.titleAr,
    required this.titleEn,
    required this.snippet,
    this.musnadText,
    this.mediaId,
    this.mediaAssetPath,
    this.mediaThumbPath,
    required this.similarityScore,
    this.scoreBreakdown = const AiScoreBreakdown(),
    required this.evidenceLevel,
    this.citations = const [],
    this.provenance,
    this.isFromLocalOfflineIndex = false,
  });

  final String docId;
  final String entityType;
  final int entityId;
  final String? slug;
  final String titleAr;
  final String titleEn;
  final String snippet;
  final String? musnadText;
  final int? mediaId;
  final String? mediaAssetPath;
  final String? mediaThumbPath;
  final double similarityScore;
  final AiScoreBreakdown scoreBreakdown;
  final String evidenceLevel;
  final List<AiCitation> citations;
  final Map<String, dynamic>? provenance;
  final bool isFromLocalOfflineIndex;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;

  factory AiSearchHit.fromJson(Map<String, dynamic> json) {
    return AiSearchHit(
      docId: json['doc_id']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      slug: json['slug']?.toString(),
      titleAr: json['title_ar']?.toString() ?? json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? json['title']?.toString() ?? '',
      snippet: json['snippet']?.toString() ?? '',
      musnadText: json['musnad_text']?.toString(),
      mediaId: (json['media_id'] as num?)?.toInt(),
      mediaAssetPath: json['media_asset_path']?.toString(),
      mediaThumbPath: json['media_thumb_path']?.toString(),
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0,
      scoreBreakdown: json['score_breakdown'] is Map<String, dynamic>
          ? AiScoreBreakdown.fromJson(json['score_breakdown'] as Map<String, dynamic>)
          : const AiScoreBreakdown(),
      evidenceLevel: json['evidence_level']?.toString() ?? 'provenance_only',
      citations: (json['citations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiCitation.fromJson)
              .toList() ??
          const [],
      provenance: json['provenance'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['provenance'] as Map<String, dynamic>)
          : null,
    );
  }
}

class AiSearchResponse {
  const AiSearchResponse({
    required this.query,
    required this.detectedLanguage,
    required this.hasSufficientEvidence,
    required this.topScore,
    required this.thresholdUsed,
    this.vocabCoverage,
    this.oovRejected = false,
    this.messageAr,
    this.messageEn,
    this.results = const [],
    this.isOfflineFallback = false,
    this.fallbackErrorKind,
    this.fallbackErrorMessage,
  });

  final String query;
  final String detectedLanguage;
  final bool hasSufficientEvidence;
  final double topScore;
  final double thresholdUsed;
  final double? vocabCoverage;
  final bool oovRejected;
  final String? messageAr;
  final String? messageEn;
  final List<AiSearchHit> results;
  final bool isOfflineFallback;
  final String? fallbackErrorKind;
  final String? fallbackErrorMessage;

  String? localizedMessage(String locale) => locale == 'en' ? messageEn : messageAr;

  factory AiSearchResponse.fromJson(Map<String, dynamic> json) {
    return AiSearchResponse(
      query: json['query']?.toString() ?? '',
      detectedLanguage: json['detected_language']?.toString() ?? 'ar',
      hasSufficientEvidence: json['has_sufficient_evidence'] == true,
      topScore: (json['top_score'] as num?)?.toDouble() ?? 0,
      thresholdUsed: (json['threshold_used'] as num?)?.toDouble() ?? 0,
      vocabCoverage: (json['vocab_coverage'] as num?)?.toDouble(),
      oovRejected: json['oov_rejected'] == true,
      messageAr: json['message_ar']?.toString(),
      messageEn: json['message_en']?.toString(),
      results: (json['results'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiSearchHit.fromJson)
              .toList() ??
          const [],
    );
  }
}

class AiRecommendationItem {
  const AiRecommendationItem({
    required this.docId,
    required this.entityType,
    required this.entityId,
    this.slug,
    required this.titleAr,
    required this.titleEn,
    required this.summary,
    this.mediaId,
    this.mediaAssetPath,
    required this.combinedScore,
    required this.textSimilarity,
    required this.graphRelationScore,
    required this.isHistoricallyLinked,
    this.relationTypes = const [],
    this.sharedTerms = const [],
    required this.reasonAr,
    required this.reasonEn,
    this.citations = const [],
    this.isFromLocalDatabaseOnly = false,
  });

  final String docId;
  final String entityType;
  final int entityId;
  final String? slug;
  final String titleAr;
  final String titleEn;
  final String summary;
  final int? mediaId;
  final String? mediaAssetPath;
  final double combinedScore;
  final double textSimilarity;
  final double graphRelationScore;
  final bool isHistoricallyLinked;
  final List<String> relationTypes;
  final List<String> sharedTerms;
  final String reasonAr;
  final String reasonEn;
  final List<AiCitation> citations;
  final bool isFromLocalDatabaseOnly;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String localizedReason(String locale) => locale == 'en' ? reasonEn : reasonAr;

  factory AiRecommendationItem.fromJson(Map<String, dynamic> json) {
    return AiRecommendationItem(
      docId: json['doc_id']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      slug: json['slug']?.toString(),
      titleAr: json['title_ar']?.toString() ?? json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? json['title']?.toString() ?? '',
      summary: json['summary']?.toString() ?? '',
      mediaId: (json['media_id'] as num?)?.toInt(),
      mediaAssetPath: json['media_asset_path']?.toString(),
      combinedScore: (json['combined_score'] as num?)?.toDouble() ?? 0,
      textSimilarity: (json['text_similarity'] as num?)?.toDouble() ?? 0,
      graphRelationScore: (json['graph_relation_score'] as num?)?.toDouble() ?? 0,
      isHistoricallyLinked: json['is_historically_linked'] == true,
      relationTypes: (json['relation_types'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      sharedTerms: (json['shared_terms'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      reasonAr: json['reason_ar']?.toString() ?? '',
      reasonEn: json['reason_en']?.toString() ?? '',
      citations: (json['citations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiCitation.fromJson)
              .toList() ??
          const [],
    );
  }
}

class AiRecommendationResponse {
  const AiRecommendationResponse({
    this.docId,
    this.topic,
    required this.language,
    required this.found,
    this.recommendations = const [],
    this.isOfflineFallback = false,
    this.fallbackErrorKind,
    this.fallbackErrorMessage,
    this.noteAr,
    this.noteEn,
  });

  final String? docId;
  final String? topic;
  final String language;
  final bool found;
  final List<AiRecommendationItem> recommendations;
  final bool isOfflineFallback;
  final String? fallbackErrorKind;
  final String? fallbackErrorMessage;
  final String? noteAr;
  final String? noteEn;

  String? localizedNote(String locale) => locale == 'en' ? noteEn : noteAr;

  factory AiRecommendationResponse.fromJson(Map<String, dynamic> json) {
    final policy = json['scoring_policy'] as Map<String, dynamic>?;
    return AiRecommendationResponse(
      docId: json['doc_id']?.toString(),
      topic: json['topic']?.toString(),
      language: json['language']?.toString() ?? 'ar',
      found: json['found'] == true,
      noteAr: policy?['note_ar']?.toString() ?? json['message_ar']?.toString(),
      noteEn: policy?['note_en']?.toString() ?? json['message_en']?.toString(),
      recommendations: (json['recommendations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiRecommendationItem.fromJson)
              .toList() ??
          const [],
    );
  }
}

class AiImageLinkedEntity {
  const AiImageLinkedEntity({
    required this.docId,
    required this.entityType,
    required this.entityId,
    required this.titleAr,
    required this.titleEn,
    required this.summaryAr,
    required this.summaryEn,
    this.role,
  });

  final String docId;
  final String entityType;
  final int entityId;
  final String titleAr;
  final String titleEn;
  final String summaryAr;
  final String summaryEn;
  final String? role;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String localizedSummary(String locale) => locale == 'en' ? summaryEn : summaryAr;

  factory AiImageLinkedEntity.fromJson(Map<String, dynamic> json) {
    return AiImageLinkedEntity(
      docId: json['doc_id']?.toString() ?? '',
      entityType: json['entity_type']?.toString() ?? '',
      entityId: (json['entity_id'] as num?)?.toInt() ?? 0,
      titleAr: json['title_ar']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      summaryAr: json['summary_ar']?.toString() ?? '',
      summaryEn: json['summary_en']?.toString() ?? '',
      role: json['role']?.toString(),
    );
  }
}

class AiImageMatchItem {
  const AiImageMatchItem({
    required this.mediaId,
    required this.docId,
    required this.filename,
    required this.assetPath,
    required this.thumbAssetPath,
    required this.titleAr,
    required this.titleEn,
    required this.caption,
    required this.similarityScore,
    required this.similarityBand,
    this.linkedEntities = const [],
    this.citations = const [],
    this.creator,
    this.institution,
    this.licenseName,
  });

  final int mediaId;
  final String docId;
  final String filename;
  final String assetPath;
  final String thumbAssetPath;
  final String titleAr;
  final String titleEn;
  final String caption;
  final double similarityScore;
  final String similarityBand;
  final List<AiImageLinkedEntity> linkedEntities;
  final List<AiCitation> citations;
  final String? creator;
  final String? institution;
  final String? licenseName;

  /// Never confirmed solely from visual similarity.
  bool get isConfirmedMatch => false;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;

  factory AiImageMatchItem.fromJson(Map<String, dynamic> json) {
    final prov = json['provenance'] as Map<String, dynamic>?;
    return AiImageMatchItem(
      mediaId: (json['media_id'] as num?)?.toInt() ?? 0,
      docId: json['doc_id']?.toString() ?? '',
      filename: json['filename']?.toString() ?? '',
      assetPath: json['asset_path']?.toString() ?? '',
      thumbAssetPath: json['thumb_asset_path']?.toString() ?? '',
      titleAr: json['title_ar']?.toString() ?? json['title']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? json['title']?.toString() ?? '',
      caption: json['caption']?.toString() ?? '',
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0,
      similarityBand: json['similarity_band']?.toString() ?? 'low_similarity_candidate',
      linkedEntities: (json['linked_entities'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiImageLinkedEntity.fromJson)
              .toList() ??
          const [],
      citations: (json['citations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiCitation.fromJson)
              .toList() ??
          const [],
      creator: prov?['creator']?.toString(),
      institution: prov?['source_institution']?.toString(),
      licenseName: prov?['license_name']?.toString(),
    );
  }
}

class AiImageMatchResponse {
  const AiImageMatchResponse({
    required this.method,
    required this.matchStatus,
    required this.hasSufficientEvidence,
    required this.topSimilarity,
    required this.thresholdUsed,
    required this.disclaimerAr,
    required this.disclaimerEn,
    required this.messageAr,
    required this.messageEn,
    this.matches = const [],
  });

  final String method;
  final String matchStatus;
  final bool hasSufficientEvidence;
  final double topSimilarity;
  final double thresholdUsed;
  final String disclaimerAr;
  final String disclaimerEn;
  final String messageAr;
  final String messageEn;
  final List<AiImageMatchItem> matches;

  bool get isConfirmedIdentification => false;
  String localizedDisclaimer(String locale) => locale == 'en' ? disclaimerEn : disclaimerAr;
  String localizedMessage(String locale) => locale == 'en' ? messageEn : messageAr;

  factory AiImageMatchResponse.fromJson(Map<String, dynamic> json) {
    return AiImageMatchResponse(
      method: json['method']?.toString() ?? '',
      matchStatus: json['match_status']?.toString() ?? 'insufficient_evidence',
      hasSufficientEvidence: json['has_sufficient_evidence'] == true,
      topSimilarity: (json['top_similarity'] as num?)?.toDouble() ?? 0,
      thresholdUsed: (json['threshold_used'] as num?)?.toDouble() ?? 0,
      disclaimerAr: json['disclaimer_ar']?.toString() ?? '',
      disclaimerEn: json['disclaimer_en']?.toString() ?? '',
      messageAr: json['message_ar']?.toString() ?? '',
      messageEn: json['message_en']?.toString() ?? '',
      matches: (json['matches'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiImageMatchItem.fromJson)
              .toList() ??
          const [],
    );
  }
}

class AiHealthStatus {
  const AiHealthStatus({
    required this.status,
    required this.version,
    required this.retrievalReady,
    required this.recommendationReady,
    required this.imageMatchingReady,
    required this.generativeLlm,
  });

  final String status;
  final String version;
  final bool retrievalReady;
  final bool recommendationReady;
  final bool imageMatchingReady;
  final bool generativeLlm;

  factory AiHealthStatus.fromJson(Map<String, dynamic> json) {
    final caps = json['capabilities'] as Map<String, dynamic>? ?? const {};
    return AiHealthStatus(
      status: json['status']?.toString() ?? 'unknown',
      version: json['version']?.toString() ?? '',
      retrievalReady: caps['information_retrieval'] == true,
      recommendationReady: caps['content_recommendation'] == true,
      imageMatchingReady: caps['image_matching'] == true,
      generativeLlm: caps['generative_llm'] == true,
    );
  }
}

enum AiMessageRole { user, assistant }

enum AiMessageKind {
  text,
  loading,
  retrievalResult,
  insufficientEvidence,
  error,
  imageQuery,
  imageResult,
}

class AiDocumentRelation {
  const AiDocumentRelation({
    required this.targetDocId,
    required this.relation,
    this.targetTitleAr,
    this.targetTitleEn,
    this.targetType,
  });

  final String targetDocId;
  final String relation;
  final String? targetTitleAr;
  final String? targetTitleEn;
  final String? targetType;

  int? get targetEntityId {
    final parts = targetDocId.split(':');
    return parts.length == 2 ? int.tryParse(parts[1]) : null;
  }

  String localizedTitle(String locale) => locale == 'en'
      ? (targetTitleEn ?? targetTitleAr ?? targetDocId)
      : (targetTitleAr ?? targetTitleEn ?? targetDocId);

  factory AiDocumentRelation.fromJson(Map<String, dynamic> json) {
    return AiDocumentRelation(
      targetDocId: json['target']?.toString() ?? '',
      relation: json['relation']?.toString() ?? '',
      targetTitleAr: json['target_title_ar']?.toString(),
      targetTitleEn: json['target_title_en']?.toString(),
      targetType: json['target_type']?.toString(),
    );
  }
}

class AiDocumentDetail {
  const AiDocumentDetail({
    required this.docId,
    required this.entityType,
    required this.entityId,
    required this.titleAr,
    required this.titleEn,
    required this.summaryAr,
    required this.summaryEn,
    required this.evidenceLevel,
    this.resolvedCitations = const [],
    this.provenance,
    this.relations = const [],
  });

  final String docId;
  final String entityType;
  final int entityId;
  final String titleAr;
  final String titleEn;
  final String summaryAr;
  final String summaryEn;
  final String evidenceLevel;
  final List<AiCitation> resolvedCitations;
  final Map<String, dynamic>? provenance;
  final List<AiDocumentRelation> relations;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;
  String localizedSummary(String locale) => locale == 'en' ? summaryEn : summaryAr;

  factory AiDocumentDetail.fromJson(Map<String, dynamic> json) {
    final doc = json['document'] as Map<String, dynamic>? ?? const {};
    return AiDocumentDetail(
      docId: doc['doc_id']?.toString() ?? '',
      entityType: doc['entity_type']?.toString() ?? '',
      entityId: (doc['entity_id'] as num?)?.toInt() ?? 0,
      titleAr: doc['title_ar']?.toString() ?? '',
      titleEn: doc['title_en']?.toString() ?? '',
      summaryAr: doc['summary_ar']?.toString() ?? '',
      summaryEn: doc['summary_en']?.toString() ?? '',
      evidenceLevel: json['evidence_level']?.toString() ?? 'provenance_only',
      resolvedCitations: (json['resolved_citations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiCitation.fromJson)
              .toList() ??
          const [],
      provenance: json['provenance'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['provenance'] as Map<String, dynamic>)
          : null,
      relations: (json['relations'] as List?)
              ?.whereType<Map<String, dynamic>>()
              .map(AiDocumentRelation.fromJson)
              .toList() ??
          const [],
    );
  }
}

class AiChatMessage {
  const AiChatMessage({
    required this.id,
    required this.role,
    required this.kind,
    required this.text,
    required this.timestamp,
    this.isOfflineFallback = false,
    this.fallbackErrorKind,
    this.fallbackNotice,
    this.hits = const [],
    this.citations = const [],
    this.followUps = const [],
    this.imageBytes,
    this.imageName,
    this.imageResponse,
    this.errorDetail,
  });

  final String id;
  final AiMessageRole role;
  final AiMessageKind kind;
  final String text;
  final DateTime timestamp;
  final bool isOfflineFallback;
  final String? fallbackErrorKind;
  final String? fallbackNotice;
  final List<AiSearchHit> hits;
  final List<AiCitation> citations;
  final List<String> followUps;
  final Uint8List? imageBytes;
  final String? imageName;
  final AiImageMatchResponse? imageResponse;
  final String? errorDetail;
}
