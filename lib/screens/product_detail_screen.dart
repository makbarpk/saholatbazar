import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../models/product.dart';
import '../state/app_state.dart';

class ProductDetailScreen extends StatefulWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});
  @override State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}
class _ProductDetailScreenState extends State<ProductDetailScreen> {
  Map<String, dynamic>? detail;
  int variationId = 0;
  String variationLabel = '';
  double? variationPrice;
  bool loading = true;
  @override void initState() { super.initState(); load(); }
  Future<void> load() async { try { final d = await context.read<AppState>().api.product(widget.product.id); if (mounted) setState(() { detail = d; loading = false; }); } catch (_) { if (mounted) setState(() => loading = false); } }
  @override Widget build(BuildContext context) {
    final p = widget.product;
    final variations = (detail?['variations'] as List?) ?? [];
    return Scaffold(appBar: AppBar(title: const Text('Product details')), body: loading ? const Center(child: CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
      ClipRRect(borderRadius: BorderRadius.circular(18), child: AspectRatio(aspectRatio: 1, child: Container(color: Colors.white, child: p.image.isNotEmpty ? Image.network(p.image, fit: BoxFit.contain) : const Icon(Icons.image, size: 80)))),
      const SizedBox(height: 16), Text(p.name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 7), Text('Rs. ${p.price}', style: const TextStyle(fontSize: 22, color: brandMaroon, fontWeight: FontWeight.w900)),
      const SizedBox(height: 12), Text(detail?['short_description']?.toString() ?? '', style: const TextStyle(height: 1.5)),
      if (variations.isNotEmpty) ...[
        const SizedBox(height: 18), const Text('Choose size / colour / variation', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8),
        ...variations.map((v) { final attrs = (v['attributes'] as Map?)?.entries.map((e) => '${e.key}: ${e.value}').join(' · ') ?? 'Variation'; final id = (v['id'] as num).toInt(); return RadioListTile<int>(value: id, groupValue: variationId, onChanged: (value) => setState(() { variationId = value ?? 0; variationLabel = attrs; variationPrice = double.tryParse(v['price']?.toString() ?? ''); }), title: Text(attrs), subtitle: Text('Rs. ${v['price'] ?? p.price} · ${v['stock_status'] ?? ''}')); }),
      ],
      const SizedBox(height: 24), FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: brandMaroon, padding: const EdgeInsets.all(16)), onPressed: (p.type == 'variable' && variationId == 0) ? null : () { context.read<AppState>().addToCart(p, variationId: variationId, variationLabel: variationLabel, variationPrice: variationPrice); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Added to cart'))); }, icon: const Icon(Icons.add_shopping_cart), label: const Text('ADD TO CART')),
    ]));
  }
}
