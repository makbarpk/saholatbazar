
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
    bool allowCreatedOrder = false,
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
      } else if (method == 'POST' || method == 'PUT') {
        final request = method == 'POST'
            ? _client.post(requestUri, headers: headers, body: jsonEncode(body ?? {}))
            : _client.put(requestUri, headers: headers, body: jsonEncode(body ?? {}));
        response = await request.timeout(const Duration(seconds: 40));
      } else if (method == 'DELETE') {
        response = await _client.delete(requestUri, headers: headers).timeout(const Duration(seconds: 40));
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

    if (data is Map && data['success'] == false &&
        !(allowCreatedOrder && data['order_created'] == true)) {
      throw ApiException(
        data['message']?.toString() ?? 'Request failed.',
      );
    }

    return data;
  }

  Future<Map<String, dynamic>> registerReseller({
    required String name,
    required String email,
    required String phone,
    required String password,
  }) async {
    final data = await _request(
      'POST',
      '/reseller/register',
      auth: false,
      body: {
        'name': name.trim(),
        'email': email.trim(),
        'phone': phone.trim(),
        'password': password,
      },
    );
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> login(
    String identifier,
    String password,
  ) async {
    final cleanIdentifier = identifier.trim();

    if (cleanIdentifier.isEmpty || password.isEmpty) {
      throw ApiException('Enter username/email and password.');
    }

    final data = await _request(
      'POST',
      '/auth/login',
      auth: false,
      body: {
        'account_type': 'reseller',
        'identifier': cleanIdentifier,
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

  Future<Map<String, dynamic>> requestPasswordReset(String email) async {
    final data = await _request(
      'POST',
      '/auth/forgot-password',
      auth: false,
      body: {'email': email.trim()},
    );
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> me() async {
    final data = await _request('GET', '/me');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String phone,
  }) async {
    final data = await _request('PUT', '/me', body: {
      'name': name.trim(),
      'phone': phone.trim(),
    });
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

    // Keep the Saholat Bazar reseller catalogue as the primary source.
    // It supplies the store's normal reseller prices and product data.
    try {
      final data = await _request(
        'GET',
        '/reseller/products',
        query: q,
      );

      final resellerProducts =
          data is Map ? (data['products'] as List?) ?? [] : <dynamic>[];

      if (resellerProducts.isNotEmpty || category <= 0) {
        return resellerProducts;
      }
    } catch (_) {
      // For category browsing only, try the public WooCommerce Store API.
      // Home catalogue/search continue to use the reseller endpoint.
      if (category <= 0) rethrow;
    }

    if (category > 0) {
      return _storeCategoryProducts(
        page: page,
        category: category,
        search: search,
      );
    }

    return [];
  }

  Future<List<dynamic>> _storeCategoryProducts({
    required int page,
    required int category,
    required String search,
  }) async {
    final query = <String, String>{
      'page': '$page',
      'per_page': '24',
      'category': '$category',
    };

    if (search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final uri = Uri.parse(
      'https://saholatbazar.com/wp-json/wc/store/v1/products',
    ).replace(queryParameters: query);

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 30));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'WooCommerce products request failed (HTTP ${response.statusCode}).',
          response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw ApiException('WooCommerce returned an invalid products list.');
      }

      return decoded.whereType<Map>().map((raw) {
        final item = Map<String, dynamic>.from(raw);
        final prices = item['prices'] is Map
            ? Map<String, dynamic>.from(item['prices'])
            : <String, dynamic>{};
        final images = item['images'] is List
            ? item['images'] as List
            : <dynamic>[];

        final rawPrice = num.tryParse(prices['price']?.toString() ?? '') ?? 0;
        final minorUnit =
            (prices['currency_minor_unit'] as num?)?.toInt() ?? 2;
        var divisor = 1;
        final safeMinorUnit = minorUnit.clamp(0, 6).toInt();
        for (var i = 0; i < safeMinorUnit; i++) {
          divisor *= 10;
        }
        final formattedPrice =
            (rawPrice / divisor).toStringAsFixed(safeMinorUnit);

        String imageUrl = '';
        if (images.isNotEmpty && images.first is Map) {
          final firstImage = Map<String, dynamic>.from(images.first as Map);
          imageUrl = firstImage['src']?.toString() ??
              firstImage['thumbnail']?.toString() ??
              '';
        }

        return <String, dynamic>{
          'id': item['id'],
          'name': item['name'] ?? 'Product',
          'type': item['type'] ?? 'simple',
          'price': formattedPrice,
          'image': imageUrl,
          'stock_status': item['is_in_stock'] == true ? 'instock' : 'outofstock',
          'sku': item['sku'] ?? '',
        };
      }).toList();
    } on TimeoutException {
      throw ApiException('WooCommerce products request timed out.');
    } on http.ClientException catch (e) {
      throw ApiException('WooCommerce connection error: ${e.message}');
    } on FormatException {
      throw ApiException('WooCommerce returned invalid product data.');
    }
  }

  Future<List<dynamic>> categories() async {
    // Prefer the Saholat Mobile API category tree so the app consumes the
    // same nested category structure prepared for dropdown navigation.
    try {
      final data = await _request('GET', '/reseller/categories');
      if (data is Map && data['category_tree'] is List) {
        final flattened = <dynamic>[];

        void flatten(List<dynamic> nodes, int parentId) {
          for (final node in nodes) {
            if (node is! Map) continue;
            final item = Map<String, dynamic>.from(node);
            final children = item.remove('children');
            // The tree nesting is authoritative. Some API payloads include parent: 0 even on child nodes.
            item['parent'] = parentId;
            flattened.add(item);
            if (children is List) {
              final id = (item['id'] as num?)?.toInt() ?? 0;
              flatten(children, id);
            }
          }
        }

        flatten(data['category_tree'] as List, 0);
        if (flattened.isNotEmpty) return flattened;
      }

      // Backward compatibility with API releases that only return a flat list.
      final flat = data is Map ? data['categories'] : null;
      if (flat is List && flat.isNotEmpty) return flat;
    } catch (_) {
      // Fall back to the public WooCommerce Store API if mobile API is older
      // or temporarily unavailable.
    }

    final allCategories = <dynamic>[];
    try {
      for (var page = 1; page <= 20; page++) {
        final storeUri = Uri.parse(
          'https://saholatbazar.com/wp-json/wc/store/v1/products/categories',
        ).replace(
          queryParameters: {
            'page': '$page',
            'per_page': '100',
            'hide_empty': 'false',
          },
        );

        final response = await _client
            .get(
              storeUri,
              headers: const {'Accept': 'application/json'},
            )
            .timeout(const Duration(seconds: 30));

        if (response.statusCode < 200 || response.statusCode >= 300) {
          break;
        }

        final decoded = jsonDecode(response.body);
        if (decoded is! List || decoded.isEmpty) break;

        allCategories.addAll(decoded);
        if (decoded.length < 100) break;
      }
    } catch (_) {
      // Keep an empty result; the screen already displays its retry state.
    }

    return allCategories;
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

  Future<Map<String, dynamic>> walletTransactions({
    int page = 1,
    int perPage = 20,
  }) async {
    final data = await _request(
      'GET',
      '/wallet/transactions',
      query: {
        'page': '$page',
        'per_page': '$perPage',
      },
    );
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> walletSettings() async {
    final data = await _request('GET', '/wallet/settings');
    if (data is! Map) throw ApiException('Invalid wallet settings response.');
    final root = Map<String, dynamic>.from(data);
    final nested = root['settings'];
    return nested is Map ? Map<String, dynamic>.from(nested) : root;
  }

  Future<List<dynamic>> walletAccounts() async {
    final data = await _request('GET', '/wallet/accounts');
    dynamic rows;
    if (data is List) {
      rows = data;
    } else if (data is Map) {
      rows = data['accounts'] ??
          data['payout_accounts'] ??
          data['saved_accounts'] ??
          data['items'];
      if (rows is Map) {
        rows = rows['data'] ?? rows['items'] ?? rows.values.toList();
      }
    }
    if (rows is! List) return <dynamic>[];
    return rows.whereType<Map>().map((raw) {
      final account = Map<String, dynamic>.from(raw);
      // Accept the account key variants returned by wallet API releases.
      account['id'] ??= account['account_id'] ?? account['payout_account_id'];
      account['title'] ??= account['account_title'] ?? account['account_name'] ?? account['holder_name'];
      account['number'] ??= account['account_number'] ?? account['iban'] ?? account['mobile_number'];
      account['method'] ??= account['method_id'] ?? account['payout_method'];
      account['method_label'] ??= account['method_name'] ?? account['payout_method_label'];
      account['bank_name'] ??= account['bank'] ?? '';
      return account;
    }).toList();
  }

  Future<Map<String, dynamic>> saveWalletAccount({
    required String method,
    required String title,
    required String number,
    String bankName = '',
  }) async {
    final data = await _request('POST', '/wallet/accounts', body: {
      'method': method,
      'title': title.trim(),
      'number': number.trim(),
      'bank_name': bankName.trim(),
    });
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> deleteWalletAccount(String accountId) async {
    final data = await _request(
      'DELETE',
      '/wallet/accounts',
      query: {'account_id': accountId},
    );
    return Map<String, dynamic>.from(data);
  }

  Future<List<dynamic>> walletTopups() async {
    final data = await _request('GET', '/wallet/topups');
    return (data is Map ? data['requests'] as List? : null) ?? [];
  }

  Future<Map<String, dynamic>> createWalletTopup({
    required num amount,
    required String method,
    required String senderNumber,
    required String transactionId,
    String? receiptPath,
  }) async {
    if (receiptPath == null || receiptPath.isEmpty) {
      final data = await _request('POST', '/wallet/topups', body: {
        'amount': amount,
        'method': method,
        'sender_number': senderNumber.trim(),
        'trx_id': transactionId.trim(),
      });
      return Map<String, dynamic>.from(data);
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/wallet/topups'),
    );
    request.headers['Accept'] = 'application/json';
    final savedToken = await token;
    if (savedToken != null && savedToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $savedToken';
    }
    request.fields.addAll({
      'amount': amount.toString(),
      'method': method,
      'sender_number': senderNumber.trim(),
      'trx_id': transactionId.trim(),
    });
    request.files.add(await http.MultipartFile.fromPath('receipt', receiptPath));

    late http.StreamedResponse streamed;
    try {
      streamed = await _client.send(request).timeout(const Duration(seconds: 40));
    } on TimeoutException {
      throw ApiException('Connection timed out. Please try again.');
    } on http.ClientException catch (e) {
      throw ApiException('Website connection error: ${e.message}');
    }
    final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 40));
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw ApiException('Website returned an invalid response. HTTP ${response.statusCode}', response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        (data is Map && data['success'] == false)) {
      final message = data is Map ? data['message']?.toString() : null;
      throw ApiException(message ?? 'Top-up request failed (${response.statusCode}).', response.statusCode);
    }
    if (data is! Map) throw ApiException('Invalid top-up response.');
    return Map<String, dynamic>.from(data);
  }

  Future<List<dynamic>> walletWithdrawals() async {
    final data = await _request('GET', '/wallet/withdrawals');
    return (data is Map ? data['requests'] as List? : null) ?? [];
  }

  Future<Map<String, dynamic>> createWalletWithdrawal({
    required num amount,
    required String accountId,
  }) async {
    final data = await _request('POST', '/wallet/withdrawals', body: {
      'amount': amount,
      'account_id': accountId,
    });
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> resellerCart() async {
    final data = await _request('GET', '/reseller/cart');
    if (data is! Map) throw ApiException('Invalid saved cart response.');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> mutateResellerCart({
    required String action,
    int productId = 0,
    int variationId = 0,
    int quantity = 0,
  }) async {
    final data = await _request('POST', '/reseller/cart', body: {
      'action': action,
      if (productId > 0) 'product_id': productId,
      if (variationId > 0) 'variation_id': variationId,
      if (quantity > 0) 'quantity': quantity,
    });
    if (data is! Map) throw ApiException('Invalid cart update response.');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> checkoutSettings() async {
    final data = await _request(
      'GET',
      '/reseller/checkout/settings',
    );

    return Map<String, dynamic>.from(data);
  }

  Future<List<String>> pakistanCities() async {
    final uri = Uri.parse(
      'https://saholatbazar.com/wp-json/sbrc/v1/cities',
    );

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(
          'City list request failed (HTTP ${response.statusCode}).',
          response.statusCode,
        );
      }

      final decoded = jsonDecode(response.body);
      if (decoded is! List) {
        throw ApiException('Website returned an invalid city list.');
      }

      return decoded
          .map((value) => value.toString().trim())
          .where((value) => value.isNotEmpty)
          .toSet()
          .toList();
    } on TimeoutException {
      throw ApiException('City list request timed out.');
    } on http.ClientException catch (e) {
      throw ApiException('City list connection error: ${e.message}');
    } on FormatException {
      throw ApiException('Website returned invalid city data.');
    }
  }

  Future<Map<String, dynamic>> uploadCheckoutSlip(String path) async {
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/reseller/checkout/slip'),
    );
    request.headers['Accept'] = 'application/json';
    final savedToken = await token;
    if (savedToken != null && savedToken.isNotEmpty) {
      request.headers['Authorization'] = 'Bearer $savedToken';
    }
    request.files.add(await http.MultipartFile.fromPath('slip', path));
    late http.StreamedResponse streamed;
    try {
      streamed = await _client.send(request).timeout(const Duration(seconds: 40));
    } on TimeoutException {
      throw ApiException('Payment-slip upload timed out. Please try again.');
    } on http.ClientException catch (e) {
      throw ApiException('Payment-slip upload connection error: ${e.message}');
    }
    final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 40));
    dynamic data;
    try {
      data = jsonDecode(response.body);
    } catch (_) {
      throw ApiException('Website returned an invalid payment-slip response.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300 ||
        (data is Map && data['success'] == false)) {
      final message = data is Map ? data['message']?.toString() : null;
      throw ApiException(message ?? 'Payment-slip upload failed (HTTP ${response.statusCode}).', response.statusCode);
    }
    if (data is! Map) throw ApiException('Invalid payment-slip upload response.');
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
      allowCreatedOrder: true,
    );

    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> orders({
    int page = 1,
    int perPage = 20,
  }) async {
    final data = await _request(
      'GET',
      '/reseller/orders',
      query: {
        'page': '$page',
        'per_page': '$perPage',
      },
    );

    return Map<String, dynamic>.from(data);
  }

  /// Read-only reseller dashboard backed by the existing Reseller Dropship ledger.
  Future<Map<String, dynamic>> resellerDashboard({
    String view = 'orders',
    int page = 1,
    int perPage = 20,
    String stage = '',
    String from = '',
    String to = '',
  }) async {
    final query = <String, String>{
      'view': view,
      'page': '$page',
      'per_page': '$perPage',
    };
    if (stage.isNotEmpty) query['stage'] = stage;
    if (from.isNotEmpty) query['from'] = from;
    if (to.isNotEmpty) query['to'] = to;
    final data = await _request('GET', '/reseller/dashboard', query: query);
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> supportCategories() async {
    final data = await _request('GET', '/support/categories');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> supportTickets({int page = 1, int perPage = 20}) async {
    final data = await _request('GET', '/support/tickets', query: {
      'page': '$page', 'per_page': '$perPage',
    });
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> supportTicket(int id) async {
    final data = await _request('GET', '/support/tickets/$id');
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> createSupportTicket({
    required String subject,
    required String message,
    required String category,
    int orderId = 0,
    Map<String, String> fields = const {},
  }) async {
    final data = await _request('POST', '/support/tickets', body: {
      'subject': subject,
      'message': message,
      'category': category,
      'order_id': orderId,
      'fields': fields,
    });
    return Map<String, dynamic>.from(data);
  }

  Future<Map<String, dynamic>> replySupportTicket(int id, String message) async {
    final data = await _request('POST', '/support/tickets/$id/replies', body: {
      'message': message,
    });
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
