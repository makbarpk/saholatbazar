
import 'package:flutter/foundation.dart' hide Category;

import '../models/cart_item.dart';
import '../models/product.dart';
import '../services/api_service.dart';

class AppState extends ChangeNotifier {
  final ApiService api;

  AppState(this.api);

  bool isLoggedIn = false;
  bool busy = false;
  String? error;

  Map<String, dynamic>? user;

  final List<CartItem> cart = [];

  List<Product> products = [];
  List<Category> categories = [];

  Map<String, dynamic>? walletData;

  Future<void> restoreSession() async {
    final saved = await api.token;

    if (saved == null || saved.isEmpty) return;

    try {
      final result = await api.me();

      user = Map<String, dynamic>.from(
        result['user'] ?? result,
      );

      isLoggedIn = true;
    } catch (_) {
      await api.clearToken();
      isLoggedIn = false;
    }

    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      final result = await api.login(email, password);

      user = Map<String, dynamic>.from(
        result['user'] ?? {},
      );

      isLoggedIn = true;

      await loadStorefront();
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> loadStorefront({
    int category = 0,
    String search = '',
  }) async {
    busy = true;
    error = null;
    notifyListeners();

    String? productError;
    String? categoryError;

    try {
      final result = await api.products(
        category: category,
        search: search,
      );

      products = result
          .map(
            (e) => Product.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    } catch (e) {
      productError = e.toString();
    }

    try {
      final result = await api.categories();

      categories = result
          .map(
            (e) => Category.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    } catch (e) {
      categoryError = e.toString();
    }

    if (productError != null && categoryError != null) {
      error = 'Products: $productError\nCategories: $categoryError';
    } else if (productError != null) {
      error = productError;
    } else if (categoryError != null) {
      error = categoryError;
    }

    busy = false;
    notifyListeners();
  }

  void addToCart(
    Product product, {
    int variationId = 0,
    String variationLabel = '',
    double? variationPrice,
  }) {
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
        ),
      );
    }

    notifyListeners();
  }

  void clearCart() {
    cart.clear();
    notifyListeners();
  }

  void changeQuantity(CartItem item, int delta) {
    item.quantity += delta;

    if (item.quantity <= 0) {
      cart.remove(item);
    }

    notifyListeners();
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

  Future<void> loadWallet() async {
    walletData = await api.wallet();
    notifyListeners();
  }

  Future<void> logout() async {
    await api.logout();

    isLoggedIn = false;
    user = null;

    cart.clear();

    notifyListeners();
  }
}

extension FirstOrNullExtension<E> on Iterable<E> {
  E? get firstOrNull => isEmpty ? null : first;
}
