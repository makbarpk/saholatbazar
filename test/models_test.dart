import 'package:flutter_test/flutter_test.dart';
import 'package:saholat_bazar_reseller/models/cart_item.dart';
import 'package:saholat_bazar_reseller/models/product.dart';

void main() {
  group('Product model', () {
    test('round-trips marketplace seller details', () {
      const product = Product(
        id: 42,
        name: 'Test product',
        type: 'variable',
        price: '1250',
        image: 'https://example.com/product.jpg',
        stockStatus: 'instock',
        sku: 'SB-42',
        isMarketplaceVendor: true,
        storeName: 'Demo Store',
        storeRating: 4.5,
        ratingCount: 12,
      );

      final restored = Product.fromJson(product.toJson());

      expect(restored.id, 42);
      expect(restored.isMarketplaceVendor, isTrue);
      expect(restored.storeName, 'Demo Store');
      expect(restored.storeRating, 4.5);
      expect(restored.ratingCount, 12);
    });

    test('uses safe defaults for missing API fields', () {
      final product = Product.fromJson(<String, dynamic>{});

      expect(product.id, 0);
      expect(product.name, 'Product');
      expect(product.price, '0');
      expect(product.isMarketplaceVendor, isFalse);
      expect(product.storeName, isEmpty);
    });
  });

  group('CartItem model', () {
    test('round-trips variation, price and stock status', () {
      final item = CartItem(
        product: const Product(
          id: 7,
          name: 'Variable item',
          type: 'variable',
          price: '1000',
          image: '',
          stockStatus: 'instock',
          sku: '',
        ),
        variationId: 71,
        variationLabel: 'Large / Black',
        variationPrice: 1350,
        variationStockStatus: 'outofstock',
        quantity: 2,
      );

      final restored = CartItem.fromJson(item.toJson());

      expect(restored.key, '7:71');
      expect(restored.variationLabel, 'Large / Black');
      expect(restored.unitPrice, 1350);
      expect(restored.lineTotal, 2700);
      expect(restored.stockStatus, 'outofstock');
      expect(restored.toOrderJson(), {
        'product_id': 7,
        'variation_id': 71,
        'quantity': 2,
      });
    });

    test('clamps restored quantity to a safe range', () {
      final product = const Product(
        id: 9,
        name: 'Item',
        type: 'simple',
        price: '10',
        image: '',
        stockStatus: 'instock',
        sku: '',
      );

      final tooSmall = CartItem.fromJson({
        'product': product.toJson(),
        'quantity': 0,
      });
      final tooLarge = CartItem.fromJson({
        'product': product.toJson(),
        'quantity': 5000,
      });

      expect(tooSmall.quantity, 1);
      expect(tooLarge.quantity, 999);
    });

    test('rejects malformed saved cart entries', () {
      expect(
        () => CartItem.fromJson({'product': 'not-a-product'}),
        throwsFormatException,
      );
    });
  });

  group('Category model', () {
    test('decodes category image and common HTML entities', () {
      final category = Category.fromJson({
        'id': 3,
        'name': 'Women&#039;s &amp; Girls',
        'slug': 'women',
        'parent': 0,
        'count': 8,
        'image': {
          'thumbnail': 'https://example.com/category.jpg',
        },
      });

      expect(category.name, "Women's & Girls");
      expect(category.image, 'https://example.com/category.jpg');
      expect(category.count, 8);
    });
  });
}
