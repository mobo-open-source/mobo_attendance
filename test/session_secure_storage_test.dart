import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/odoo_server_database.dart';
import 'package:mobo_attendance/CommonWidgets/core/security/secure_storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('setSessionId stores it securely and leaves nothing in prefs', () async {
    SharedPreferences.setMockInitialValues({'sessionId': 'old-plain'});
    await SessionSecureStorage.setSessionId('abc123');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('sessionId'), isFalse);
    expect(await SessionSecureStorage.getSessionId(), 'abc123');
  });

  test('a plaintext session id from an older build is migrated', () async {
    SharedPreferences.setMockInitialValues({'sessionId': 'legacy-id'});

    expect(await SessionSecureStorage.getSessionId(), 'legacy-id');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('sessionId'), isFalse);
    // Still readable afterwards, now from secure storage.
    expect(await SessionSecureStorage.getSessionId(), 'legacy-id');
  });

  test('account session ids are kept out of the stored account map', () async {
    final account = {
      'userLogin': 'a@b.com',
      'url': 'https://x.com',
      'database': 'db',
      'sessionId': 'secret',
    };

    final stored = await SessionSecureStorage.detachAccountSession(account);
    expect(stored.containsKey('sessionId'), isFalse);

    final restored = [Map<String, dynamic>.from(stored)];
    await SessionSecureStorage.attachAccountSessions(restored);
    expect(restored.single['sessionId'], 'secret');
  });

  test('plaintext account session ids are moved to secure storage', () async {
    final accounts = [
      {
        'userLogin': 'a@b.com',
        'url': 'https://x.com',
        'database': 'db',
        'sessionId': 'plain',
      },
    ];
    final migrated = await SessionSecureStorage.attachAccountSessions(accounts);
    expect(migrated, isTrue);

    final reloaded = <Map<String, dynamic>>[
      {'userLogin': 'a@b.com', 'url': 'https://x.com', 'database': 'db'},
    ];
    await SessionSecureStorage.attachAccountSessions(reloaded);
    expect(reloaded.single['sessionId'], 'plain');
  });

  test('logout wipe removes the current and account session ids', () async {
    await SessionSecureStorage.setSessionId('abc');
    await SessionSecureStorage.detachAccountSession({
      'userLogin': 'a@b.com',
      'url': 'u',
      'database': 'd',
      'sessionId': 'acct',
    });

    final prefs = await SharedPreferences.getInstance();
    await OdooServerDatabase.clearPreferencesKeepingDatabases(prefs);

    expect(await SessionSecureStorage.getSessionId(), isNull);
    final probe = <Map<String, dynamic>>[
      {'userLogin': 'a@b.com', 'url': 'u', 'database': 'd'},
    ];
    await SessionSecureStorage.attachAccountSessions(probe);
    expect(probe.single['sessionId'], isNull);
  });
}
