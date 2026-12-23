import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('My Cart')),
    body: Consumer<AppState>(builder: (context, state, _) {
      if (state.cart.isEmpty) return const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.shopping_cart_outlined, size: 64, color: Colors.black26), SizedBox(height: 12), Text('Your cart is empty') ]));
      return Column(children: [Expanded(child: ListView.separated(padding: const EdgeInsets.all(16), itemCount: state.cart.length, separatorBuilder: (_, __) => const SizedBox(height: 10), itemBuilder: (_, i) {
        final item = state.cart[i];
        return Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 68, height: 68, child: item.product.image.isNotEmpty ? Image.network(item.product.image, fit: BoxFit.cover) : const Icon(Icons.image))),
          const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)), if (item.variationLabel.isNotEmpty) Text(item.variationLabel, style: const TextStyle(fontSize: 11, color: Colors.black54)), Text('Rs. ${item.unitPrice.toStringAsFixed(0)}', style: const TextStyle(color: brandMaroon, fontWeight: FontWeight.bold))])),
          Row(children: [IconButton(onPressed: () => state.changeQuantity(item, -1), icon: const Icon(Icons.remove_circle_outline)), Text('${item.quantity}', style: const TextStyle(fontWeight: FontWeight.bold)), IconButton(onPressed: () {
            final increased = state.changeQuantity(item, 1);
            if (!increased) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('This product is currently out of stock')),
              );
            }
          }, icon: const Icon(Icons.add_circle_outline))]),
        ]));
      })),
      Container(padding: const EdgeInsets.fromLTRB(18, 14, 18, 20), decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: Color(0xFFEDE5E8)))), child: Column(children: [Row(children: [const Text('Products subtotal'), const Spacer(), Text('Rs. ${state.cartSubtotal.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.w800))]), const SizedBox(height: 12), SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: brandMaroon, padding: const EdgeInsets.all(15)), onPressed: (!state.isLoggedIn || state.isReseller) ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen())) : null, child: Text(state.isReseller || !state.isLoggedIn ? 'PROCEED TO CHECKOUT' : 'RETAIL CHECKOUT NOT ENABLED')))])),
      ]);
    }));
}
