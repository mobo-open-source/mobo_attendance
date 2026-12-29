import 'package:flutter/foundation.dart';

import '../../../Profile/settings/services/settings_storage_service.dart';

/// Handles app language state and cached translations.
///
/// NOTE: on-device ML Kit translation was removed (ML Kit has no iOS
/// simulator support). Text is returned untranslated unless cached.
///
/// Features:
/// • On-device translation (no internet required after model download)
/// • Local caching for faster repeated translations
/// • Persistent cache storage per language
/// • Preload support for bulk translation
///
/// Default language → English
class LanguageProvider with ChangeNotifier {
  /// Current language code (ex: en, ar, hi)
  String _currentCode = 'en';

  /// Indicates translation model is initializing / downloading
  bool _isInitializing = false;

  /// In-memory translation cache
  final Map<String, String> _cache = {};

  String get currentCode => _currentCode;

  bool get isInitializing => _isInitializing;

  /// Preloads translations into cache.
  ///
  /// Useful when:
  /// • Opening new screen
  /// • Bulk translating UI labels
  Future<void> preload(List<String> texts) async {
    // No translation engine available; nothing to preload.
  }

  /// Returns cached translation if available.
  ///
  /// Fallback → Original key text
  String? getCached(String key) {
    final v = _cache[key];
    if (v == null || v.trim().isEmpty) return key;
    return v;
  }

  /// Initializes translator for given language code.
  ///
  /// Steps:
  /// • Checks if model exists
  /// • Downloads if missing
  /// • Creates translator instance
  /// • Loads local cache
  Future<bool> initializeTranslator(String targetCode) async {
    if (targetCode == _currentCode) return true;

    _isInitializing = true;
    notifyListeners();

    _currentCode = targetCode.split('_').first;
    await _loadLocalCache();
    _isInitializing = false;
    notifyListeners();
    return true;
  }

  /// Translates given English text.
  ///
  /// Flow:
  /// • If English → return original
  /// • If cached → return cached
  /// • Else → translate and cache result
  Future<String> translate(String english) async {
    if (_currentCode == 'en') return english;
    return _cache[english] ?? english;
  }

  /// Clears current language translation cache.
  Future<void> clearCache() async {
    _cache.clear();
    final storage = SettingsStorageService();
    await storage.setJson(_cacheKey(_currentCode), {});
  }

  @override
  void dispose() {
    super.dispose();
  }

  /// Cache storage key generator per language
  static String _cacheKey(String code) => 'translation_cache_$code';

  /// Loads translation cache from local storage
  Future<void> _loadLocalCache() async {
    final storage = SettingsStorageService();
    final local = await storage.getJson(_cacheKey(_currentCode));

    if (local != null) {
      _cache
        ..clear()
        ..addAll(local.map((k, v) => MapEntry(k, v.toString())));
    }
  }

  /// Saves translation cache to local storage
  Future<void> _saveLocalCache() async {
    final storage = SettingsStorageService();
    await storage.setJson(_cacheKey(_currentCode), _cache);
  }
}
