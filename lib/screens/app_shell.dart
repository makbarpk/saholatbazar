import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import 'home_screen.dart';
import 'cart_screen.dart';
import 'wallet_screen.dart';
import 'account_screen.dart';
import 'orders_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override State<AppShell> createState() => _AppShellState();
}
class _AppShellState extends State<AppShell> {
  int index = 0;
  late final List<Widget> pages;
  @override void initState() {
    super.initState();
    pages = [
      HomeScreen(onNavigate: (target) => setState(() => index = target)),
      const OrdersScreen(), const CartScreen(), const WalletScreen(), const AccountScreen(),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      if (state.products.isEmpty) state.loadStorefront();
    });
  }
  @override Widget build(BuildContext context) => Scaffold(
    body: SafeArea(bottom: false, child: IndexedStack(index: index, children: pages)),
    bottomNavigationBar: SafeArea(
      top: false,
      child: NavigationBar(
        height: 70,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFF2E3E9),
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Shop'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), selectedIcon: Icon(Icons.shopping_cart), label: 'Cart'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    ),
  );
}
