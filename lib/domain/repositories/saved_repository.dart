import '../entities/article_and_saved.dart';

abstract interface class SavedRepository {
  Future<Set<String>> getFavoriteKeys();
  Future<bool> isFavorite(String entityType, int entityId);
  Future<bool> toggleFavorite(String entityType, int entityId);
  Future<List<SavedFavorite>> getFavorites({String? entityType});

  Future<Map<String, SavedBookmark>> getBookmarkMap();
  Future<SavedBookmark?> getBookmark(String entityType, int entityId);
  Future<void> saveBookmark({
    required String entityType,
    required int entityId,
    required String tag,
    required String note,
  });
  Future<void> removeBookmark(String entityType, int entityId);
  Future<List<SavedBookmark>> getBookmarks({String? tag});
  Future<List<String>> getBookmarkTags();

  Future<String?> getPreference(String key);
  Future<void> setPreference(String key, String value);
}
