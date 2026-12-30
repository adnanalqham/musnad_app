import 'package:flutter/foundation.dart';
import '../domain/repositories/saved_repository.dart';

/// Persists active app locale ('ar' or 'en') locally inside SQLite.
class AppLocaleController extends ChangeNotifier {
  AppLocaleController(this._savedRepository, {String initialLocale = 'ar'})
      : _locale = initialLocale == 'en' ? 'en' : 'ar';

  final SavedRepository _savedRepository;
  String _locale;

  String get localeCode => _locale;
  bool get isArabic => _locale == 'ar';
  bool get isEnglish => _locale == 'en';

  Future<void> setLocale(String code) async {
    final normalized = code == 'en' ? 'en' : 'ar';
    if (normalized == _locale) return;
    _locale = normalized;
    notifyListeners();
    await _savedRepository.setPreference('locale', normalized);
  }

  Future<void> toggleLocale() => setLocale(_locale == 'ar' ? 'en' : 'ar');
}
