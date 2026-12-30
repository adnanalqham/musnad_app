import 'package:flutter/material.dart';
import '../domain/repositories/saved_repository.dart';

/// Persists Light (Ivory) / Dark (Obsidian) appearance in SQLite `app_preferences`.
class AppThemeController extends ChangeNotifier {
  AppThemeController(this._savedRepository, {String initialMode = 'light'})
      : _themeMode = initialMode == 'dark' ? ThemeMode.dark : ThemeMode.light;

  static const String prefKey = 'theme_mode';
  final SavedRepository _savedRepository;
  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> setDark(bool dark) async {
    final next = dark ? ThemeMode.dark : ThemeMode.light;
    if (next == _themeMode) return;
    _themeMode = next;
    notifyListeners();
    await _savedRepository.setPreference(prefKey, dark ? 'dark' : 'light');
  }
}
