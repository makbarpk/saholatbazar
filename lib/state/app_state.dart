
import 'dart:convert';

import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api;

  AppState(this.api);

  int _sessionVersion = 0;

  bool isLoggedIn = false;
  bool busy = false;
  String? error;

  Map<String, dynamic>? user;

  String get accountType => (user?['account_type'] ?? '').toString().trim().toLowerCase();
  List<String> get accountRoles => user?['roles'] is List
      ? (user!['roles'] as List).map((role) => role.toString().trim().toLowerCase()).toList()
      : <String>[];
  // Customer, approved Reseller and Retailer accounts all use the shared Phase 1 workspace.
  // The API still keeps vendor, pending-reseller and privileged staff accounts separate.
  bool get isReseller => const {'customer', 'reseller', 'retailer'}.contains(accountType) ||
      accountRoles.any((role) => const {'customer', 'sb_reseller', 'sb_retailer'}.contains(role));
  bool get isRetailer => accountType == 'retailer' || accountRoles.contains('sb_retailer');

  final List<CartItem> cart = [];
  static const String _cartStorageKey = 'sb_reseller_cart_v1';
  static const String _userStorageKey = 'sb_reseller_user_v1';
  final FlutterSecureStorage _cartStorage = const FlutterSecureStorage();

  Future<void> _restoreCart() async {
    try {
      final saved = await _cartStorage.read(key: _cartStorageKey);
      if (saved == null || saved.isEmpty) return;
      final decoded = jsonDecode(saved);
      if (decoded is! List) return;
      cart
        ..clear()
        ..addAll(decoded.whereType<Map>().map((item) => CartItem.fromJson(Map<String, dynamic>.from(item))).where((item) => item.product.id > 0));
    } catch (_) {
      // Ignore corrupt/old cart data; the storefront remains usable.
      cart.clear();
    }
  }

  Future<void> _persistCart() async {
    try {
      await _cartStorage.write(
        key: _cartStorageKey,
        value: jsonEncode(cart.map((item) => item.toJson()).toList()),
      );
    } catch (_) {
      // Cart actions should remain available if local storage is unavailable.
    }
  }


  Future<void> _replaceCartFromServer(Map<String, dynamic> response) async {
    final rows = response['items'];
    if (rows is! List) return;
    final restored = <CartItem>[];
    for (final raw in rows) {
      if (raw is! Map) continue;
      final row = Map<String, dynamic>.from(raw);
      final productId = (row['product_id'] as num?)?.toInt() ?? 0;
      if (productId < 1) continue;
      final product = Product.fromJson({
        'id': productId,
        'name': row['name'] ?? 'Product',
        'type': row['type'] ?? 'simple',
        'price': row['price']?.toString() ?? '0',
        'image': row['image'] ?? '',
        'stock_status': row['stock_status'] ?? '',
        'sku': '',
      });
      final attributes = row['attributes'];
      final variationLabel = attributes is Map
          ? attributes.values.map((value) => value.toString()).where((value) => value.isNotEmpty).join(' / ')
          : (row['variation_name']?.toString() ?? '');
      restored.add(CartItem(
        product: product,
        variationId: (row['variation_id'] as num?)?.toInt() ?? 0,
        variationLabel: variationLabel,
        variationPrice: double.tryParse(row['price']?.toString() ?? ''),
        variationStockStatus: row['stock_status']?.toString(),
        quantity: ((row['quantity'] as num?)?.toInt() ?? 1).clamp(1, 100).toInt(),
      ));
    }
    cart..clear()..addAll(restored);
    await _persistCart();
    notifyListeners();
  }

  Future<void> _restoreAccountCart() async {
    if (!isLoggedIn || !isReseller) return;
    final sessionVersion = _sessionVersion;
    final saved = await api.resellerCart();
    if (sessionVersion != _sessionVersion || !isLoggedIn) return;
    final rows = saved['items'];
    if (rows is List && rows.isNotEmpty) {
      await _replaceCartFromServer(saved);
      return;
    }
    final localItems = cart.toList();
    if (localItems.isNotEmpty) {
      for (final item in localItems) {
        if (sessionVersion != _sessionVersion || !isLoggedIn) return;
        await api.mutateResellerCart(
          action: 'set_quantity',
          productId: item.product.id,
          variationId: item.variationId,
          quantity: item.quantity,
        );
      }
      final refreshed = await api.resellerCart();
      if (sessionVersion == _sessionVersion && isLoggedIn) {
        await _replaceCartFromServer(refreshed);
      }
    } else {
      await _replaceCartFromServer(saved);
    }
  }

  Future<void> _cartSyncQueue = Future<void>.value();

  void _queueCartMutation({
    required String action,
    int productId = 0,
    int variationId = 0,
    int quantity = 0,
  }) {
    if (!isLoggedIn || !isReseller) return;
    final sessionVersion = _sessionVersion;
    _cartSyncQueue = _cartSyncQueue.then((_) async {
      if (!isLoggedIn || sessionVersion != _sessionVersion) return;
      try {
        await api.mutateResellerCart(
          action: action,
          productId: productId,
          variationId: variationId,
          quantity: quantity,
        );
        if (sessionVersion == _sessionVersion) cartSyncError = null;
      } catch (e) {
        if (sessionVersion == _sessionVersion) cartSyncError = e.toString();
      }
    }).catchError((_) {});
  }

  List<Product> products = [];
  List<Category> categories = [];

  bool loadingMoreProducts = false;
  bool hasMoreProducts = true;
  int _productsPage = 1;
  String _activeSearch = '';
  int _activeCategory = 0;

  Map<String, dynamic>? walletData;
  bool syncingAccount = false;
  String? accountSyncError;
  String? cartSyncError;

  Future<void> restoreSession() async {
    final sessionVersion = _sessionVersion;
    await _restoreCart();
    if (sessionVersion != _sessionVersion) return;

    final saved = await api.token;
    if (sessionVersion != _sessionVersion || saved == null || saved.isEmpty) return;

    // Restore the locally saved session immediately. A temporary network
    // outage must not turn a returning customer into a guest.
    try {
      final savedUser = await _cartStorage.read(key: _userStorageKey);
      if (savedUser != null && savedUser.isNotEmpty) {
        final decodedUser = jsonDecode(savedUser);
        if (decodedUser is Map) {
          user = Map<String, dynamic>.from(decodedUser);
        }
      }
    } catch (_) {
      // A damaged profile cache must not remove the saved login token.
    }
    if (sessionVersion != _sessionVersion) return;
    isLoggedIn = true;
    notifyListeners();

    try {
      final result = await api.me();
      if (sessionVersion != _sessionVersion) return;
      user = Map<String, dynamic>.from(result['user'] ?? result);
      await _cartStorage.write(key: _userStorageKey, value: jsonEncode(user));
      if (isReseller) {
        try { await _restoreAccountCart(); } catch (e) { cartSyncError = e.toString(); }
        try {
          await loadWallet();
        } catch (e) {
          if (sessionVersion == _sessionVersion) accountSyncError = e.toString();
        }
      }
    } catch (e) {
      if (sessionVersion == _sessionVersion) {
        if (e is ApiException && e.statusCode == 401) {
          // The website explicitly rejected/revoked this token. Only this
          // server-side invalidation (or the customer's own logout) ends it.
          await api.clearToken();
          await _cartStorage.delete(key: _userStorageKey);
          isLoggedIn = false;
          user = null;
          walletData = null;
        } else {
          // Keep the customer signed in; retry website sync later.
          accountSyncError = e.toString();
        }
      }
    }

    if (sessionVersion == _sessionVersion) notifyListeners();
  }

  Future<void> login(String email, String password) async {
    final sessionVersion = ++_sessionVersion;
    busy = true;
    error = null;
    notifyListeners();

    try {
      final result = await api.login(email, password);
      if (sessionVersion != _sessionVersion) return;

      user = Map<String, dynamic>.from(
        result['user'] ?? {},
      );

      isLoggedIn = true;
      await _cartStorage.write(key: _userStorageKey, value: jsonEncode(user));

      // Verify the token against the live website and replace any partial
      // login payload with the canonical account profile.
      try {
        final profile = await api.me();
        if (sessionVersion != _sessionVersion) return;
        user = Map<String, dynamic>.from(profile['user'] ?? profile);
        await _cartStorage.write(key: _userStorageKey, value: jsonEncode(user));
      } catch (e) {
        // A rejected token is not a successful login. Network/server errors
        // may still allow the account to continue and refresh later.
        if (e is ApiException && e.statusCode == 401) {
          try {
            await api.clearToken();
          } catch (_) {}
          if (sessionVersion == _sessionVersion) {
            isLoggedIn = false;
            user = null;
            walletData = null;
            await _cartStorage.delete(key: _userStorageKey);
          }
          throw ApiException('Login session was rejected. Please sign in again.', 401);
        }
      }

      if (isReseller) {
        try {
          await loadWallet();
          accountSyncError = null;
        } catch (e) {
          if (sessionVersion == _sessionVersion) accountSyncError = e.toString();
        }
      }

      if (sessionVersion == _sessionVersion) {
        if (isReseller) {
          try { await _restoreAccountCart(); } catch (e) { cartSyncError = e.toString(); }
        }
        await loadStorefront();
      }
    } catch (e) {
      if (sessionVersion == _sessionVersion) error = e.toString();
      rethrow;
    } finally {
      if (sessionVersion == _sessionVersion) {
        busy = false;
        notifyListeners();
      }
    }
  }

  int _storefrontRequestId = 0;

  Future<void> loadStorefront({
    int category = 0,
    String search = '',
  }) async {
    _productsPage = 1;
    _activeSearch = search;
    _activeCategory = category;
    hasMoreProducts = true;
    loadingMoreProducts = false;
    final requestId = ++_storefrontRequestId;
    busy = true;
    error = null;
    notifyListeners();

    String? productError;
    String? categoryError;

    try {
      final result = await api.products(
        page: 1,
        category: category,
        search: search,
      );
      if (requestId != _storefrontRequestId) return;
      products = result
          .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
          .where((product) => product.id > 0)
          .toList();
      _productsPage = 1;
      hasMoreProducts = result.length >= 24;
    } catch (e) {
      productError = e.toString();
      if (requestId == _storefrontRequestId) products = [];
    }

    // Categories are static storefront data; do not reload them on every
    // category tap. This also prevents a slower old request replacing
    // the products for the category the customer selected most recently.
    if (categories.isEmpty) {
      try {
        final result = await api.categories();
        if (requestId != _storefrontRequestId) return;
        categories = result
            .map((e) => Category.fromJson(Map<String, dynamic>.from(e)))
            .where((categoryItem) => categoryItem.id > 0)
            .toList();
      } catch (e) {
        categoryError = e.toString();
      }
    }

    if (requestId != _storefrontRequestId) return;

    if (productError != null && categoryError != null) {
      error = 'Products: $productError\\nCategories: $categoryError';
    } else if (productError != null) {
      error = productError;
    } else if (categoryError != null) {
      error = categoryError;
    }

    busy = false;
    notifyListeners();
  }

  Future<void> loadMoreProducts({String search = ''}) async {
    if (busy || loadingMoreProducts || !hasMoreProducts) return;
    if (search != _activeSearch) return;

    final requestId = _storefrontRequestId;
    final nextPage = _productsPage + 1;
    loadingMoreProducts = true;
    notifyListeners();

    try {
      final result = await api.products(
        page: nextPage,
        category: _activeCategory,
        search: _activeSearch,
      );

      if (requestId != _storefrontRequestId) return;

      final existingIds = products.map((product) => product.id).toSet();
      final newProducts = result
          .map((item) => Product.fromJson(Map<String, dynamic>.from(item)))
          .where((product) => product.id > 0 && !existingIds.contains(product.id))
          .toList();

      products.addAll(newProducts);
      _productsPage = nextPage;
      hasMoreProducts = result.length >= 24 && newProducts.isNotEmpty;
    } catch (e) {
      error = e.toString();
    } finally {
      if (requestId == _storefrontRequestId) {
        loadingMoreProducts = false;
        notifyListeners();
      }
    }
  }

  bool addToCart(
    Product product, {
    int variationId = 0,
    String variationLabel = '',
    double? variationPrice,
    String? variationStockStatus,
  }) {
    final effectiveStockStatus = variationStockStatus ?? product.stockStatus;
    if (effectiveStockStatus.toLowerCase() == 'outofstock') {
      return false;
    }

    final key = '${product.id}:$variationId';

    final existing = cart.where((e) => e.key == key).firstOrNull;

    if (existing != null) {
      existing.quantity++;
    } else {
      cart.add(
        CartItem(
          product: product,
          variationId: variationId,
          variationLabel: variationLabel,
          variationPrice: variationPrice,
          variationStockStatus: variationStockStatus,
        ),
      );
    }

    notifyListeners();
    _persistCart();
    _queueCartMutation(action: 'add', productId: product.id, variationId: variationId, quantity: 1);
    return true;
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
    _persistCart();
    _queueCartMutation(action: 'clear');
  }

  bool changeQuantity(CartItem item, int delta) {
    // Re-check availability when increasing an item already in the cart.
    // Decreasing/removing must remain possible even if stock runs out.
    if (delta > 0 && item.stockStatus.toLowerCase() == 'outofstock') {
      return false;
    }

    item.quantity += delta;

    if (item.quantity <= 0) {
      cart.remove(item);
    }

    notifyListeners();
    _persistCart();
    if (item.quantity <= 0) {
      _queueCartMutation(action: 'remove', productId: item.product.id, variationId: item.variationId);
    } else {
      _queueCartMutation(action: 'set_quantity', productId: item.product.id, variationId: item.variationId, quantity: item.quantity);
    }
    return true;
  }

  double get cartSubtotal {
    return cart.fold(
      0,
      (sum, item) => sum + item.lineTotal,
    );
  }

  int get cartCount {
    return cart.fold(
      0,
      (sum, item) => sum + item.quantity,
    );
  }

  Future<void> updateProfile({
    required String name,
    required String phone,
  }) async {
    final sessionVersion = _sessionVersion;
    if (!isLoggedIn) throw ApiException('Please log in to update your profile.');
    final result = await api.updateProfile(name: name, phone: phone);
    if (sessionVersion != _sessionVersion || !isLoggedIn) return;
    final updatedUser = result['user'];
    if (updatedUser is Map) {
      user = Map<String, dynamic>.from(updatedUser);
      notifyListeners();
    }
  }

  Future<void> refreshAccount() async {
    if (!isLoggedIn || syncingAccount) return;
    final sessionVersion = _sessionVersion;
    syncingAccount = true;
    accountSyncError = null;
    notifyListeners();
    try {
      final profile = await api.me();
      if (sessionVersion != _sessionVersion || !isLoggedIn) return;
      user = Map<String, dynamic>.from(profile['user'] ?? profile);
      await _cartStorage.write(key: _userStorageKey, value: jsonEncode(user));
      if (isReseller) {
        try { await _restoreAccountCart(); } catch (e) { cartSyncError = e.toString(); }
        await loadWallet();
      }
    } catch (e) {
      if (e is ApiException && e.statusCode == 401 &&
          sessionVersion == _sessionVersion) {
        // Expired/revoked website sessions must return to guest mode.
        await logout();
      } else if (sessionVersion == _sessionVersion) {
        accountSyncError = e.toString();
      }
      rethrow;
    } finally {
      if (sessionVersion == _sessionVersion) {
        syncingAccount = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadWallet() async {
    if (!isLoggedIn || !isReseller) return;
    final sessionVersion = _sessionVersion;
    final result = await api.wallet();
    if (sessionVersion != _sessionVersion || !isLoggedIn) return;
    walletData = result;
    notifyListeners();
  }

  Future<void> logout() async {
    ++_sessionVersion;
    // Clear private account data in the UI immediately. A network failure
    // must never leave the previous reseller's wallet/profile visible.
    isLoggedIn = false;
    user = null;
    walletData = null;
    try { await _cartStorage.delete(key: _userStorageKey); } catch (_) {}
    accountSyncError = null;
    error = null;

    cart.clear();
    notifyListeners();
    await _persistCart();

    // The remote logout is best-effort; local account state is already
    // cleared and ApiService removes the locally stored access token.
    try {
      await api.logout();
    } catch (_) {
      // Keep the app logged out even if secure storage reports an error.
    }
    notifyListeners();
  }
}

extension FirstOrNullExtension<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
