import 'dart:convert';
import 'dart:io';

import 'paste.dart';
import 'store.dart';

class GenerationConfig {
  String endpoint = const String.fromEnvironment(
    'PATTERN_API_URL',
    defaultValue: 'https://cache-money-api.vercel.app',
  );
  String token = '';
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    final settings = await platform.invokeMapMethod<String, String>(
      'loadProxySettings',
    );
    endpoint = settings?['endpoint'] ?? endpoint;
    token = settings?['token'] ?? token;
    _loaded = true;
  }

  Future<void> save(String address, String accessToken) async {
    _validateAddress(address);
    await platform.invokeMethod<void>('saveProxySettings', {
      'endpoint': address,
      'token': accessToken,
    });
    _loaded = false;
    await load();
  }

  Uri address() => _validateAddress(endpoint);

  Uri _validateAddress(String endpoint) {
    final uri = Uri.tryParse(endpoint);
    final emulator = uri?.host == '10.0.2.2' || uri?.host == 'localhost';
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.scheme != 'https' && !(uri.scheme == 'http' && emulator)) {
      throw const FormatException('Set an HTTPS backend URL in Settings.');
    }
    return uri;
  }

  Future<Record> json(String method, String path, {Record? body}) async {
    await load();
    final uri = address().resolve(path);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 10));
      request.followRedirects = false;
      if (token.isNotEmpty && path.startsWith('/api/pattern-studio/')) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final response = await request.close().timeout(
        const Duration(seconds: 60),
      );
      if (response.statusCode == 401) {
        throw const FormatException('The service rejected this request.');
      }
      if (response.statusCode == 429) {
        throw const FormatException(
          'The proxy is busy or its quota was reached.',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw const FormatException('This hosted feature is unavailable.');
      }
      final bytes = <int>[];
      await for (final chunk in response.timeout(const Duration(seconds: 10))) {
        if (bytes.length + chunk.length > 2 * 1024 * 1024) {
          throw const FormatException('The backend response is too large.');
        }
        bytes.addAll(chunk);
      }
      return jsonDecode(utf8.decode(bytes)) as Record;
    } finally {
      client.close(force: true);
    }
  }
}
