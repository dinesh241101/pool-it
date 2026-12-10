import 'dart:convert';
import 'package:chucker_flutter/chucker_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

class ApiService {
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'https://pool-it-new.vercel.app/api');

  static final http.Client _client = ChuckerHttpClient(http.Client());

  static Future<Map<String, String>> _headers() async {
    final session = Supabase.instance.client.auth.currentSession;
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (session != null) {
      headers['Authorization'] = 'Bearer ${session.accessToken}';
    }
    return headers;
  }

  static Future<dynamic> get(String path) async {
    final response = await _client.get(Uri.parse('$baseUrl$path'), headers: await _headers());
    return _handleResponse(response);
  }

  static Future<dynamic> post(String path, {Map<String, dynamic>? body}) async {
    final response = await _client.post(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(),
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  static Future<dynamic> put(String path, {Map<String, dynamic>? body}) async {
    final response = await _client.put(
      Uri.parse('$baseUrl$path'),
      headers: await _headers(),
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  static dynamic _handleResponse(http.Response response) {
    dynamic body;
    try {
      body = response.body.isEmpty ? null : jsonDecode(response.body);
    } catch (_) {
      body = null;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return body;
    }

    // Prefer the API's own JSON error message. A non-JSON body usually means
    // the server itself crashed, so show a clean message instead of dumping
    // platform text ("FUNCTION_INVOCATION_FAILED") into the app.
    String message = 'Something went wrong. Please try again.';
    if (body is Map && body['error'] is String && (body['error'] as String).isNotEmpty) {
      message = body['error'] as String;
    } else if (response.statusCode >= 500) {
      message = 'Server error. Please try again shortly.';
    } else if (response.body.trim().isNotEmpty) {
      final text = response.body.trim();
      message = text.length > 200 ? '${text.substring(0, 200)}…' : text;
    }

    throw ApiException(statusCode: response.statusCode, message: message);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;

  ApiException({required this.statusCode, required this.message});

  @override
  String toString() => message;
}
