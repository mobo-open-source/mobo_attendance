import '../network/user_agent_http_client.dart';

/// Global IOClient used for the login requests.
///
/// It uses the platform's normal TLS validation: servers must present a
/// certificate that the device trusts. Invalid or self-signed certificates
/// are rejected.
final ioClient = UserAgentHttpClient();
