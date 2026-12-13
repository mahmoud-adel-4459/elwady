import 'dart:convert';
import 'dart:io';

class AccountApiException implements Exception {
  const AccountApiException(this.status, this.code, [this.message]);
  final int status;
  final String? code;

  /// Server message, already localized for errors the user can act on.
  final String? message;
}

class AccountApi {
  AccountApi(this.baseUrl);
  final Uri baseUrl;

  Future<Map<String, dynamic>> request(String method, String path,
          {Map<String, dynamic>? body,
          String? token,
          String? idempotencyKey}) async =>
      await data(method, path,
          body: body,
          token: token,
          idempotencyKey: idempotencyKey) as Map<String, dynamic>? ??
      {};

  Future<Object?> data(String method, String path,
      {Map<String, dynamic>? body,
      String? token,
      String? idempotencyKey}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      return await _request(client, method, path, body, token, idempotencyKey)
          .timeout(const Duration(seconds: 15));
    } finally {
      client.close(force: true);
    }
  }

  Future<Object?> _request(HttpClient client, String method, String path,
      Map<String, dynamic>? body, String? token, String? idempotencyKey) async {
    final request = await client.openUrl(method, baseUrl.resolve(path));
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (idempotencyKey != null) {
      request.headers.set('Idempotency-Key', idempotencyKey);
    }
    if (token != null) {
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    return _decode(await request.close());
  }

  /// POSTs one file as multipart/form-data (e.g. the profile photo).
  Future<Object?> upload(String path,
      {required String field,
      required List<int> bytes,
      required String filename,
      String? token}) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(baseUrl.resolve(path));
      final boundary = 'alwadi-${DateTime.now().microsecondsSinceEpoch}';
      request.headers
        ..set(HttpHeaders.acceptHeader, 'application/json')
        ..set(HttpHeaders.contentTypeHeader,
            'multipart/form-data; boundary=$boundary');
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      final extension = filename.split('.').last.toLowerCase();
      final mime = switch (extension) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };
      final head = utf8.encode('--$boundary\r\n'
          'Content-Disposition: form-data; name="$field"; filename="$filename"\r\n'
          'Content-Type: $mime\r\n\r\n');
      final tail = utf8.encode('\r\n--$boundary--\r\n');
      request.contentLength = head.length + bytes.length + tail.length;
      request
        ..add(head)
        ..add(bytes)
        ..add(tail);
      return await _decode(await request.close())
          .timeout(const Duration(seconds: 60));
    } finally {
      client.close(force: true);
    }
  }

  Future<Object?> _decode(HttpClientResponse response) async {
    final raw = await utf8.decoder.bind(response).join();
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } on FormatException {
      throw AccountApiException(response.statusCode, null);
    }
    // Proxies can answer with a JSON array or string instead of our envelope.
    if (decoded is! Map<String, dynamic>) {
      throw AccountApiException(response.statusCode, null);
    }
    final payload = decoded;
    if (response.statusCode >= 400 || payload['success'] != true) {
      throw AccountApiException(response.statusCode, payload['code'] as String?,
          payload['message'] as String?);
    }
    return payload['data'];
  }
}
