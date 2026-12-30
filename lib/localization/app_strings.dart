/// Centralized Arabic RTL & English LTR UI copy for MUSNAD Mobile.
/// Zero emojis, calm editorial museum register matching DESIGN.md.
class AppStrings {
  const AppStrings(this.locale);
  final String locale;

  bool get isEn => locale == 'en';
  bool get isAr => !isEn;

  String pick(String ar, String en) => isEn ? en : ar;

  // Brand
  String get appName => pick('مُسند', 'MUSNAD');
  String get appTagline => pick(
        'الأرشيف الرقمي لتاريخ اليمن القديم',
        'Digital Archive of Ancient Yemen',
      );
  String get offlineBadge => pick('يعمل دون إنترنت', 'Offline Ready');

  // Navigation
  String get navHome => pick('الرئيسية', 'Home');
  String get navExplore => pick('استكشف', 'Explore');
  String get navAssistant => pick('المساعد', 'Assistant');
  String get navMusnad => pick('المسند', 'Musnad');
  String get navLibrary => pick('المكتبة', 'Library');
  String get navSaved => pick('المحفوظات', 'Saved');
  String get navAccount => pick('حسابي', 'Account');

  // Sections & Links
  String get civilizations => pick('الحضارات', 'Civilizations');
  String get sites => pick('المواقع الأثرية', 'Archaeological Sites');
  String get mapAtlas => pick('الأطلس الجغرافي', 'Archaeological Atlas');
  String get gallery => pick('معرض القطع الأثرية', 'Artifact Gallery');
  String get journal => pick('المدونة', 'Journal');
  String get search => pick('بحث محلي', 'Local Search');
  String get favorites => pick('المفضلة', 'Favorites');
  String get bookmarks => pick('العلامات والملاحظات', 'Bookmarks & Notes');
  String get all => pick('الكل', 'All');
  String get resetFilters => pick('إعادة ضبط', 'Reset');
  String get noResults => pick('لا توجد نتائج مطابقة', 'No matching records');
  String get tryDifferentFilter => pick(
        'جرّب كلمة بحث أخرى أو أعد ضبط المرشحات.',
        'Try another query or reset the active filters.',
      );

  // Common actions
  String get inspect => pick('معاينة', 'Inspect');
  String get details => pick('التفاصيل', 'Details');
  String get dossier => pick('الملف', 'Dossier');
  String get readMore => pick('قراءة كاملة', 'Read full essay');
  String get viewAll => pick('عرض الكل', 'View all');
  String get openMap => pick('فتح الخريطة', 'Open atlas');
  String get listView => pick('قائمة', 'List');
  String get atlasView => pick('خريطة', 'Atlas');
  String get switchLangLabel => pick('EN', 'عر');
  String get switchLangTooltip =>
      pick('Switch to English', 'التبديل إلى العربية');

  // Provenance & Citations
  String get sourcesAndCitations =>
      pick('المصادر والاستشهادات', 'Sources & Citations');
  String get provenance => pick('بيانات المصدر والترخيص', 'Provenance & License');
  String get creator => pick('المصور / الجهة', 'Creator / Institution');
  String get license => pick('الترخيص', 'License');
  String get originalSource => pick('المصدر الأصلي', 'Original source');
  String get accessedAt => pick('تاريخ التوثيق', 'Accessed');
  String get approximate => pick('تاريخ تقريبي', 'Approximate range');
  String get photoCreditNote => pick(
        'صور أرشيفية حقيقية موثقة ومرفقة محلياً دون قصّ للقطع الأثرية أو النقوش.',
        'Authenticated documentary plates bundled offline without cropping artifacts.',
      );

  // Favorites & Bookmarks
  String get addToFavorites => pick('إضافة للمفضلة', 'Add to favorites');
  String get removeFromFavorites =>
      pick('إزالة من المفضلة', 'Remove from favorites');
  String get savedToFavorites =>
      pick('تم الحفظ في المفضلة محلياً', 'Saved to local favorites');
  String get removedFromFavorites =>
      pick('تمت الإزالة من المفضلة', 'Removed from favorites');
  String get addBookmark => pick('وضع علامة', 'Bookmark');
  String get editBookmark => pick('تعديل العلامة', 'Edit bookmark');
  String get removeBookmark => pick('حذف العلامة', 'Remove bookmark');
  String get bookmarkTag => pick('وسم العلامة', 'Tag');
  String get bookmarkNote => pick('ملاحظة شخصية', 'Personal note');
  String get save => pick('حفظ', 'Save');
  String get cancel => pick('إلغاء', 'Cancel');
  String get emptySavedTitle =>
      pick('لا توجد عناصر محفوظة بعد', 'No saved items yet');
  String get emptySavedBody => pick(
        'احفظ الحضارات والمواقع والنقوش والكتب والمقالات لتعود إليها بسرعة دون إنترنت.',
        'Save civilizations, sites, inscriptions, books, and essays for quick offline access.',
      );

  // Drawer / Static Pages
  String get drawerInfoTitle => pick('حول الأرشيف والسياسات', 'Archive & Policies');
  String get pageAbout => pick('عن منصة مُسند', 'About MUSNAD');
  String get pageAncientYemen =>
      pick('مدخل إلى اليمن القديم', 'About Ancient Yemen');
  String get pageMethodology =>
      pick('منهجية التوثيق والتحرير', 'Documentation Methodology');
  String get pageCredits =>
      pick('حقوق الصور والتراخيص', 'Image Credits & Licensing');
  String get pagePrivacy => pick('سياسة الخصوصية', 'Privacy Policy');
  String get pageTerms => pick('شروط الاستخدام', 'Terms of Use');

  // Entity type labels
  String entityTypeLabel(String type) {
    return switch (type) {
      'civilization' => pick('حضارة', 'Civilization'),
      'site' => pick('موقع أثري', 'Site'),
      'article' => pick('مقال', 'Article'),
      'book' => pick('كتاب', 'Book'),
      'inscription' => pick('نقش مسندي', 'Inscription'),
      'figure' => pick('شخصية تاريخية', 'Figure'),
      'artifact' => pick('قطعة أثرية', 'Artifact'),
      _ => type,
    };
  }
}
