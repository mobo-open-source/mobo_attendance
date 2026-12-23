import 'package:http/http.dart' as http;

import 'device_user_agent.dart';

/// An [http.Client] for requests to the Odoo server that sends
/// [DeviceUserAgent.value] as `User-Agent`, so the server's Devices list
/// shows this phone as "Android Mozilla" / "Iphone Mozilla" instead of
/// "Unknown Unknown".
///
/// Use it only for requests to Odoo, never for third-party services such as
/// the store lookup behind the update dialog.
class UserAgentHttpClient extends http.BaseClient {
  UserAgentHttpClient([http.Client? inner]) : _inner = inner ?? http.Client();

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => DeviceUserAgent.value);
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

/// Headers for requests that cannot use [UserAgentHttpClient].
Map<String, String> userAgentHeader() => {'User-Agent': DeviceUserAgent.value};
