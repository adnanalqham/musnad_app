abstract final class AppConstants {
  static const String databaseAssetPath = 'assets/database/musnad.db';
  static const String databaseFileName = 'musnad_offline.db';
  static const int expectedSchemaVersion = 1;

  static const String brandLogoPng = 'assets/images/brand/logo.png';
  static const String brandLogoWebp = 'assets/images/brand/logo.webp';

  // Supported saved/searchable entity types
  static const String entityCivilization = 'civilization';
  static const String entitySite = 'site';
  static const String entityArticle = 'article';
  static const String entityBook = 'book';
  static const String entityInscription = 'inscription';
  static const String entityFigure = 'figure';
  static const String entityArtifact = 'artifact';

  // Polymorphic source_citations.citable_type values (preserved verbatim from Laravel)
  static const String citableCivilization = r'App\Models\Civilization';
  static const String citableSite = r'App\Models\HistoricalSite';
  static const String citableArticle = r'App\Models\Article';
  static const String citableBook = r'App\Models\Book';
  static const String citableInscription = r'App\Models\Inscription';
  static const String citableFigure = r'App\Models\HistoricalFigure';

  // Site type labels matching Laravel HistoricalSite::SITE_TYPES
  static const Map<String, Map<String, String>> siteTypeLabels = {
    'temple': {'ar': 'معبد', 'en': 'Temple'},
    'ancient_city': {'ar': 'مدينة قديمة', 'en': 'Ancient City'},
    'water_dam': {'ar': 'سد أو منشأة مائية', 'en': 'Dam & Water System'},
    'royal_complex': {'ar': 'منشأة ملكية', 'en': 'Royal Complex'},
    'rock_inscription': {'ar': 'نقش صخري', 'en': 'Rock Inscription'},
    'museum_collection': {'ar': 'متحف أو مجموعة أثرية', 'en': 'Museum & Collection'},
  };

  // Book availability labels matching Laravel Book::AVAILABILITY
  static const Map<String, Map<String, String>> bookAvailabilityLabels = {
    'purchase': {'ar': 'شراء', 'en': 'Purchase'},
    'borrow': {'ar': 'استعارة', 'en': 'Library Loan'},
    'preview': {'ar': 'معاينة', 'en': 'Preview'},
    'open_reading': {'ar': 'قراءة مفتوحة', 'en': 'Open Reading'},
    'bibliographic_only': {'ar': 'بيانات ببليوغرافية فقط', 'en': 'Bibliographic Record'},
  };

  // Book link type labels
  static const Map<String, Map<String, String>> bookLinkTypeLabels = {
    'open_reading': {'ar': 'قراءة مفتوحة', 'en': 'Open Reading'},
    'publisher': {'ar': 'الناشر الرسمي', 'en': 'Official Publisher'},
    'catalog': {'ar': 'فهرس أكاديمي', 'en': 'Academic Catalog'},
    'library': {'ar': 'فهرس مكتبة', 'en': 'Library Catalog'},
    'preview': {'ar': 'معاينة قانونية', 'en': 'Legal Preview'},
  };

  // Source type labels
  static const Map<String, Map<String, String>> sourceTypeLabels = {
    'book': {'ar': 'كتاب', 'en': 'Book'},
    'journal': {'ar': 'مقال علمي', 'en': 'Journal Article'},
    'inscription_corpus': {'ar': 'مدونة نقوش', 'en': 'Inscription Corpus'},
    'archive': {'ar': 'أرشيف متحفي', 'en': 'Museum Archive'},
  };

  static String formatPeriodPartAr(String label) {
    final trimmed = label.trim();
    if (trimmed.isEmpty) return '';
    const map = {
      '1st c. BCE': 'القرن الأول ق.م',
      '2nd c. BCE': 'القرن الثاني ق.م',
      '3rd c. BCE': 'القرن الثالث ق.م',
      '4th c. BCE': 'القرن الرابع ق.م',
      '5th c. BCE': 'القرن الخامس ق.م',
      '6th c. BCE': 'القرن السادس ق.م',
      '7th c. BCE': 'القرن السابع ق.م',
      '8th c. BCE': 'القرن الثامن ق.م',
      '9th c. BCE': 'القرن التاسع ق.م',
      '10th c. BCE': 'القرن العاشر ق.م',
      '1st c. CE': 'القرن الأول م',
      '2nd c. CE': 'القرن الثاني م',
      '3rd c. CE': 'القرن الثالث م',
      '4th c. CE': 'القرن الرابع م',
      '5th c. CE': 'القرن الخامس م',
      '6th c. CE': 'القرن السادس م',
      '7th c. CE': 'القرن السابع م',
    };
    if (map.containsKey(trimmed)) return map[trimmed]!;
    final rx = RegExp(r'^(\d+)(?:st|nd|rd|th)\s+c\.\s*(BCE|CE)$', caseSensitive: false);
    final m = rx.firstMatch(trimmed);
    if (m != null) {
      final era = m.group(2)!.toUpperCase() == 'BCE' ? 'ق.م' : 'م';
      return 'القرن ${m.group(1)} $era';
    }
    return trimmed;
  }

  static String siteTypeLabel(String type, String locale) =>
      siteTypeLabels[type]?[locale] ?? type;

  static String availabilityLabel(String type, String locale) =>
      bookAvailabilityLabels[type]?[locale] ?? type;

  static String bookLinkTypeLabel(String type, String locale) =>
      bookLinkTypeLabels[type]?[locale] ?? type;

  static String sourceTypeLabel(String type, String locale) =>
      sourceTypeLabels[type]?[locale] ?? type;

  static bool containsArabic(String value) =>
      RegExp(r'[\u0600-\u06FF]').hasMatch(value);
}
