import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

class ResellerDashboardScreen extends StatefulWidget {
  const ResellerDashboardScreen({super.key});

  @override
  State<ResellerDashboardScreen> createState() => _ResellerDashboardScreenState();
}

class _ResellerDashboardScreenState extends State<ResellerDashboardScreen> {
  Map<String, dynamic> _data = {};
  bool _loading = true;
  String? _error;
  String _stage = '';
  DateTime? _fromDate;
  DateTime? _toDate;
  int _page = 1;
  int _totalPages = 1;

  static const _stages = <String, String>{
    '': 'All orders', 'active': 'Active orders', 'pending': 'Pending',
    'in_process': 'To be processed', 'dispatched': 'Order dispatched',
    'arrived': 'Arrived at station', 'out': 'Out for delivery',
    'delivered': 'Delivered', 'returned': 'Returned', 'cancelled': 'Cancelled',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load({int page = 1}) async {
    if (!context.read<AppState>().isLoggedIn) return;
    setState(() { _loading = true; _error = null; });
    try {
      final result = await context.read<AppState>().api.resellerDashboard(
        page: page, perPage: 20, stage: _stage,
        from: _dateKey(_fromDate), to: _dateKey(_toDate),
      );
      if (!mounted) return;
      setState(() {
        _data = result;
        _page = (result['page'] as num?)?.toInt() ?? page;
        _totalPages = (result['total_pages'] as num?)?.toInt() ?? 1;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _dateKey(DateTime? value) {
    if (value == null) return '';
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  String _dateLabel(DateTime? value) => value == null
      ? 'Any date'
      : '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';

  Future<void> _pickDate({required bool from}) async {
    final current = from ? _fromDate : _toDate;
    final initial = current ?? (from ? _toDate : _fromDate) ?? DateTime.now();
    final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2020), lastDate: DateTime.now());
    if (picked == null || !mounted) return;
    if (from && _toDate != null && picked.isAfter(_toDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Start date cannot be after end date.')));
      return;
    }
    if (!from && _fromDate != null && picked.isBefore(_fromDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('End date cannot be before start date.')));
      return;
    }
    setState(() { if (from) { _fromDate = picked; } else { _toDate = picked; } });
    await _load();
  }

  Future<void> _clearDateFilter() async {
    setState(() { _fromDate = null; _toDate = null; });
    await _load();
  }

  String _money(dynamic value) {
    final amount = num.tryParse(value?.toString() ?? '') ?? 0;
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  String _date(dynamic value) {
    final stamp = (value as num?)?.toInt() ?? 0;
    if (stamp <= 0) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(stamp * 1000).toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Widget _metric(String label, dynamic value, IconData icon, {bool count = false}) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFF6D1735)),
        const SizedBox(height: 8),
        Text(count ? '${(value as num?)?.toInt() ?? 0}' : _money(value),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    ),
  );

  Widget _line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
      Expanded(child: Text(label, style: const TextStyle(color: Colors.black54, fontSize: 13))),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final summary = (_data['summary'] as Map?)?.cast<String, dynamic>() ?? {};
    final orders = (_data['orders'] as List? ?? []).whereType<Map>().toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Reseller Dashboard'), actions: [
        IconButton(onPressed: _loading ? null : () => _load(), icon: const Icon(Icons.refresh)),
      ]),
      body: _loading && _data.isEmpty
        ? const Center(child: CircularProgressIndicator())
        : _error != null && _data.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(
              mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 14), OutlinedButton(onPressed: () => _load(), child: const Text('TRY AGAIN'))],
            )))
          : RefreshIndicator(onRefresh: () => _load(), child: ListView(
              physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(14), children: [
                if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_error!, style: const TextStyle(color: Colors.red))),
                GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.65, children: [
                    _metric('Total orders', summary['orders'] ?? 0, Icons.receipt_long, count: true),
                    _metric('Active orders', summary['active'] ?? 0, Icons.local_shipping_outlined, count: true),
                    _metric('Expected profit', summary['expected'] ?? 0, Icons.trending_up),
                    _metric('Wallet credited', summary['transferred'] ?? 0, Icons.account_balance_wallet_outlined),
                    _metric('Profit on hold', summary['held'] ?? 0, Icons.hourglass_top),
                    _metric('Total net profit', summary['net'] ?? 0, Icons.payments_outlined),
                  ]),
                const SizedBox(height: 12),
                const Text('Filter by date', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(onPressed: _loading ? null : () => _pickDate(from: true), icon: const Icon(Icons.calendar_today_outlined, size: 17), label: Text('From: ${_dateLabel(_fromDate)}', overflow: TextOverflow.ellipsis))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(onPressed: _loading ? null : () => _pickDate(from: false), icon: const Icon(Icons.event_outlined, size: 17), label: Text('To: ${_dateLabel(_toDate)}', overflow: TextOverflow.ellipsis))),
                  if (_fromDate != null || _toDate != null) IconButton(tooltip: 'Clear dates', onPressed: _loading ? null : _clearDateFilter, icon: const Icon(Icons.filter_alt_off_outlined)),
                ]),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _stage,
                  decoration: const InputDecoration(labelText: 'Filter orders by stage', border: OutlineInputBorder()),
                  items: _stages.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                  onChanged: _loading ? null : (value) { setState(() => _stage = value ?? ''); _load(); },
                ),
                if (_data['stage_counts'] is Map && (_data['stage_counts'] as Map).isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(spacing: 7, runSpacing: 2, children: (_data['stage_counts'] as Map).entries.map((entry) {
                    final key = entry.key.toString();
                    final count = (entry.value as num?)?.toInt() ?? 0;
                    final label = _stages[key] ?? key.replaceAll('_', ' ');
                    return FilterChip(label: Text('$label ($count)'), selected: _stage == key, onSelected: _loading ? null : (selected) { setState(() => _stage = selected ? key : ''); _load(); });
                  }).toList()),
                ],
                const SizedBox(height: 14),
                const Text('Reseller Orders & Earnings', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                if (orders.isEmpty) const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No reseller dropshipping orders found.'))),
                ...orders.map((raw) {
                  final order = Map<String, dynamic>.from(raw);
                  return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(
                    padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [Expanded(child: Text('Order #${order['number'] ?? order['id']}', style: const TextStyle(fontWeight: FontWeight.w800))),
                        Chip(label: Text(order['stage_label']?.toString() ?? order['status_label']?.toString() ?? 'Order'))]),
                      Text([_date(order['date']), order['status_label']?.toString() ?? ''].where((s) => s.isNotEmpty).join(' · '), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                      const Divider(height: 20),
                      _line('Order total', _money(order['total'])),
                      _line('Net reseller profit', _money(order['net_profit'])),
                      _line('Profit status', (order['profit_status'] ?? 'expected').toString().replaceAll('_', ' ')),
                      if ((order['payment_method']?.toString() ?? '').isNotEmpty) _line('Payment', order['payment_method'].toString()),
                    ]),
                  ));
                }),
                if (_totalPages > 1) Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  IconButton(onPressed: _loading || _page <= 1 ? null : () => _load(page: _page - 1), icon: const Icon(Icons.chevron_left)),
                  Text('Page $_page of $_totalPages'),
                  IconButton(onPressed: _loading || _page >= _totalPages ? null : () => _load(page: _page + 1), icon: const Icon(Icons.chevron_right)),
                ]),
              ],
            )),
    );
  }
}
