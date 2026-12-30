class MediaAsset {
  const MediaAsset({
    required this.id,
    required this.uuid,
    required this.titleAr,
    required this.titleEn,
    required this.path,
    this.webpPath,
    this.thumbPath,
    required this.assetPath,
    required this.thumbAssetPath,
    required this.isDirectlyLinked,
    required this.mimeType,
    required this.fileSize,
    this.width,
    this.height,
    this.sourceUrl,
    this.sourceInstitution,
    this.creator,
    this.licenseName,
    this.licenseUrl,
    this.attributionText,
    this.accessedAt,
    this.altAr,
    this.altEn,
    this.captionAr,
    this.captionEn,
    this.locationNote,
    required this.isDocumentary,
    required this.isAiGenerated,
  });

  final int id;
  final String uuid;
  final String titleAr;
  final String titleEn;
  final String path;
  final String? webpPath;
  final String? thumbPath;
  final String assetPath;
  final String thumbAssetPath;
  final bool isDirectlyLinked;
  final String mimeType;
  final int fileSize;
  final int? width;
  final int? height;
  final String? sourceUrl;
  final String? sourceInstitution;
  final String? creator;
  final String? licenseName;
  final String? licenseUrl;
  final String? attributionText;
  final String? accessedAt;
  final String? altAr;
  final String? altEn;
  final String? captionAr;
  final String? captionEn;
  final String? locationNote;
  final bool isDocumentary;
  final bool isAiGenerated;

  String localizedTitle(String locale) => locale == 'en' ? titleEn : titleAr;

  String localizedAlt(String locale) =>
      locale == 'en' ? (altEn ?? titleEn) : (altAr ?? titleAr);

  String? localizedCaption(String locale) =>
      locale == 'en' ? captionEn : captionAr;

  String get creditLine {
    final who = (creator != null && creator!.trim().isNotEmpty)
        ? creator!.trim()
        : (sourceInstitution ?? '');
    if (licenseName != null && licenseName!.trim().isNotEmpty) {
      return who.isNotEmpty ? '$who · $licenseName' : licenseName!;
    }
    return who;
  }

  double? get aspectRatio =>
      (width != null && height != null && height! > 0) ? width! / height! : null;
}
