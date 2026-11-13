import 'package:flutter/material.dart';
import '../models/product.dart';

class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  const ProductCard({super.key, required this.product, required this.onTap});
  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(16), onTap: onTap,
    child: Card(clipBehavior: Clip.antiAlias, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFEDE5E8))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Container(color: Colors.white, width: double.infinity, child: product.image.isNotEmpty ? Image.network(product.image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported_outlined, size: 42, color: Colors.black26)) : const Icon(Icons.shopping_bag_outlined, size: 42, color: Colors.black26))),
        Padding(padding: const EdgeInsets.fromLTRB(10, 9, 10, 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          const SizedBox(height: 5),
          Text('Rs. ${product.price}', style: const TextStyle(color: Color(0xFF6D1735), fontWeight: FontWeight.w800)),
          if (product.isMarketplaceVendor && product.storeName.isNotEmpty) ...[
            const SizedBox(height: 5),
            Row(children: [
              const Icon(Icons.storefront_outlined, size: 13, color: Colors.black54),
              const SizedBox(width: 4),
              Expanded(child: Text('Sold by ${product.storeName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: Colors.black54))),
            ]),
            if (product.storeRating != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Row(children: [
                  const Icon(Icons.star, size: 13, color: Color(0xFFFFB300)),
                  const SizedBox(width: 3),
                  Text(product.storeRating!.toStringAsFixed(1), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700)),
                  if (product.ratingCount != null && product.ratingCount! > 0)
                    Text(' (${product.ratingCount})', style: const TextStyle(fontSize: 10, color: Colors.black54)),
                ]),
              )
            else
              const Padding(padding: EdgeInsets.only(top: 3), child: Text('No rating yet', style: TextStyle(fontSize: 10, color: Colors.black45))),
          ],
        ])),
      ])),
  );
}
