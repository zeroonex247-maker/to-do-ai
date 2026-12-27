import 'dart:convert';
import 'dart:io';

class ApiException implements Exception {
  final int status;
  final String code;
  final String message;

  const ApiException(this.status, this.code, this.message);

  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl;
  String? accessToken;
  String? refreshToken;
  Future<void> Function(String access, String refresh)? onTokensRotated;

  ApiClient({
    this.baseUrl = 'http://10.0.2.2:4000',
    this.accessToken,
    this.refreshToken,
    this.onTokensRotated,
  });

  Uri _uri(String path) =>
      Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');

  Future<Map<String, dynamic>> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool retryAuth = true,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    try {
      final req = await client.openUrl(method, _uri(path));
      req.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      if (accessToken != null && accessToken!.isNotEmpty) {
        req.headers
            .set(HttpHeaders.authorizationHeader, 'Bearer $accessToken');
      }
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final resp = await req.close().timeout(const Duration(seconds: 8));
      final text = await resp.transform(utf8.decoder).join();
      final decoded = text.isNotEmpty
          ? Map<String, dynamic>.from(jsonDecode(text) as Map)
          : <String, dynamic>{};

      if (resp.statusCode == 401 &&
          retryAuth &&
          refreshToken != null &&
          path != '/api/auth/refresh' &&
          path != '/api/auth/login') {
        final refreshed = await _tryRefresh();
        if (refreshed) {
          return await request(method, path, body: body, retryAuth: false);
        }
      }

      if (resp.statusCode >= 400) {
        final err = decoded['error'] as Map?;
        throw ApiException(
          resp.statusCode,
          err?['code'] as String? ?? 'HTTP_${resp.statusCode}',
          err?['message'] as String? ?? 'Request failed (${resp.statusCode})',
        );
      }

      return decoded;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(0, 'NETWORK_ERROR', 'Cannot reach server: $e');
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _tryRefresh() async {
    try {
      final resp = await request(
        'POST',
        '/api/auth/refresh',
        body: {'refreshToken': refreshToken},
        retryAuth: false,
      );
      final newAccess = resp['accessToken'] as String?;
      final newRefresh = resp['refreshToken'] as String?;
      if (newAccess != null && newRefresh != null) {
        accessToken = newAccess;
        refreshToken = newRefresh;
        await onTokensRotated?.call(newAccess, newRefresh);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
