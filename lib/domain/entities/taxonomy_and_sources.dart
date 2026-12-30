class Category {
  const Category({
    required this.id,
    required this.scope,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
    this.descriptionAr,
    this.descriptionEn,
    this.parentId,
    required this.sortOrder,
  });

  final int id;
  final String scope;
  final String slug;
  final String nameAr;
  final String nameEn;
  final String? descriptionAr;
  final String? descriptionEn;
  final int? parentId;
  final int sortOrder;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
}

class TagItem {
  const TagItem({
    required this.id,
    required this.slug,
    required this.nameAr,
    required this.nameEn,
  });

  final int id;
  final String slug;
  final String nameAr;
  final String nameEn;

  String localizedName(String locale) => locale == 'en' ? nameEn : nameAr;
}

class SourceRecord {
  const SourceRecord({
    required this.id,
    required this.slug,
    required this.title,
    required this.authorOrInstitution,
    this.year,
    required this.sourceType,
    this.publisher,
    this.isbnOrDoi,
    this.url,
    this.accessedAt,
    this.notesAr,
    this.notesEn,
    required this.isVerified,
  });

  final int id;
  final String slug;
  final String title;
  final String authorOrInstitution;
  final String? year;
  final String sourceType;
  final String? publisher;
  final String? isbnOrDoi;
  final String? url;
  final String? accessedAt;
  final String? notesAr;
  final String? notesEn;
  final bool isVerified;

  String? localizedNotes(String locale) => locale == 'en' ? notesEn : notesAr;
}

class SourceCitation {
  const SourceCitation({
    required this.id,
    required this.sourceId,
    required this.citableType,
    required this.citableId,
    this.locator,
    this.noteAr,
    this.noteEn,
    required this.sortOrder,
    required this.source,
  });

  final int id;
  final int sourceId;
  final String citableType;
  final int citableId;
  final String? locator;
  final String? noteAr;
  final String? noteEn;
  final int sortOrder;
  final SourceRecord source;

  String? localizedNote(String locale) => locale == 'en' ? noteEn : noteAr;
}
