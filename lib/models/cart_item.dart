import 'product.dart';

class CartItem {
  final Product product;
  final int variationId;
  final String variationLabel;
  final double? variationPrice;
  final String? variationStockStatus;
  int quantity;
  CartItem({required this.product, this.variationId = 0, this.variationLabel = '', this.variationPrice, this.variationStockStatus, this.quantity = 1});
  String get stockStatus => variationStockStatus ?? product.stockStatus;
  String get key => '${product.id}:$variationId';
  double get unitPrice => variationPrice ?? (double.tryParse(product.price) ?? 0);
  double get lineTotal => unitPrice * quantity;
  Map<String, dynamic> toJson() => {
    'product': product.toJson(),
    'variation_id': variationId,
    'variation_label': variationLabel,
    'variation_price': variationPrice,
    'variation_stock_status': variationStockStatus,
    'quantity': quantity,
  };

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final rawProduct = json['product'];
    if (rawProduct is! Map) throw const FormatException('Invalid saved cart product');
    return CartItem(
      product: Product.fromJson(Map<String, dynamic>.from(rawProduct)),
      variationId: (json['variation_id'] as num?)?.toInt() ?? 0,
      variationLabel: json['variation_label']?.toString() ?? '',
      variationPrice: double.tryParse(json['variation_price']?.toString() ?? ''),
      variationStockStatus: json['variation_stock_status']?.toString(),
      quantity: ((json['quantity'] as num?)?.toInt() ?? 1).clamp(1, 999).toInt(),
    );
  }

  Map<String, dynamic> toOrderJson() => {'product_id': product.id, 'variation_id': variationId, 'quantity': quantity};
}
