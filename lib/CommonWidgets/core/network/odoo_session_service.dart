import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'user_agent_http_client.dart';

/// Thrown when the server cannot be reached while a session is being
/// checked. An outage is not a logout: the caller keeps the user signed in.
class SessionCheckNetworkException implements Exception {
  SessionCheckNetworkException(this.message);
  final String message;

  @override
  String toString() => 'SessionCheckNetworkException: $message';
}

/// Direct questions to the Odoo server about a session id.
class OdooSessionService {
  OdooSessionService._();

  static const _timeout = Duration(seconds: 10);

  static String _base(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

  static String _origin(String url) {
    final uri = Uri.tryParse(_base(url));
    return (uri != null && uri.hasScheme) ? uri.origin : _base(url);
  }

  static http.Request _request(String url, String path, String sessionId) =>
      http.Request('POST', Uri.parse('${_base(url)}$path'))
        ..headers['Content-Type'] = 'application/json'
        ..headers['Cookie'] = 'session_id=$sessionId'
        ..headers['X-Requested-With'] = 'XMLHttpRequest'
        ..headers['Origin'] = _origin(url)
        ..body = jsonEncode({
          'jsonrpc': '2.0',
          'method': 'call',
          'params': <String, dynamic>{},
          'id': 1,
        });

  /// Whether [sessionId] is still a live session of user [userId] on [url].
  ///
  /// Asks Odoo through `/web/session/get_session_info` and treats anything
  /// other than "this same user is signed in" as an ended session: a
  /// different or missing uid, an HTML page, an error answer. Only an
  /// unreachable server throws [SessionCheckNetworkException].
  ///
  /// [onRotatedSessionId] is called when Odoo answers with a new session id
  /// (it re-issues the id of an active session every few hours).
  static Future<bool> isAlive({
    required String url,
    required String sessionId,
    required int userId,
    void Function(String rotated)? onRotatedSessionId,
    http.Client? client,
  }) async {
    final httpClient = client ?? UserAgentHttpClient();
    try {
      final streamed = await httpClient
          .send(_request(url, '/web/session/get_session_info', sessionId))
          .timeout(_timeout);
      final response = await http.Response.fromStream(streamed);

      final cookie = response.headers['set-cookie'] ?? '';
      final rotated = RegExp(r'session_id=([^;,\s]+)').firstMatch(cookie);
      if (rotated != null &&
          rotated.group(1)!.isNotEmpty &&
          rotated.group(1) != sessionId) {
        onRotatedSessionId?.call(rotated.group(1)!);
      }

      if (response.statusCode != 200) return false;
      final body = jsonDecode(response.body);
      final result = body is Map ? body['result'] : null;
      final uid = result is Map ? result['uid'] : null;
      return uid is int && uid > 0 && uid == userId;
    } on SocketException catch (e) {
      throw SessionCheckNetworkException(e.message);
    } on TimeoutException {
      throw SessionCheckNetworkException('Request timed out.');
    } on http.ClientException catch (e) {
      throw SessionCheckNetworkException(e.message);
    } on Object {
      // HTML, bad JSON, anything else: the session is not usable.
      return false;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// The user id Odoo says [sessionId] belongs to, or null when the session
  /// is not signed in (or the answer is not usable).
  static Future<int?> _signedInUid(
    http.Client client,
    String url,
    String sessionId,
  ) async {
    try {
      final streamed = await client
          .send(_request(url, '/web/session/get_session_info', sessionId))
          .timeout(_timeout);
      final response = await http.Response.fromStream(streamed);
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body);
      final result = body is Map ? body['result'] : null;
      final uid = result is Map ? result['uid'] : null;
      return uid is int && uid > 0 ? uid : null;
    } on Object {
      return null;
    }
  }

  /// Ends [sessionId] on the server and checks that it is really gone.
  ///
  /// First asks `/web/session/destroy`. If Odoo still reports the session as
  /// signed in afterwards, it does what the browser does and opens
  /// `/web/session/logout`. Returns true once the session is no longer signed
  /// in, false when that could not be confirmed (server unreachable).
  ///
  /// Best effort: the phone signs out whether or not this succeeds, so
  /// nothing is thrown.
  static Future<bool> destroy({
    required String url,
    required String sessionId,
    http.Client? client,
  }) async {
    if (url.trim().isEmpty || sessionId.isEmpty) return false;
    final httpClient = client ?? UserAgentHttpClient();
    try {
      final destroy = await httpClient
          .send(_request(url, '/web/session/destroy', sessionId))
          .timeout(_timeout);
      await destroy.stream.drain<void>();

      if (await _signedInUid(httpClient, url, sessionId) == null) return true;

      // Still signed in: log out the way the browser does.
      final logout =
          http.Request('GET', Uri.parse('${_base(url)}/web/session/logout'))
            ..followRedirects = false
            ..headers['Cookie'] = 'session_id=$sessionId'
            ..headers['X-Requested-With'] = 'XMLHttpRequest'
            ..headers['Origin'] = _origin(url);
      final logoutResponse = await httpClient.send(logout).timeout(_timeout);
      await logoutResponse.stream.drain<void>();

      return await _signedInUid(httpClient, url, sessionId) == null;
    } on Object {
      // Offline or slow server: the local sign-out has already happened.
      return false;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
