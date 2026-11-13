import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class ApiService {
  // Change this only if the production WordPress domain changes.
  static const String baseUrl = 'https://saholatbazar.com/wp-json/saholat-mobile/v1';
  static const _tokenKey = 'sb_access_token';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final http.Client _client = http.Client();

  Future<String?> get token => _storage.read(key: _tokenKey);
  Future<void> saveToken(String value) => _storage.write(key: _tokenKey, value: value);
  Future<void> clearToken() => _storage.delete(key: _tokenKey);

  Future<dynamic> _request(String method, String path, {Map<String, dynamic>? body, Map<String, String>? query, bool auth = true}) async {
    final uri = Uri.parse('$baseUrl$path').replace(queryParameters: query);
    final headers = <String, String>{'Accept': 'application/json', 'Content-Type': 'application/json'};
    if (auth) {
      final saved = await token;
      if (saved != null && saved.isNotEmpty) headers['Authorization'] = 'Bearer $saved';
    }
    late http.Response response;
    try {
      if (method == 'GET') {
        response = await _client.get(uri, headers: headers).timeout(const Duration(seconds: 25));
      } else {
        response = await _client.post(uri, headers: headers, body: jsonEncode(body ?? {})).timeout(const Duration(seconds: 35));
      }
    } catch (_) {
      throw ApiException('Could not connect. Check your internet connection and website HTTPS.');
    }
    dynamic data;
    try { data = jsonDecode(response.body); } catch (_) { throw ApiException('The website returned an unreadable response.', response.statusCode); }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = data is Map ? (data['message'] ?? data['data']?['message'])?.toString() : null;
      throw ApiException(message ?? 'Request failed (${response.statusCode}).', response.statusCode);
    }
    if (data is Map && data['success'] == false) throw ApiException(data['message']?.toString() ?? 'Request failed.');
    return data;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await _request('POST', '/auth/login', auth: false, body: {'account_type': 'reseller', 'email': email, 'password': password});
    if (data is! Map || data['access_token'] == null) throw ApiException(data is Map ? (data['message']?.toString() ?? 'Login was not completed.') : 'Invalid login response.');
    await saveToken(data['access_token'].toString());
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> me() async => Map<String, dynamic>.from(await _request('GET', '/me'));
  Future<List<dynamic>> products({int page = 1, int category = 0, String search = ''}) async {
    final q = <String, String>{'page': '$page', 'per_page': '24'};
    if (category > 0) q['category'] = '$category';
    if (search.trim().isNotEmpty) q['search'] = search.trim();
    final data = await _request('GET', '/reseller/products', query: q);
    return (data['products'] as List?) ?? [];
  }
  Future<List<dynamic>> categories() async {
    final data = await _request('GET', '/reseller/categories');
    return (data['categories'] as List?) ?? [];
  }
  Future<Map<String, dynamic>> product(int id) async => Map<String, dynamic>.from(await _request('GET', '/reseller/products/$id'));
  Future<Map<String, dynamic>> wallet() async => Map<String, dynamic>.from(await _request('GET', '/wallet'));
  Future<Map<String, dynamic>> checkoutSettings() async => Map<String, dynamic>.from(await _request('GET', '/reseller/checkout/settings'));
  Future<Map<String, dynamic>> preview(Map<String, dynamic> payload) async => Map<String, dynamic>.from(await _request('POST', '/reseller/checkout/preview', body: payload));
  Future<Map<String, dynamic>> createOrder(Map<String, dynamic> payload) async => Map<String, dynamic>.from(await _request('POST', '/reseller/orders', body: payload));
  Future<void> logout() async {
    try { await _request('POST', '/auth/logout', body: {}); } catch (_) {}
    await clearToken();
  }
}
