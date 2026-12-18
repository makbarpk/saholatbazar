import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';
import '../widgets/brand_logo.dart';
import 'home_screen.dart';
import 'cart_screen.dart';
import 'wallet_screen.dart';
import 'account_screen.dart';
import 'orders_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final GlobalKey<ScaffoldState> scaffoldKey = GlobalKey<ScaffoldState>();
  int index = 0;
  late final List<Widget> pages;

  @override
  void initState() {
    super.initState();
    pages = [
      HomeScreen(
        onNavigate: (target) => setState(() => index = target),
        onOpenMenu: () => scaffoldKey.currentState?.openDrawer(),
      ),
      const OrdersScreen(),
      const CartScreen(),
      const WalletScreen(),
      const AccountScreen(),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      if (state.products.isEmpty) state.loadStorefront();
    });
  }

  void _go(int target) {
    Navigator.of(context).pop();
    setState(() => index = target);
  }

  Widget _drawerItem(IconData icon, String label, int target) {
    final selected = index == target;
    return ListTile(
      leading: Icon(icon, color: selected ? brandMaroon : Colors.black54),
      title: Text(label, style: TextStyle(
        color: selected ? brandMaroon : Colors.black87,
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      )),
      selected: selected,
      selectedTileColor: const Color(0xFFF8EFF3),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: () => _go(target),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isReseller = context.watch<AppState>().isReseller;
    final targets = isReseller ? <int>[0, 1, 2, 3, 4] : <int>[0, 2, 4];
    final activeIndex = targets.contains(index) ? index : 0;
    final selected = targets.indexOf(activeIndex);
    return Scaffold(
    key: scaffoldKey,
    drawer: Drawer(
      backgroundColor: const Color(0xFFFFFCFD),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [brandMaroon, Color(0xFF9C4264)]),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(22)),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BrandLogo(size: 62),
                  SizedBox(height: 14),
                  Text('SAHOLAT BAZAR', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900, letterSpacing: .8)),
                  SizedBox(height: 4),
                  Text('Your reseller workspace', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(children: [
                _drawerItem(Icons.storefront_outlined, 'Shop', 0),
                if (isReseller) _drawerItem(Icons.receipt_long_outlined, 'My Orders', 1),
                _drawerItem(Icons.shopping_cart_outlined, 'My Cart', 2),
                if (isReseller) _drawerItem(Icons.account_balance_wallet_outlined, 'My Wallet', 3),
                _drawerItem(Icons.person_outline, 'My Account', 4),
              ]),
            ),
            const Spacer(),
            const Divider(height: 1),
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text('Saholat Bazar • Shop, Resell, Earn', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black45, fontSize: 11)),
            ),
          ],
        ),
      ),
    ),
    body: SafeArea(bottom: false, child: IndexedStack(index: activeIndex, children: pages)),
    bottomNavigationBar: SafeArea(
      top: false,
      child: NavigationBar(
        height: 70,
        backgroundColor: Colors.white,
        indicatorColor: const Color(0xFFF2E3E9),
        selectedIndex: selected,
        onDestinationSelected: (v) => setState(() => index = targets[v]),
        destinations: isReseller ? const [
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Shop'),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'Orders'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), selectedIcon: Icon(Icons.shopping_cart), label: 'Cart'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'Wallet'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ] : const [
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Shop'),
          NavigationDestination(icon: Icon(Icons.shopping_cart_outlined), selectedIcon: Icon(Icons.shopping_cart), label: 'Cart'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
        ],
      ),
    ),
  );
  }
}
