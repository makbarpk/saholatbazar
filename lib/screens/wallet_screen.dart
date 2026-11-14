import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool loading = true;
  bool loadingMore = false;
  bool requestInProgress = false;
  String? error;
  List<Map<String, dynamic>> transactions = [];
  int page = 1;
  int totalPages = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AppState>().isLoggedIn) {
        load();
      } else {
        setState(() => loading = false);
      }
    });
  }

  Future<void> _login() async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (!mounted) return;
    if (result == true || context.read<AppState>().isLoggedIn) {
      await load();
    }
  }

  Future<void> load({bool nextPage = false}) async {
    final state = context.read<AppState>();
    if (!state.isLoggedIn) {
      if (mounted) setState(() => loading = false);
      return;
    }
    if (requestInProgress) return;
    if (nextPage && page >= totalPages) return;

    final requestedUserId = state.user?['id']?.toString();
    final requestedPage = nextPage ? page + 1 : 1;
    requestInProgress = true;
    setState(() {
      if (nextPage) {
        loadingMore = true;
      } else {
        loading = true;
        error = null;
        page = 1;
      }
    });

    try {
      if (!nextPage) await state.loadWallet();
      final result = await state.api.walletTransactions(
        page: requestedPage,
        perPage: 20,
      );
      final rows = (result['transactions'] as List? ?? [])
          .whereType<Map>()
          .map((row) => Map<String, dynamic>.from(row))
          .toList();

      if (!mounted ||
          !context.read<AppState>().isLoggedIn ||
          context.read<AppState>().user?['id']?.toString() != requestedUserId) {
        return;
      }

      setState(() {
        if (nextPage) {
          final existingIds = transactions
              .map((item) => item['id']?.toString())
              .whereType<String>()
              .toSet();
          transactions.addAll(rows.where((item) {
            final id = item['id']?.toString();
            return id == null || !existingIds.contains(id);
          }));
        } else {
          transactions = rows;
        }
        page = requestedPage;
        totalPages = (result['total_pages'] as num?)?.toInt() ??
            (rows.length >= 20 ? requestedPage + 1 : requestedPage);
        error = null;
      });
    } catch (e) {
      if (mounted &&
          context.read<AppState>().isLoggedIn &&
          context.read<AppState>().user?['id']?.toString() == requestedUserId) {
        setState(() => error = e.toString());
      }
    } finally {
      requestInProgress = false;
      if (mounted) {
        setState(() {
          loading = false;
          loadingMore = false;
        });
      }
    }
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('My Wallet'),
          actions: [
            if (context.watch<AppState>().isLoggedIn)
              IconButton(
                onPressed: loading || loadingMore ? null : () => load(),
                tooltip: 'Refresh wallet',
                icon: const Icon(Icons.refresh),
              ),
          ],
        ),
        body: Consumer<AppState>(
          builder: (context, state, _) {
            if (!state.isLoggedIn) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.account_balance_wallet_outlined,
                          size: 56, color: Colors.black38),
                      const SizedBox(height: 12),
                      const Text('Login required',
                          style: TextStyle(
                              fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      const Text(
                        'Your wallet is available after logging in. You can continue browsing as a guest.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _login,
                        child: const Text('LOGIN'),
                      ),
                    ],
                  ),
                ),
              );
            }

            if (loading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (error != null && transactions.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: load,
                        icon: const Icon(Icons.refresh),
                        label: const Text('TRY AGAIN'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final wallet = state.walletData ?? {};
            return RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [brandMaroon, Color(0xFF9C4264)]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('AVAILABLE WALLET BALANCE',
                            style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                letterSpacing: 1)),
                        const SizedBox(height: 12),
                        Text('Rs. ${wallet['balance'] ?? '0.00'}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 30,
                                fontWeight: FontWeight.w900)),
                        const SizedBox(height: 8),
                        Text(
                            'Withdrawable: Rs. ${wallet['withdrawable'] ?? '0.00'}',
                            style: const TextStyle(color: Colors.white70)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text('Wallet Transactions',
                      style:
                          TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(error!,
                          style: const TextStyle(color: Colors.red)),
                    ),
                  if (transactions.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 28),
                      child: Center(child: Text('No wallet transactions yet')),
                    )
                  else
                    ...transactions.map((transaction) {
                      final type = transaction['type']?.toString() ?? '';
                      final isCredit = type == 'credit';
                      final amount =
                          transaction['amount']?.toString() ?? '0.00';
                      final label = transaction['source_label']?.toString() ??
                          transaction['source']?.toString() ??
                          'Wallet activity';
                      final note = transaction['note']?.toString() ?? '';
                      final date = _date(transaction['created_at']);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 9),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: isCredit
                                ? Colors.green.withValues(alpha: .10)
                                : Colors.red.withValues(alpha: .10),
                            child: Icon(
                              isCredit
                                  ? Icons.add_rounded
                                  : Icons.remove_rounded,
                              color: isCredit ? Colors.green : Colors.red,
                            ),
                          ),
                          title: Text(label,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text([
                            if (note.isNotEmpty) note,
                            if (date.isNotEmpty) date,
                          ].join(' • ')),
                          trailing: Text(
                            '${isCredit ? '+' : '-'} Rs. $amount',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: isCredit ? Colors.green : Colors.red,
                            ),
                          ),
                        ),
                      );
                    }),
                  if (page < totalPages)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Center(
                        child: loadingMore
                            ? const CircularProgressIndicator()
                            : OutlinedButton.icon(
                                onPressed: () => load(nextPage: true),
                                icon: const Icon(Icons.expand_more),
                                label: const Text('LOAD MORE TRANSACTIONS'),
                              ),
                      ),
                    ),
                  const SizedBox(height: 8),
                  const Text(
                    'Wallet information is read-only. All balances and profit releases remain managed by Saholat Bazar Wallet.',
                    style: TextStyle(color: Colors.black54, height: 1.5),
                  ),
                ],
              ),
            );
          },
        ),
      );
}
