
import 'dart:async';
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
  static const String baseUrl =
      'https://saholatbazar.com/wp-json/saholat-mobile/v1';

  static const String _tokenKey = 'sb_access_token';

  final FlutterSecureStorage _storage =
      const FlutterSecureStorage();

  final http.Client _client = http.Client();

  Future<String?> get token => _storage.read(key: _tokenKey);

  Future<void> saveToken(String value) =>
      _storage.write(key: _tokenKey, value: value);

  Future<void> clearToken() =>
      _storage.delete(key: _tokenKey);

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');

    final requestUri = query == null
        ? uri
        : uri.replace(queryParameters: query);

    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (auth) {
      final savedToken = await token;

      if (savedToken != null && savedToken.isNotEmpty) {
        headers['Authorization'] = 'Bearer $savedToken';
      }
    }

    late http.Response response;

    try {
      if (method == 'GET') {
        response = await _client
            .get(requestUri, headers: headers)
            .timeout(const Duration(seconds: 30));
      } else if (method == 'POST') {
        response = await _client
            .post(
              requestUri,
              headers: headers,
              body: jsonEncode(body ?? {}),
            )
            .timeout(const Duration(seconds: 40));
      } else {
        throw ApiException('Unsupported request method.');
      }
    } on TimeoutException {
      throw ApiException(
        'Connection timed out. Please try again.',
      );
    } on http.ClientException catch (e) {
      throw ApiException(
        'Website connection error: ${e.message}',
      );
    } catch (e) {
      throw ApiException(
        'Connection error: ${e.toString()}',
      );
    }

    dynamic data;

    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw ApiException(
        'Website returned an invalid response. '
        'HTTP ${response.statusCode}',
        response.statusCode,
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      String? message;

      if (data is Map) {
        message = data['message']?.toString();

        if (message == null && data['data'] is Map) {
          message = data['data']['message']?.toString();
        }
      }

      throw ApiException(
        message ?? 'Request failed (${response.statusCode}).',
        response.statusCode,
      );
    }

    if (data is Map && data['success'] == false) {
      throw ApiException(
        data['message']?.toString() ?? 'Request failed.',
      );
    }

    return data;
  }

  Future<Map<String, dynamic>> login(
    String email,
    String password,
  ) async {
    final cleanEmail = email.trim();

    if (cleanEmail.isEmpty || password.isEmpty) {
      throw ApiException('Enter email and password.');
    }

    final data = await _request(
      'POST',
      '/auth/login',
      auth: false,
      body: {
        'account_type': 'reseller',
        'email': cleanEmail,
        'password': password,
      },
    );

    if (data is! Map || data['access_token'] == null) {
      throw ApiException(
        data is Map
            ? (data['message']?.toString() ??
                'Login was not completed.')
            : 'Invalid login response.',
      );
    }

    await saveToken(data['access_token'].toString());

    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> me() async {
    final data = await _request('GET', '/me');
    return Map<String, dynamic>.from(data);
  }

  Future<List<dynamic>> products({
    int page = 1,
    int category = 0,
    String search = '',
  }) async {
    final q = <String, String>{
      'page': '$page',
      'per_page': '24',
    };

    if (category > 0) {
      q['category'] = '$category';
    }

    if (search.trim().isNotEmpty) {
      q['search'] = search.trim();
    }

    final data = await _request(
      'GET',
      '/reseller/products',
      query: q,
    );

    return (data['products'] as List?) ?? [];
  }

  Future<List<dynamic>> categories() async {
    // WooCommerce Store API is public and returns the full product_cat tree,
    // including child categories (parent) and category image data.
    final storeUri = Uri.parse(
      'https://saholatbazar.com/wp-json/wc/store/v1/products/categories',
    ).replace(
      queryParameters: {
        'per_page': '100',
        'hide_empty': 'false',
      },
    );

    try {
      final response = await _client
          .get(
            storeUri,
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 30));

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final decoded = jsonDecode(response.body);
        if (decoded is List) return decoded;
      }
    } catch (_) {
      // Fall back to the Saholat Bazar endpoint below.
    }

    final data = await _request(
      'GET',
      '/reseller/categories',
    );

    return (data is Map ? data['categories'] as List? : null) ?? [];
  }

  Future<Map<String, dynamic>> product(int id) async {
    final data = await _request(
      'GET',
      '/reseller/products/$id',
    );

    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> wallet() async {
    final data = await _request('GET', '/wallet');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> checkoutSettings() async {
    final data = await _request(
      'GET',
      '/reseller/checkout/settings',
    );

    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> preview(
    Map<String, dynamic> payload,
  ) async {
    final data = await _request(
      'POST',
      '/reseller/checkout/preview',
      body: payload,
    );

    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> createOrder(
    Map<String, dynamic> payload,
  ) async {
    final data = await _request(
      'POST',
      '/reseller/orders',
      body: payload,
    );

    return Map<String, dynamic>.from(data);
  }

  Future<void> logout() async {
    try {
      await _request(
        'POST',
        '/auth/logout',
        body: {},
      );
    } catch (_) {}

    await clearToken();
  }

  void dispose() {
    _client.close();
  }
}
