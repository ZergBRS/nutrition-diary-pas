import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'models.dart';

class ApiException implements Exception {
  final int code;
  final String message;
  const ApiException(this.code, this.message);
  bool get retryable => code == 0 || code == 408 || code == 429 || code >= 500;
  @override
  String toString() => message;
}

class ApiClient {
  final http.Client client;
  final Duration timeout;
  ApiClient({http.Client? client, this.timeout = const Duration(seconds: 12)})
    : client = client ?? http.Client();
  Future<Map<String, dynamic>> request(
    String server,
    String method,
    String route, {
    String? token,
    String? key,
    String? body,
  }) async {
    final req = http.Request(method, Uri.parse(server).resolve(route));
    req.headers['Content-Type'] = 'application/json';
    if (token != null) {
      req.headers['Authorization'] = 'Bearer $token';
    }
    if (key != null) {
      req.headers['Idempotency-Key'] = key;
    }
    if (body != null) {
      req.body = body;
    }
    try {
      final response = await (() async {
        final stream = await client.send(req);
        return http.Response.fromStream(stream);
      })().timeout(timeout);
      Map<String, dynamic> payload;
      try {
        payload =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {
        throw ApiException(
          response.statusCode,
          'Сервер вернул некорректный ответ',
        );
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          response.statusCode,
          payload['error'] as String? ??
              'Ошибка сервера ${response.statusCode}',
        );
      }
      return payload;
    } on ApiException {
      rethrow;
    } on TimeoutException {
      throw const ApiException(
        0,
        'Сервер не ответил вовремя. Изменения сохранены на устройстве',
      );
    } on SocketException {
      throw const ApiException(
        0,
        'Сервер недоступен. Данные сохранены локально',
      );
    } on http.ClientException {
      throw const ApiException(
        0,
        'Сервер недоступен. Данные сохранены локально',
      );
    }
  }

  Future<Session> authenticate(
    String server,
    String email,
    String password,
    String name,
    bool register,
  ) async {
    final data = await request(
      server,
      'POST',
      register ? 'auth/register' : 'auth/login',
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        'name': name.trim(),
      }),
    );
    final user = data['user'] as Map<String, dynamic>;
    return Session(
      token: data['token'] as String,
      server: server,
      id: user['id'] as String,
      email: user['email'] as String,
      name: user['name'] as String,
    );
  }

  Future<DiarySnapshot> load(Session session) async => DiarySnapshot.fromJson(
    await request(session.server, 'GET', 'diary', token: session.token),
  );
  Future<void> send(Session s, PendingOperation op) async {
    await request(
      s.server,
      op.kind == 'delete' ? 'DELETE' : 'PUT',
      op.kind == 'goals' ? 'goals' : 'entries/${op.entity}',
      token: s.token,
      key: op.opId,
      body: op.kind == 'delete' ? null : op.body,
    );
  }

  void close() => client.close();
}
