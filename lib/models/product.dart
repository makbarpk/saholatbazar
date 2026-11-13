class Product {
  final int id;
  final String name;
  final String type;
  final String price;
  final String image;
  final String stockStatus;
  final String sku;

  const Product({required this.id, required this.name, required this.type, required this.price, required this.image, required this.stockStatus, required this.sku});

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: json['name']?.toString() ?? 'Product',
    type: json['type']?.toString() ?? 'simple',
    price: json['price']?.toString() ?? '0',
    image: json['image']?.toString() ?? '',
    stockStatus: json['stock_status']?.toString() ?? '',
    sku: json['sku']?.toString() ?? '',
  );
}

class Category {
  final int id;
  final String name;
  final String image;
  const Category({required this.id, required this.name, required this.image});
  factory Category.fromJson(Map<String, dynamic> json) => Category(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: json['name']?.toString() ?? '',
    image: json['image']?.toString() ?? '',
  );
}
