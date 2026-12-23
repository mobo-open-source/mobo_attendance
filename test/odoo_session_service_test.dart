import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/device_user_agent.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/odoo_session_service.dart';

/// A tiny Odoo stand-in: answers `/web/session/get_session_info` and records
/// what it was asked.
class _FakeOdoo {
  _FakeOdoo(this.handler);

  final void Function(HttpRequest request) handler;
  late final HttpServer server;
  final requests = <HttpRequest>[];
  final cookies = <String?>[];
  final userAgents = <String?>[];

  String get url => 'http://127.0.0.1:${server.port}';

  Future<_FakeOdoo> start() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) {
      requests.add(request);
      cookies.add(request.headers.value(HttpHeaders.cookieHeader));
      userAgents.add(request.headers.value(HttpHeaders.userAgentHeader));
      handler(request);
    });
    return this;
  }

  Future<void> stop() => server.close(force: true);
}

void _json(HttpRequest r, Object body, {Map<String, String>? headers}) {
  r.response.headers.contentType = ContentType.json;
  headers?.forEach(r.response.headers.add);
  r.response
    ..write(jsonEncode(body))
    ..close();
}

void main() {
  group('OdooSessionService.isAlive', () {
    test('the same user still signed in is alive', () async {
      final odoo = await _FakeOdoo(
        (r) => _json(r, {
          'result': {'uid': 7},
        }),
      ).start();
      addTearDown(odoo.stop);

      final alive = await OdooSessionService.isAlive(
        url: odoo.url,
        sessionId: 'abc',
        userId: 7,
      );
      expect(alive, isTrue);
      expect(odoo.cookies.single, 'session_id=abc');
    });

    test('a logged-out session (no uid) is ended', () async {
      final odoo = await _FakeOdoo(
        (r) => _json(r, {
          'result': {'uid': null},
        }),
      ).start();
      addTearDown(odoo.stop);

      expect(
        await OdooSessionService.isAlive(
          url: odoo.url,
          sessionId: 'abc',
          userId: 7,
        ),
        isFalse,
      );
    });

    test('another user on that session is ended', () async {
      final odoo = await _FakeOdoo(
        (r) => _json(r, {
          'result': {'uid': 99},
        }),
      ).start();
      addTearDown(odoo.stop);

      expect(
        await OdooSessionService.isAlive(
          url: odoo.url,
          sessionId: 'abc',
          userId: 7,
        ),
        isFalse,
      );
    });

    test('a 404 HTML page (database moved by db_name) is ended', () async {
      final odoo = await _FakeOdoo((r) {
        r.response
          ..statusCode = 404
          ..headers.contentType = ContentType.html
          ..write('<html>not found</html>')
          ..close();
      }).start();
      addTearDown(odoo.stop);

      expect(
        await OdooSessionService.isAlive(
          url: odoo.url,
          sessionId: 'abc',
          userId: 7,
        ),
        isFalse,
      );
    });

    test('HTML with a 200 status is ended', () async {
      final odoo = await _FakeOdoo((r) {
        r.response
          ..headers.contentType = ContentType.html
          ..write('<html>login</html>')
          ..close();
      }).start();
      addTearDown(odoo.stop);

      expect(
        await OdooSessionService.isAlive(
          url: odoo.url,
          sessionId: 'abc',
          userId: 7,
        ),
        isFalse,
      );
    });

    test('an unreachable server is a network error, not a logout', () async {
      final odoo = await _FakeOdoo((r) {}).start();
      final url = odoo.url;
      await odoo.stop();

      expect(
        OdooSessionService.isAlive(url: url, sessionId: 'abc', userId: 7),
        throwsA(isA<SessionCheckNetworkException>()),
      );
    });

    test('a rotated session id is reported', () async {
      final odoo = await _FakeOdoo(
        (r) => _json(
          r,
          {
            'result': {'uid': 7},
          },
          headers: {'set-cookie': 'session_id=new-id; Path=/; HttpOnly'},
        ),
      ).start();
      addTearDown(odoo.stop);

      String? rotated;
      final alive = await OdooSessionService.isAlive(
        url: odoo.url,
        sessionId: 'old-id',
        userId: 7,
        onRotatedSessionId: (id) => rotated = id,
      );
      expect(alive, isTrue);
      expect(rotated, 'new-id');
    });

    test('the request carries the device user agent', () async {
      final odoo = await _FakeOdoo(
        (r) => _json(r, {
          'result': {'uid': 7},
        }),
      ).start();
      addTearDown(odoo.stop);

      await OdooSessionService.isAlive(
        url: odoo.url,
        sessionId: 'abc',
        userId: 7,
      );
      expect(odoo.userAgents.single, DeviceUserAgent.value);
    });
  });

  group('OdooSessionService.destroy', () {
    /// An Odoo whose session ends when [endsOn] is requested.
    Future<_FakeOdoo> odooEndingOn(String endsOn) {
      var alive = true;
      return _FakeOdoo((r) {
        if (r.uri.path == endsOn) alive = false;
        if (r.uri.path == '/web/session/get_session_info') {
          _json(r, {
            'result': {'uid': alive ? 7 : null},
          });
        } else {
          _json(r, {'result': null});
        }
      }).start();
    }

    test('ends the session with its cookie and confirms it is gone', () async {
      final odoo = await odooEndingOn('/web/session/destroy');
      addTearDown(odoo.stop);

      final ended = await OdooSessionService.destroy(
        url: odoo.url,
        sessionId: 'abc',
      );

      expect(ended, isTrue);
      expect(odoo.requests.first.uri.path, '/web/session/destroy');
      expect(odoo.cookies.first, 'session_id=abc');
      expect(odoo.userAgents.first, DeviceUserAgent.value);
      // destroy worked, so the browser-style logout is not needed
      expect(
        odoo.requests.map((r) => r.uri.path),
        isNot(contains('/web/session/logout')),
      );
    });

    test(
      'falls back to the browser logout when destroy did not end it',
      () async {
        final odoo = await odooEndingOn('/web/session/logout');
        addTearDown(odoo.stop);

        final ended = await OdooSessionService.destroy(
          url: odoo.url,
          sessionId: 'abc',
        );

        expect(ended, isTrue);
        expect(
          odoo.requests.map((r) => r.uri.path),
          containsAllInOrder([
            '/web/session/destroy',
            '/web/session/get_session_info',
            '/web/session/logout',
          ]),
        );
      },
    );

    test('reports false when the session is still signed in', () async {
      final odoo = await _FakeOdoo((r) {
        _json(r, {
          'result': {'uid': 7},
        });
      }).start();
      addTearDown(odoo.stop);

      expect(
        await OdooSessionService.destroy(url: odoo.url, sessionId: 'abc'),
        isFalse,
      );
    });

    test('an unreachable server does not throw', () async {
      final odoo = await _FakeOdoo((r) {}).start();
      final url = odoo.url;
      await odoo.stop();

      expect(
        await OdooSessionService.destroy(url: url, sessionId: 'abc'),
        isFalse,
      );
    });

    test('an empty session id sends nothing', () async {
      final odoo = await _FakeOdoo((r) => _json(r, {'result': null})).start();
      addTearDown(odoo.stop);

      await OdooSessionService.destroy(url: odoo.url, sessionId: '');
      expect(odoo.requests, isEmpty);
    });
  });
}
