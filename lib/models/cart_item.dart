import 'product.dart';

class CartItem {
  final Product product;
  final int variationId;
  final String variationLabel;
  final double? variationPrice;
  int quantity;
  CartItem({required this.product, this.variationId = 0, this.variationLabel = '', this.variationPrice, this.quantity = 1});
  String get key => '${product.id}:$variationId';
  double get unitPrice => variationPrice ?? (double.tryParse(product.price) ?? 0);
  double get lineTotal => unitPrice * quantity;
  Map<String, dynamic> toOrderJson() => {'product_id': product.id, 'variation_id': variationId, 'quantity': quantity};
}
