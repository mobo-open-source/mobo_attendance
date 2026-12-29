import 'dart:async';
import 'dart:convert';
import 'package:odoo_rpc/odoo_rpc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../LoginPages/credetials/services/auth_service.dart';
import '../../../../LoginPages/credetials/services/storage_service.dart';
import '../../../../LoginPages/login/models/session_model.dart';
import '../../security/secure_storage_service.dart';
import '../../navigation/global_keys.dart';
import '../../network/odoo_server_database.dart';
import '../../network/odoo_session_service.dart';
import '../../network/user_agent_http_client.dart';
import '../services/connectivity_service.dart';

/// Thrown after Odoo has ended the signed-in session (the user logged the
/// device out in Odoo, changed the password, or the server moved to another
/// database). The app has already signed out and opened the login screen.
class SessionEndedException implements Exception {
  const SessionEndedException();

  static const message = 'Your session has expired. Please sign in again.';

  @override
  String toString() => 'SessionEndedException: $message';
}

/// Central manager for Odoo session lifecycle and RPC safety handling.
///
/// Handles:
/// - Login & session persistence
/// - Session caching & refresh
/// - Odoo client lifecycle
/// - Company context injection
/// - Safe RPC calls with auto re-authentication
class CompanySessionManager {
  static OdooClient? _client;
  static SessionModel? _cachedSession;

  /// Prevents parallel refresh calls.
  static bool _isRefreshing = false;

  /// Last successful authentication time.
  static DateTime? _lastAuthTime;

  /// Duration for which cached client/session is considered valid.
  static const Duration _sessionCacheValidDuration = Duration(minutes: 5);

  /// Optional listener for session updates (UI refresh / state sync).
  static Function(SessionModel)? _onSessionUpdated;

  /// Register listener to be notified when session changes.
  static void registerSessionListener(Function(SessionModel) callback) {
    _onSessionUpdated = callback;
  }

  /// Detects whether an error is authentication/session related.
  static bool _isAuthError(Object e) {
    if (e is OdooSessionExpiredException) return true;
    final errorStr = e.toString().toLowerCase();
    // When the Odoo session has expired the server answers the JSON-RPC call
    // with the HTML login page, which surfaces as a FormatException while the
    // response is parsed. Treat that like an auth error so we log in again
    // and retry instead of failing the screen (and emptying the companies).
    // HTML (or anything else that is not JSON) where JSON was expected: a
    // dead session, a moved database, or a proxy error page. The caller asks
    // Odoo directly before signing anyone out.
    if (e is FormatException) return true;
    return errorStr.contains('401') ||
        errorStr.contains('unauthorized') ||
        errorStr.contains('access denied') ||
        errorStr.contains('invalid session') ||
        errorStr.contains('session expired') ||
        errorStr.contains('authentication') ||
        errorStr.contains('forbidden') ||
        errorStr.contains('403');
  }

  /// Forces reload of session from SharedPreferences.
  static Future<void> forceRefreshFromPrefs() async {
    _cachedSession = null;
    await getCurrentSession();
  }

  /// Returns cached session or loads from local storage.
  static Future<SessionModel?> getCurrentSession() async {
    if (_cachedSession != null) return _cachedSession;

    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    if (!isLoggedIn) return null;

    final String? sessionId = await SessionSecureStorage.getSessionId();
    final int? userId = prefs.getInt('userId');
    final String? url = prefs.getString('url');

    if (sessionId == null ||
        sessionId.isEmpty ||
        userId == null ||
        url == null ||
        url.isEmpty) {
      return null;
    }

    /// Convert stored allowed company ids (string list) to int list.
    final List<String> allowedRaw =
        prefs.getStringList('allowed_company_ids') ?? [];
    final List<int> allowedCompanyIds = allowedRaw
        .map((e) => int.tryParse(e) ?? 0)
        .where((e) => e > 0)
        .toList();

    final session = SessionModel(
      sessionId: sessionId,
      userName: prefs.getString('userName'),
      userLogin: prefs.getString('userLogin'),
      userId: userId,
      serverVersion: prefs.getString('serverVersion'),
      userLang: prefs.getString('userLang'),
      partnerId: prefs.getInt('partnerId'),
      userTimezone: prefs.getString('userTimezone'),
      companyId: prefs.getInt('companyId'),
      companyName: prefs.getString('company_name'),
      isSystem: prefs.getBool('isSystem') ?? false,
      version: prefs.getInt('version'),
      allowedCompanyIds: allowedCompanyIds,
    );

    _cachedSession = session;

    /// Update connectivity monitoring with current server.
    ConnectivityService.instance.setCurrentServerUrl(url);
    return session;
  }

