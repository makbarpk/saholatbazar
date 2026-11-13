class Product {
  final int id;
  final String name;
  final String type;
  final String price;
  final String image;
  final String stockStatus;
  final String sku;
  final bool isMarketplaceVendor;
  final String storeName;
  final double? storeRating;
  final int? ratingCount;

  const Product({required this.id, required this.name, required this.type, required this.price, required this.image, required this.stockStatus, required this.sku, this.isMarketplaceVendor = false, this.storeName = '', this.storeRating, this.ratingCount});

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'type': type, 'price': price, 'image': image,
    'stock_status': stockStatus, 'sku': sku,
    'is_marketplace_vendor': isMarketplaceVendor, 'store_name': storeName,
    'store_rating': storeRating, 'rating_count': ratingCount,
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: (json['id'] as num?)?.toInt() ?? 0,
    name: json['name']?.toString() ?? 'Product',
    type: json['type']?.toString() ?? 'simple',
    price: json['price']?.toString() ?? '0',
    image: json['image']?.toString() ?? '',
    stockStatus: json['stock_status']?.toString() ?? '',
    sku: json['sku']?.toString() ?? '',
    isMarketplaceVendor: json['is_marketplace_vendor'] == true,
    storeName: json['store_name']?.toString() ?? '',
    storeRating: double.tryParse(json['store_rating']?.toString() ?? ''),
    ratingCount: (json['rating_count'] as num?)?.toInt(),
  );
}

class Category {
  final int id;
  final String name;
  final String slug;
  final int parent;
  final int count;
  final String image;

  const Category({
    required this.id,
    required this.name,
    required this.slug,
    required this.parent,
    required this.count,
    required this.image,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    final rawImage = json['image'];
    String imageUrl = '';

    if (rawImage is Map) {
      imageUrl = rawImage['thumbnail']?.toString() ??
          rawImage['src']?.toString() ??
          '';
    } else if (rawImage != null) {
      imageUrl = rawImage.toString();
    }

    final cleanName = (json['name']?.toString() ?? '')
        .replaceAll('&amp;', '&')
        .replaceAll('&#038;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&#8217;', '’')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');

    return Category(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: cleanName,
      slug: json['slug']?.toString() ?? '',
      parent: (json['parent'] as num?)?.toInt() ?? 0,
      count: (json['count'] as num?)?.toInt() ?? 0,
      image: imageUrl,
    );
  }
}
