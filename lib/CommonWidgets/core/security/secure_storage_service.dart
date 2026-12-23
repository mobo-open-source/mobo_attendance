import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Provides secure storage operations for saving and retrieving user passwords.
///
/// Uses platform secure storage:
/// - Android: EncryptedSharedPreferences
/// - iOS: Keychain (first unlock of device)
class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  /// Generates a unique key for storing password based on
  /// server URL, database name, and username.
  static String _passwordKey(String url, String database, String username) {
    return 'odoo_pass_${url}_$database}_${username}';
  }

  /// Saves password securely for given server, database and user.
  Future<void> savePassword({
    required String url,
    required String database,
    required String username,
    required String password,
  }) async {
    final key = _passwordKey(url, database, username);
    await _storage.write(key: key, value: password);
  }

  /// Retrieves stored password if available, otherwise returns null.
  Future<String?> getPassword({
    required String url,
    required String database,
    required String username,
  }) async {
    final key = _passwordKey(url, database, username);
    return await _storage.read(key: key);
  }

  /// Looks up a password trying each of [usernames] and common URL spellings
  /// (trailing slash, with/without protocol) — accounts saved by older
  /// builds or via different login flows may use a slightly different key.
  Future<String?> findPassword({
    required String url,
    required String database,
    required List<String> usernames,
  }) async {
    final trimmed = url.trim().replaceAll(RegExp(r'/+$'), '');
    final bare = trimmed.replaceFirst(RegExp(r'^https?://'), '');
    final urls = <String>{
      url,
      trimmed,
      '$trimmed/',
      bare,
      'https://$bare',
      'http://$bare',
    };
    for (final name
        in usernames.map((u) => u.trim()).where((u) => u.isNotEmpty).toSet()) {
      for (final u in urls) {
        final value = await getPassword(
          url: u,
          database: database,
          username: name,
        );
        if (value != null && value.isNotEmpty) return value;
      }
    }
    return null;
  }

  /// Deletes stored password for specific server, database and user.
  Future<void> deletePassword({
    required String url,
    required String database,
    required String username,
  }) async {
    final key = _passwordKey(url, database, username);
    await _storage.delete(key: key);
  }

  /// Deletes all stored passwords from secure storage.
  Future<void> deleteAllPasswords() async {
    await _storage.deleteAll();
  }
}

/// Keeps Odoo session IDs in the platform's secure storage (Android
/// EncryptedSharedPreferences / iOS Keychain) instead of plain
/// SharedPreferences.
///
/// Covers both the current session and the session ID kept for each saved
/// account. Values left in plaintext by older builds are moved here the first
/// time they are read, and the plaintext copy is deleted.
class SessionSecureStorage {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  static const _currentKey = 'session_id';
  static const _legacyPrefsKey = 'sessionId';
  static const _accountPrefix = 'account_session_id|';

  /// Current session ID, or null when there is none.
  static Future<String?> getSessionId() async {
    final secure = await _storage.read(key: _currentKey);
    if (secure != null && secure.isNotEmpty) return secure;

    // Migrate a plaintext value written by an older build.
    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(_legacyPrefsKey);
    if (legacy != null && legacy.isNotEmpty) {
      await _storage.write(key: _currentKey, value: legacy);
      await prefs.remove(_legacyPrefsKey);
      return legacy;
    }
    return null;
  }

  /// Stores the current session ID securely and removes any plaintext copy.
  static Future<void> setSessionId(String sessionId) async {
    await _storage.write(key: _currentKey, value: sessionId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_legacyPrefsKey);
  }

  static Future<void> clearSessionId() async {
    await _storage.delete(key: _currentKey);
  }

  static String _accountKey(String? url, String? database, String? login) =>
      '$_accountPrefix${url ?? ''}|${database ?? ''}|${login ?? ''}';

  /// Moves `sessionId` out of an account map into secure storage and returns
  /// the map without it (this is what gets written to SharedPreferences).
  static Future<Map<String, dynamic>> detachAccountSession(
    Map<String, dynamic> account,
  ) async {
    final copy = Map<String, dynamic>.from(account);
    final id = copy.remove('sessionId');
    if (id is String && id.isNotEmpty) {
      await _storage.write(
        key: _accountKey(
          copy['url']?.toString(),
          copy['database']?.toString(),
          copy['userLogin']?.toString(),
        ),
        value: id,
      );
    }
    return copy;
  }

  /// Puts each account's session ID back into its map for the app to use.
  /// Returns true when it also found plaintext IDs from an older build and
  /// moved them to secure storage (the caller should then re-save the list).
  static Future<bool> attachAccountSessions(
    List<Map<String, dynamic>> accounts,
  ) async {
    var migrated = false;
    for (final account in accounts) {
      final legacy = account['sessionId'];
      final key = _accountKey(
        account['url']?.toString(),
        account['database']?.toString(),
        account['userLogin']?.toString(),
      );
      if (legacy is String && legacy.isNotEmpty) {
        await _storage.write(key: key, value: legacy);
        migrated = true;
      } else {
        account['sessionId'] = await _storage.read(key: key);
      }
    }
    return migrated;
  }

  static Future<void> removeAccountSession({
    required String? url,
    required String? database,
    required String? login,
  }) => _storage.delete(key: _accountKey(url, database, login));

  /// Deletes the current and every saved account's session ID.
  static Future<void> clearAll() async {
    final all = await _storage.readAll();
    for (final key in all.keys.toList()) {
      if (key == _currentKey || key.startsWith(_accountPrefix)) {
        await _storage.delete(key: key);
      }
    }
  }
}
