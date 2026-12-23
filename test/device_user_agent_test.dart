import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/device_user_agent.dart';
import 'package:mobo_attendance/CommonWidgets/core/network/user_agent_http_client.dart';

void main() {
  group('DeviceUserAgent.build', () {
    test('the moto g45 5G reads as the app, then the phone', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        osVersion: '15',
        model: 'Motorola moto g45 5G',
        appVersion: '1.0.0',
      );
      expect(
        ua,
        'MoboAttendance/1.0.0 (Linux; Android 15; Motorola moto g45 5G) '
        'Mozilla/5.0',
      );
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('Android: app name, then the device; Odoo reads "Android Mozilla"', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        osVersion: '14',
        model: 'Google Pixel 7',
        appVersion: '2.0.1',
      );
      expect(
        ua,
        'MoboAttendance/2.0.1 (Linux; Android 14; Google Pixel 7) Mozilla/5.0',
      );
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('iPhone: Odoo reads "Iphone Mozilla"', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.iphone,
        osVersion: '17.5',
        model: 'iPhone 15 Pro',
        appVersion: '2.0.1',
      );
      expect(ua, contains('iPhone 15 Pro'));
      expect(DeviceUserAgent.odooReads(ua), ('iphone', 'mozilla'));
    });

    test('iPad: Odoo reads "Ipad Mozilla"', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.ipad,
        osVersion: '17.5',
        model: 'iPad Air',
      );
      expect(ua, contains('iPad Air'));
      expect(DeviceUserAgent.odooReads(ua), ('ipad', 'mozilla'));
    });

    test('a model Odoo would read as a browser is left out', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        osVersion: '14',
        model: 'Motorola Edge 40',
        appVersion: '2.0.1',
      );
      expect(ua, isNot(contains('Edge')));
      expect(ua, contains('Android 14'));
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('a model Odoo would read as another platform is left out', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        model: 'Studios Phone',
      );
      expect(ua, isNot(contains('Studios')));
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });

    test('characters that could break the header are removed', () {
      final ua = DeviceUserAgent.build(
        platform: DevicePlatform.android,
        model: 'Pixel (7);\r\nX-Evil: 1',
      );
      expect(ua, isNot(contains('\n')));
      expect(ua, isNot(contains(':')));
      expect('('.allMatches(ua).length, 1);
      expect(DeviceUserAgent.odooReads(ua), ('android', 'mozilla'));
    });
  });

  group('DeviceUserAgent.odooReads matches Odoo on real browsers', () {
    test('Chrome on Linux', () {
      expect(
        DeviceUserAgent.odooReads(
          'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 '
          '(KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36',
        ),
        ('linux', 'chrome'),
      );
    });

    test("Dart's default client is unknown to Odoo", () {
      expect(DeviceUserAgent.odooReads('Dart/3.11 (dart:io)'), (null, null));
    });
  });

  test('every Odoo request carries the device user agent', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    String? seen;
    server.listen((request) {
      seen = request.headers.value(HttpHeaders.userAgentHeader);
      request.response
        ..statusCode = 200
        ..write('{}')
        ..close();
    });
    final client = UserAgentHttpClient();
    try {
      await client.get(Uri.parse('http://127.0.0.1:${server.port}/web/x'));
    } finally {
      client.close();
      await server.close(force: true);
    }
    expect(seen, DeviceUserAgent.value);
    expect(seen, startsWith('MoboAttendance'));
  });
}