  /// Returns whether login state exists locally.
  static Future<bool> isSessionValid() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') ?? false;
  }

  /// Notifies listeners after session creation/update.
  static Future<void> notifySessionCreated() async {
    await forceRefreshFromPrefs();
    final session = await getCurrentSession();
    if (session != null) {
      _onSessionUpdated?.call(session);
    }
  }

  /// Initializes session from browser session cookie.
  static Future<void> loginFromBrowserSession({
    required String sessionId,
    required String url,
    required String database,
    required Map<String, dynamic> sessionInfo,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    /// Persist session basics.
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('url', url);
    await prefs.setString('database', database);
    await SessionSecureStorage.setSessionId(sessionId);

    /// Persist user/session metadata.
    await prefs.setInt('userId', sessionInfo['uid']);
    await prefs.setString('userName', sessionInfo['name']);
    await prefs.setString('userLogin', sessionInfo['login']);
    await prefs.setString(
      'serverVersion',
      sessionInfo['server_version'].toString(),
    );
    await prefs.setString(
      'userLang',
      sessionInfo['user_context']['lang'] ?? 'en_US',
    );
    await prefs.setString(
      'userTimezone',
      sessionInfo['user_context']['tz'] ?? 'UTC',
    );
    await prefs.setInt('partnerId', sessionInfo['partner_id']);
    await prefs.setInt('companyId', sessionInfo['company_id']);
    await prefs.setString('company_name', sessionInfo['company_name']);
    await prefs.setBool('isSystem', sessionInfo['is_system'] ?? false);

    /// Build Odoo session object.
    final odooSession = OdooSession(
      id: sessionId,
      dbName: database,
      userId: sessionInfo['uid'],
      partnerId: sessionInfo['partner_id'],
      userLogin: sessionInfo['login'],
      userName: sessionInfo['name'],
      userLang: sessionInfo['user_context']['lang'] ?? 'en_US',
      userTz: sessionInfo['user_context']['tz'] ?? 'UTC',
      isSystem: sessionInfo['is_system'] ?? false,
      serverVersion: sessionInfo['server_version'].toString(),
      companyId: sessionInfo['company_id'],
      allowedCompanies: [],
    );

    /// Reset old client before creating new one.
    _client?.close();
    _client = OdooClient(
      url,
      sessionId: odooSession,
      httpClient: UserAgentHttpClient(),
    );

    /// Cache session locally.
    _cachedSession = SessionModel(
      sessionId: sessionId,
      userId: sessionInfo['uid'],
      userName: sessionInfo['name'],
      userLogin: sessionInfo['login'],
      serverVersion: odooSession.serverVersion,
      userLang: odooSession.userLang,
      partnerId: odooSession.partnerId,
      userTimezone: odooSession.userTz,
      companyId: odooSession.companyId,
      companyName: sessionInfo['company_name'],
      isSystem: odooSession.isSystem,
    );

    _lastAuthTime = DateTime.now();
    _onSessionUpdated?.call(_cachedSession!);
  }

  /// Authenticates user and creates new session.
  static Future<bool> loginAndSaveSession({
    required String serverUrl,
    required String database,
    required String userLogin,
    required String password,
    session_Id,
    bool autoLoadCompanies = true,
  }) async {
    /// Ensure URL contains protocol.
    String normalizedUrl = serverUrl.trim();
    if (!normalizedUrl.startsWith('http://') &&
        !normalizedUrl.startsWith('https://')) {
      normalizedUrl = 'https://$normalizedUrl';
    }

    try {
      /// Validate connectivity before login attempt.
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(normalizedUrl);
    } catch (e) {
      rethrow;
    }

    final authService = AuthService();
    final SessionModel? sessionModel = await authService.authenticateOdoo(
      url: normalizedUrl,
      database: database,
      username: userLogin,
      password: password,
      sessionId: session_Id,
    );

    if (sessionModel == null) return false;

    /// Block access to expired databases.
    if (await authService.isDatabaseExpired(
      normalizedUrl,
      sessionModel.sessionId,
    )) {
      throw const DatabaseExpiredException();
    }

    /// Persist session & login state.
    final storage = StorageService();
    await storage.saveSession(sessionModel);
    await storage.saveLoginState(
      isLoggedIn: true,
      database: database,
      url: normalizedUrl,
    );

    /// Recreate Odoo client using stored values.
    final prefs = await SharedPreferences.getInstance();
    final db = prefs.getString('database') ?? '';
    final sessionId = await SessionSecureStorage.getSessionId() ?? '';
    final serverVersion = prefs.getString('serverVersion') ?? '';
    final userLang = prefs.getString('userLang') ?? '';
    final allowedCompaniesStringList =
        prefs.getStringList('allowedCompanies') ?? [];

    final allowedCompanies = allowedCompaniesStringList
        .map((jsonString) => Company.fromJson(jsonDecode(jsonString)))
        .toList();
    final session = OdooSession(
      id: sessionId,
      userId: prefs.getInt('userId') ?? 0,
      partnerId: prefs.getInt('partnerId') ?? 0,
      userLogin: prefs.getString('userLogin') ?? '',
      userName: prefs.getString('userName') ?? '',
      userLang: userLang,
      userTz: '',
      isSystem: prefs.getBool('isSystem') ?? false,
      dbName: db,
      serverVersion: serverVersion,
      companyId: prefs.getInt('companyId') ?? 1,
      allowedCompanies: allowedCompanies,
    );
    _client?.close();
    _client = null;

    _client = OdooClient(
      normalizedUrl,
      sessionId: session,
      httpClient: UserAgentHttpClient(),
    );
    _cachedSession = sessionModel;
    _lastAuthTime = DateTime.now();

    ConnectivityService.instance.setCurrentServerUrl(normalizedUrl);
    _onSessionUpdated?.call(sessionModel);

    return true;
  }

  /// Clears cached session and client instance.
  static Future<void> clearSessionCache() async {
    _cachedSession = null;
    _client?.close();
    _client = null;
    _lastAuthTime = null;
    _isRefreshing = false;
  }

  /// Restores session for selected company context.
  static Future<bool> restoreSession({required int companyId}) async {
    if (companyId <= 0) return false;

    final session = await getCurrentSession();
    if (session == null) return false;

    final url = (await SharedPreferences.getInstance()).getString('url') ?? '';
    if (url.isEmpty) return false;

    try {
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(url);

      /// Update session with new company selection.
      final updatedSession = SessionModel(
        sessionId: session.sessionId,
        userName: session.userName,
        userLogin: session.userLogin,
        userId: session.userId,
        serverVersion: session.serverVersion,
        userLang: session.userLang,
        partnerId: session.partnerId,
        userTimezone: session.userTimezone,
        companyId: companyId,
        companyName: session.companyName,
        isSystem: session.isSystem,
        version: session.version,
      );

      final prefs = await SharedPreferences.getInstance();
      final db = prefs.getString('database') ?? '';
      final sessionId = await SessionSecureStorage.getSessionId() ?? '';
      final serverVersion = prefs.getString('serverVersion') ?? '';
      final userLang = prefs.getString('userLang') ?? '';
      final allowedCompaniesStringList =
          prefs.getStringList('allowedCompanies') ?? [];

      final allowedCompanies = allowedCompaniesStringList
          .map((jsonString) => Company.fromJson(jsonDecode(jsonString)))
          .toList();
      final odooSession = OdooSession(
        id: sessionId,
        userId: prefs.getInt('userId') ?? 0,
        partnerId: prefs.getInt('partnerId') ?? 0,
        userLogin: prefs.getString('userLogin') ?? '',
        userName: prefs.getString('userName') ?? '',
        userLang: userLang,
        userTz: '',
        isSystem: prefs.getBool('isSystem') ?? false,
        dbName: db,
        serverVersion: serverVersion,
        companyId: prefs.getInt('companyId') ?? 1,
        allowedCompanies: allowedCompanies,
      );

      final OdooClient client = OdooClient(
        url,
        sessionId: odooSession,
        httpClient: UserAgentHttpClient(),
      );
      await StorageService().saveSession(updatedSession);

      _client = client;
      _cachedSession = updatedSession;
      _lastAuthTime = DateTime.now();
      ConnectivityService.instance.setCurrentServerUrl(url);
      _onSessionUpdated?.call(updatedSession);

      return true;
    } catch (e) {
      return false;
    }
  }

  /// Updates the current session with the selected company and allowed company IDs.
  /// Saves the updated session locally and refreshes cached session data.
  /// Triggers session update listeners after successful save.
  static Future<void> updateCompanySelection({
    required int companyId,
    required List<int> allowedCompanyIds,
  }) async {
    final session = await getCurrentSession();
    if (session == null) return;

    final updated = SessionModel(
      sessionId: session.sessionId,
      userName: session.userName,
      userLogin: session.userLogin,
      userId: session.userId,
      serverVersion: session.serverVersion,
      userLang: session.userLang,
      partnerId: session.partnerId,
      userTimezone: session.userTimezone,
      companyId: companyId,
      companyName: session.companyName,
      isSystem: session.isSystem,
      version: session.version,
    );

    await StorageService().saveSession(updated);
    _cachedSession = updated;
    _onSessionUpdated?.call(updated);
  }

  /// Fetches the list of companies the current user is allowed to access.
  /// Retrieves company IDs from user data and returns company details.
  /// Returns an empty list if session is invalid or API call fails.
  static Future<List<Map<String, dynamic>>> getAllowedCompaniesList() async {
    final client = await getClientEnsured();
    final session = await getCurrentSession();
    if (session == null || session.userId == null) return [];

    try {
      final result = await client.callKw({
        'model': 'res.users',
        'method': 'read',
        'args': [
          [session.userId],
          ['company_ids'],
        ],
        'kwargs': {},
      });

      if (result is List && result.isNotEmpty) {
        final companyIds =
            (result[0]['company_ids'] as List?)?.cast<int>() ?? [];
        if (companyIds.isEmpty) return [];

        final companies = await client.callKw({
          'model': 'res.company',
          'method': 'search_read',
          'args': [
            [
              ['id', 'in', companyIds],
            ],
          ],
          'kwargs': {
            'fields': ['id', 'name'],
          },
        });

        if (companies is List) {
          return companies.cast<Map<String, dynamic>>();
        }
      }
    } catch (e) {}

    return [];
  }

  /// Retrieves the currently selected company ID from session or local storage.
  /// Falls back to SharedPreferences if session value is unavailable.
  /// Returns null if no company selection is found.
  static Future<int?> getSelectedCompanyId() async {
    final session = await getCurrentSession();
    if (session?.companyId != null) {
      return session!.companyId;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getInt('selected_company_id');
    } catch (_) {
      return null;
    }
  }

  /// Retrieves allowed company IDs from session or local storage.
  /// Converts stored string values to integer IDs safely.
  /// Returns an empty list if no allowed companies are found.
  static Future<List<int>> getSelectedAllowedCompanyIds() async {
    final session = await getCurrentSession();
    if (session != null && session.allowedCompanyIds.isNotEmpty) {
      return session.allowedCompanyIds;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getStringList('selected_allowed_company_ids') ?? [];
      return raw.map((e) => int.tryParse(e) ?? -1).where((e) => e > 0).toList();
    } catch (_) {
      return [];
    }
  }

  /// Executes an RPC call while injecting company context into the request.
  /// Ensures selected and allowed company IDs are included in the payload.
  /// Uses session or stored values if company data is not explicitly provided.
  static Future<dynamic> callKwWithCompany(
    Map<String, dynamic> payload, {
    int? companyId,
    List<int>? allowedCompanyIds,
  }) async {
    final map = Map<String, dynamic>.from(payload);

    Map<String, dynamic> kwargs = {};
    final rawKwargs = map['kwargs'];
    if (rawKwargs is Map) {
      kwargs = rawKwargs.map((key, value) => MapEntry(key.toString(), value));
    }

    Map<String, dynamic> ctx = {};
    final rawCtx = kwargs['context'];
    if (rawCtx is Map) {
      ctx = rawCtx.map((key, value) => MapEntry(key.toString(), value));
    }
    int? selectedCompany = companyId;
    List<int>? allowed = allowedCompanyIds;

    if (selectedCompany == null || allowed == null) {
      final session = await getCurrentSession();
      selectedCompany ??= session?.companyId ?? await getSelectedCompanyId();
      allowed ??= session?.allowedCompanyIds.isNotEmpty == true
          ? session!.allowedCompanyIds
          : await getSelectedAllowedCompanyIds();
    }

    if (selectedCompany != null) {
      ctx['company_id'] = selectedCompany;

      // `selectedCompany` must be the FIRST id in `allowed_company_ids`:
      // Odoo derives `env.company` (the active company used by
      // company-dependent computed fields, e.g. `res.users.employee_id` via
      // `_compute_company_employee`) from `allowed_company_ids[0]`, not from
      // the `company_id` context key alone. Just appending it when missing
      // (the previous behavior) could leave some other company first if the
      // stored `allowed` list didn't already start with it — silently
      // resolving company-dependent fields against the wrong company.
      final finalAllowed = <int>[selectedCompany];
      for (final id in allowed) {
        if (id != selectedCompany) finalAllowed.add(id);
      }

      ctx['allowed_company_ids'] = finalAllowed;
    }

    kwargs['context'] = ctx;
    map['kwargs'] = kwargs;

    return callWithSession((client) => client.callKw(map));
  }

  /// Calls the systray attendance endpoint with location coordinates.
  /// Used for check-in and check-out attendance actions.
  /// Executes the request using the active authenticated session.
  static Future<dynamic> callSystrayAttendance({
    required double latitude,
    required double longitude,
  }) async {
    return callWithSession((client) async {
      return await client.callRPC(
        '/hr_attendance/systray_check_in_out',
        'call',
        {'latitude': latitude, 'longitude': longitude},
      );
    });
  }

  /// Refreshes session using stored credentials from secure storage.
  static Future<bool> refreshSession() async {
    if (_isRefreshing) {
      await Future.delayed(const Duration(milliseconds: 500));
      return await isSessionValid();
    }
    _isRefreshing = true;
    try {
      final current = await getCurrentSession();
      if (current == null) return false;

      final prefs = await SharedPreferences.getInstance();
      final database = prefs.getString('database') ?? '';
      final url = prefs.getString('url') ?? '';
      final userLogin = current.userLogin ?? '';

      final secureStorage = SecureStorageService();
      final password = await secureStorage.getPassword(
        url: url,
        database: database,
        username: userLogin,
      );

      if (password == null || password.isEmpty) {
        return false;
      }

      if (password.isEmpty) return false;

      return await loginAndSaveSession(
        serverUrl: url,
        database: database,
        userLogin: userLogin,
        password: password,
      );
    } finally {
      _isRefreshing = false;
    }
  }

  /// Initializes app session using browser-stored Odoo session details.
  /// Reads session data from local storage, cleans session ID, and creates Odoo client.
  /// Restores cached session and notifies listeners if initialization succeeds.
  static Future<void> initializeFromBrowserSession() async {
    final prefs = await SharedPreferences.getInstance();

    final String? rawSessionId = prefs.getString('odoo_session_id_raw');
    final String? url = prefs.getString('url');
    final String? database = prefs.getString('database');

    if (rawSessionId == null || rawSessionId.isEmpty) {
      return;
    }
    if (url == null || url.isEmpty) {
      return;
    }
    if (database == null || database.isEmpty) {
      return;
    }

    String cleanSessionId = rawSessionId.trim();
    if (cleanSessionId.contains(';')) {
      cleanSessionId = cleanSessionId.split(';').first.trim();
    }
    if (cleanSessionId.contains('=')) {
      cleanSessionId = cleanSessionId.split('=').last.trim();
    }

    final odooSession = OdooSession(
      id: cleanSessionId,
      dbName: database,
      userId: prefs.getInt('userId') ?? 0,
      partnerId: prefs.getInt('partnerId') ?? 0,
      userLogin: prefs.getString('userLogin') ?? '',
      userName: prefs.getString('userName') ?? '',
      userLang: prefs.getString('userLang') ?? 'en_US',
      userTz: prefs.getString('userTimezone') ?? 'UTC',
      isSystem: prefs.getBool('isSystem') ?? false,
      serverVersion: prefs.getString('serverVersion') ?? '',
      companyId: prefs.getInt('companyId') ?? 1,
      allowedCompanies: [],
    );

    _client?.close();
    _client = null;

    try {
      _client = OdooClient(
        url,
        sessionId: odooSession,
        httpClient: UserAgentHttpClient(),
      );

      _cachedSession = SessionModel(
        sessionId: cleanSessionId,
        userId: odooSession.userId,
        userName: odooSession.userName,
        userLogin: odooSession.userLogin,
        serverVersion: odooSession.serverVersion,
        userLang: odooSession.userLang,
        partnerId: odooSession.partnerId,
        userTimezone: odooSession.userTz,
        companyId: odooSession.companyId,
        companyName: prefs.getString('company_name') ?? 'Company',
        isSystem: odooSession.isSystem,
      );

      _lastAuthTime = DateTime.now();

      ConnectivityService.instance.setCurrentServerUrl(url);
      _onSessionUpdated?.call(_cachedSession!);
    } catch (e) {
      _client = null;
      _cachedSession = null;
    }
  }

  /// Ensures valid Odoo client instance exists.
  static Future<OdooClient> getClientEnsured() async {
    final session = await getCurrentSession();
    if (session == null) throw StateError('No session. Login required.');

    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('url') ?? '';
    if (prefs.containsKey('odoo_session_id_raw')) {
      await initializeFromBrowserSession();
      if (_client != null) return _client!;
    }

    /// Reuse cached client if still valid.
    if (_client != null &&
        _cachedSession != null &&
        _lastAuthTime != null &&
        DateTime.now().difference(_lastAuthTime!) <
            _sessionCacheValidDuration) {
      return _client!;
    }

    try {
      await ConnectivityService.instance.ensureInternetOrThrow();
      await ConnectivityService.instance.ensureServerReachable(url);

      final prefs = await SharedPreferences.getInstance();
      final db = prefs.getString('database') ?? '';
      final sessionId = await SessionSecureStorage.getSessionId() ?? '';
      final serverVersion = prefs.getString('serverVersion') ?? '';
      final userLang = prefs.getString('userLang') ?? '';
      final allowedCompaniesStringList =
          prefs.getStringList('allowedCompanies') ?? [];

      final allowedCompanies = allowedCompaniesStringList
          .map((jsonString) => Company.fromJson(jsonDecode(jsonString)))
          .toList();
      final session = OdooSession(
        id: sessionId,
        userId: prefs.getInt('userId') ?? 0,
        partnerId: prefs.getInt('partnerId') ?? 0,
        userLogin: prefs.getString('userLogin') ?? '',
        userName: prefs.getString('userName') ?? '',
        userLang: userLang,
        userTz: '',
        isSystem: prefs.getBool('isSystem') ?? false,
        dbName: db,
        serverVersion: serverVersion,
        companyId: prefs.getInt('companyId') ?? 1,
        allowedCompanies: allowedCompanies,
      );

      final client = OdooClient(
        url,
        sessionId: session,
        httpClient: UserAgentHttpClient(),
      );

      _client = client;
      _lastAuthTime = DateTime.now();
      return client;
    } on NoInternetException {
      /// Allow offline client creation.
      final client = OdooClient(url, httpClient: UserAgentHttpClient());
      _client = client;
      return client;
    } on ServerUnreachableException {
      final client = OdooClient(url, httpClient: UserAgentHttpClient());
      _client = client;
      return client;
    }
  }

  /// Preference flag read once by the login screen to explain why the user
  /// is back there.
  static const sessionEndedNoticeKey = 'session_ended_notice';

  /// One shared "is the session still alive?" question for all calls that
  /// fail at the same moment.
  static Future<bool>? _verifying;

  /// One shared sign-out.
  static Future<void>? _ending;

  /// The session id the client holds right now. Odoo re-issues the id of an
  /// active session every few hours and `odoo_rpc` follows it in memory only.
  static String? get liveSessionId {
    final id = _client?.sessionId?.id;
    return (id == null || id.isEmpty) ? null : id;
  }

  /// Saves a session id Odoo has rotated, so the next launch, the account
  /// switcher and logout use the id that is still valid.
  static Future<void> _adoptRotatedSessionId() async {
    final live = liveSessionId;
    if (live == null || live == _knownSessionId) return;
    _knownSessionId = live;
    await SessionSecureStorage.setSessionId(live);
  }

  static String? _knownSessionId;

  /// Whether Odoo still treats the stored session as signed in.
  /// Throws [ServerUnreachableException] when the server cannot be reached:
  /// an outage is not a logout.
  static Future<bool> _sessionStillValid() {
    return _verifying ??= () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final url = prefs.getString('url') ?? '';
        final userId = prefs.getInt('userId') ?? 0;
        final sessionId =
            liveSessionId ?? await SessionSecureStorage.getSessionId() ?? '';
        if (url.isEmpty || sessionId.isEmpty || userId <= 0) return false;
        return await OdooSessionService.isAlive(
          url: url,
          sessionId: sessionId,
          userId: userId,
          onRotatedSessionId: (rotated) async {
            _knownSessionId = rotated;
            await SessionSecureStorage.setSessionId(rotated);
          },
        );
      } on SessionCheckNetworkException catch (e) {
        throw ServerUnreachableException(e.message);
      }
    }().whenComplete(() => _verifying = null);
  }

  /// Checks once that the session has not been ended in Odoo, and signs out
  /// if it has. Called when the app returns to the foreground and before the
  /// dashboard loads (including pull-to-refresh).
  ///
  /// Returns true when it signed the user out. Does nothing and returns
  /// false when signed out or when the server cannot be reached.
  static Future<bool> verifySession() async {
    if (_ending != null) return true;
    try {
      final session = await getCurrentSession();
      if (session == null) return false;
      if (!await _sessionStillValid()) {
        await endSessionLocally();
        return true;
      }
    } on ServerUnreachableException {
      // Offline: stay signed in.
    } catch (_) {
      // A failed check must never stop the screen from loading.
    }
    return false;
  }

  /// Signs this phone out of the account whose session Odoo has ended and
  /// opens the login screen with an explanation. Does not call
  /// `/web/session/destroy` (the session is already gone) and keeps the
  /// other saved accounts signed in.
  static Future<void> endSessionLocally() =>
      _ending ??= _endSessionLocally().whenComplete(() => _ending = null);

  static Future<void> _endSessionLocally() async {
    try {
      await _clearEndedSession();
    } catch (_) {
      // Whatever could not be cleared, the user must still land on login.
    } finally {
      await clearSessionCache();
      ConnectivityService.instance.setCurrentServerUrl(null);
      appNavigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (route) => false,
      );
    }
  }

  static Future<void> _clearEndedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final url = prefs.getString('url') ?? '';
    final database = prefs.getString('database') ?? '';
    final login = prefs.getString('userLogin') ?? '';

    final storage = StorageService();
    final keep = (await storage.getAccounts())
        .where(
          (a) =>
              !(a['url'] == url &&
                  a['database'] == database &&
                  a['userLogin'] == login),
        )
        .toList();

    final urlHistory = prefs.getStringList('urlHistory') ?? [];
    final seenGetStarted = prefs.getBool('hasSeenGetStarted') ?? false;
    final biometric = prefs.getBool('biometricEnabled') ?? false;
    final languageCode = prefs.getString('languageCode') ?? 'en';

    await OdooServerDatabase.clearPreferencesKeepingDatabases(prefs);

    await prefs.setString('languageCode', languageCode);
    await prefs.setStringList('urlHistory', urlHistory);
    await prefs.setBool('hasSeenGetStarted', seenGetStarted);
    await prefs.setBool('biometricEnabled', biometric);
    await prefs.setBool(sessionEndedNoticeKey, true);
    for (final account in keep) {
      await storage.saveAccount(account);
    }

    try {
      await SecureStorageService().deletePassword(
        url: url,
        database: database,
        username: login,
      );
    } catch (_) {}
  }

  /// Ends [sessionId] on the server and confirms it is gone. The returned
  /// future never throws; callers that must not wait can ignore it.
  static Future<bool> destroyServerSession(String url, String? sessionId) {
    if (sessionId == null || sessionId.isEmpty) return Future.value(false);
    return OdooSessionService.destroy(url: url, sessionId: sessionId);
  }

  /// Executes an RPC call.
  ///
  /// When it fails in a way that could mean the session has ended, the app
  /// asks Odoo directly. A live session retries the call once; an ended
  /// session signs out (it is never silently restored with the saved
  /// password); an unreachable server leaves the user signed in.
  static Future<T> callWithSession<T>(
    Future<T> Function(OdooClient client) action,
  ) async {
    final client = await getClientEnsured();
    try {
      final result = await action(client);
      await _adoptRotatedSessionId();
      return result;
    } catch (e) {
      if (e is NoInternetException || e is ServerUnreachableException) rethrow;
      if (!_isAuthError(e)) rethrow;

      final alive = await _sessionStillValid();
      if (!alive) {
        await endSessionLocally();
        throw const SessionEndedException();
      }

      // The session holds: the failure was something else. Retry once on a
      // fresh client (odoo_rpc clears its session id on an auth error).
      _client = null;
      _lastAuthTime = null;
      final fresh = await getClientEnsured();
      final result = await action(fresh);
      await _adoptRotatedSessionId();
      return result;
    }
  }

  /// Safe wrapper for callKw with company context injection.
  static Future<dynamic> safeCallKw(Map<String, dynamic> payload) {
    return callKwWithCompany(payload);
  }

  /// Safe wrapper for callKw without company context.
  static Future<dynamic> safeCallKwWithoutCompany(
    Map<String, dynamic> payload,
  ) {
    return callWithSession((client) => client.callKw(payload));
  }
}
