import 'package:flutter/foundation.dart';
import '../domain/entities/article_and_saved.dart';
import '../domain/repositories/saved_repository.dart';

/// Reactive controller wrapping local SQLite favorites & tagged bookmarks.
class SavedController extends ChangeNotifier {
  SavedController(this._repo);

  final SavedRepository _repo;

  Set<String> _favoriteKeys = {};
  Map<String, SavedBookmark> _bookmarkMap = {};
  List<SavedFavorite> _favorites = [];
  List<SavedBookmark> _bookmarks = [];
  List<String> _tags = [];
  bool _loaded = false;

  bool get loaded => _loaded;
  List<SavedFavorite> get favorites => _favorites;
  List<SavedBookmark> get bookmarks => _bookmarks;
  List<String> get tags => _tags;

  String _key(String type, int id) => '$type:$id';

  bool isFavorite(String type, int id) => _favoriteKeys.contains(_key(type, id));

  SavedBookmark? bookmarkFor(String type, int id) => _bookmarkMap[_key(type, id)];

  bool isBookmarked(String type, int id) => _bookmarkMap.containsKey(_key(type, id));

  Future<void> refresh() async {
    _favoriteKeys = await _repo.getFavoriteKeys();
    _bookmarkMap = await _repo.getBookmarkMap();
    _favorites = await _repo.getFavorites();
    _bookmarks = await _repo.getBookmarks();
    _tags = await _repo.getBookmarkTags();
    _loaded = true;
    notifyListeners();
  }

  Future<bool> toggleFavorite(String type, int id) async {
    final added = await _repo.toggleFavorite(type, id);
    await refresh();
    return added;
  }

  Future<void> saveBookmark({
    required String type,
    required int id,
    required String tag,
    required String note,
  }) async {
    await _repo.saveBookmark(
      entityType: type,
      entityId: id,
      tag: tag,
      note: note,
    );
    await refresh();
  }

  Future<void> removeBookmark(String type, int id) async {
    await _repo.removeBookmark(type, id);
    await refresh();
  }
}
