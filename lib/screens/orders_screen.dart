import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';
import 'order_detail_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  final List<Map<String, dynamic>> _orders = [];
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  int _page = 1;
  int _totalPages = 1;
  bool _hasAttemptedInitialLoad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AppState>().isLoggedIn) {
        _loadOrders();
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
      await _loadOrders();
    }
  }

  Future<void> _loadOrders({bool nextPage = false}) async {
    final state = context.read<AppState>();
    if (!state.isLoggedIn) return;
    if (_loading || _loadingMore) return;
    final requestedUserId = state.user?['id']?.toString();

    if (nextPage) {
      if (_page >= _totalPages) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
      });
    }

    try {
      final result = await state.api.orders(page: nextPage ? _page + 1 : 1);
      final rows = (result['orders'] as List? ?? [])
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
          _orders.addAll(rows);
          _page = _page + 1;
        } else {
          _orders
            ..clear()
            ..addAll(rows);
          _page = 1;
        }
        _totalPages = (result['total_pages'] as num?)?.toInt() ?? 1;
        _error = null;
      });
    } catch (e) {
      if (mounted &&
          context.read<AppState>().isLoggedIn &&
          context.read<AppState>().user?['id']?.toString() == requestedUserId) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
        });
      }
    }
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final d = parsed.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Orders'),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: _loading || _loadingMore ? null : () => _loadOrders(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Consumer<AppState>(
        builder: (context, state, _) {
          if (!state.isLoggedIn) {
            _hasAttemptedInitialLoad = false;
            _orders.clear();
          } else if (!_hasAttemptedInitialLoad) {
            _hasAttemptedInitialLoad = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && context.read<AppState>().isLoggedIn) {
                _loadOrders();
              }
            });
          }

          if (!state.isLoggedIn) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.receipt_long_outlined, size: 58, color: Colors.black38),
                    const SizedBox(height: 12),
                    const Text(
                      'Login to view your orders',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Your order history is private and only available to your reseller account.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _login,
                      icon: const Icon(Icons.login),
                      label: const Text('LOGIN'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (_loading && _orders.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (_error != null && _orders.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 48, color: Colors.black38),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    OutlinedButton.icon(
                      onPressed: () => _loadOrders(),
                      icon: const Icon(Icons.refresh),
                      label: const Text('TRY AGAIN'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (_orders.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => _loadOrders(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 150),
                  Icon(Icons.receipt_long_outlined, size: 58, color: Colors.black26),
                  SizedBox(height: 12),
                  Center(child: Text('No orders found')),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => _loadOrders(),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(14),
              itemCount: _orders.length + (_page < _totalPages ? 1 : 0),
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                if (index >= _orders.length) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: _loadingMore
                          ? const CircularProgressIndicator()
                          : OutlinedButton(
                              onPressed: () => _loadOrders(nextPage: true),
                              child: const Text('LOAD MORE ORDERS'),
                            ),
                    ),
                  );
                }

                final order = _orders[index];
                final items = (order['items'] as List? ?? [])
                    .whereType<Map>()
                    .map((item) => '${item['name'] ?? 'Product'} × ${item['quantity'] ?? 1}')
                    .join('\n');
                final status = order['status_label']?.toString() ??
                    order['status']?.toString() ??
                    'Received';
                final total = order['total']?.toString() ?? '0';
                final payment = order['payment_method_title']?.toString() ?? '';
                final date = _date(order['date_created']);

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => OrderDetailScreen(order: order),
                    ),
                  ),
                  child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFEDE5E8)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Order #${order['number'] ?? order['id'] ?? ''}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: brandMaroon.withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              status,
                              style: const TextStyle(color: brandMaroon, fontSize: 11, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                      if (date.isNotEmpty || payment.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          [date, payment].where((s) => s.isNotEmpty).join(' · '),
                          style: const TextStyle(color: Colors.black54, fontSize: 12),
                        ),
                      ],
                      if (items.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(items, style: const TextStyle(height: 1.5)),
                      ],
                      const Divider(height: 22),
                      Row(
                        children: [
                          const Text('Order total', style: TextStyle(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          Text(
                            'Rs. $total',
                            style: const TextStyle(color: brandMaroon, fontWeight: FontWeight.w900, fontSize: 16),
                          ),
                        ],
                      ),
                      if ((order['net_reseller_profit']?.toString() ?? '0') != '0')
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            children: [
                              const Text('Net reseller profit', style: TextStyle(color: Colors.black54, fontSize: 12)),
                              const Spacer(),
                              Text(
                                'Rs. ${order['net_reseller_profit']}',
                                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.w700, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
