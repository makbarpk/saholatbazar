import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override State<WalletScreen> createState() => _WalletScreenState();
}
class _WalletScreenState extends State<WalletScreen> {
  bool loading = true;
  String? error;
  @override void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) { if (context.read<AppState>().isLoggedIn) load(); else setState(() => loading = false); }); }
  Future<void> load() async {
    if (!context.read<AppState>().isLoggedIn) { if (mounted) setState(() => loading = false); return; }
    setState(() { loading = true; error = null; });
    try { await context.read<AppState>().loadWallet(); }
    catch (e) { error = e.toString(); }
    if (mounted) setState(() => loading = false);
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('My Wallet'), actions: [
      if (context.watch<AppState>().isLoggedIn) IconButton(onPressed: load, icon: const Icon(Icons.refresh)),
    ]),
    body: Consumer<AppState>(builder: (context, state, _) {
      if (!state.isLoggedIn) return Center(child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.account_balance_wallet_outlined, size: 56, color: Colors.black38),
          const SizedBox(height: 12),
          const Text('Login required', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Your wallet is available after logging in. You can continue browsing as a guest.', textAlign: TextAlign.center),
          const SizedBox(height: 18),
          FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())), child: const Text('LOGIN')),
        ]),
      ));
      if (loading) return const Center(child: CircularProgressIndicator());
      if (error != null) return Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(error!, textAlign: TextAlign.center)));
      final w = state.walletData ?? {};
      return ListView(padding: const EdgeInsets.all(16), children: [
        Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(gradient: const LinearGradient(colors: [brandMaroon, Color(0xFF9C4264)]), borderRadius: BorderRadius.circular(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('AVAILABLE WALLET BALANCE', style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1)),
          const SizedBox(height: 12),
          Text('Rs. ${w['balance'] ?? '0.00'}', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('Withdrawable: Rs. ${w['withdrawable'] ?? '0.00'}', style: const TextStyle(color: Colors.white70)),
        ])),
        const SizedBox(height: 16),
        const Text('Wallet is connected in read-only mode. Transactions and profit releases are managed by your existing Saholat Bazar wallet and reseller ledger.', style: TextStyle(color: Colors.black54, height: 1.5)),
      ]);
    }),
  );
}