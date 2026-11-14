import 'package:flutter/material.dart';

import '../main.dart';

class OrderDetailScreen extends StatelessWidget {
  final Map<String, dynamic> order;

  const OrderDetailScreen({super.key, required this.order});

  String _value(dynamic value, {String fallback = '—'}) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return _value(value);
    final date = parsed.toLocal();
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      );

  Widget _infoRow(String label, dynamic value) {
    final text = _value(value);
    if (text == '—') return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(
            child: Text(text,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = (order['items'] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final shippingLines = (order['shipping_lines'] as List? ?? [])
        .whereType<Map>()
        .map((line) => Map<String, dynamic>.from(line))
        .toList();
    final status = order['status_label'] ?? order['status'];
    final tracking = order['tracking'] is Map
        ? Map<String, dynamic>.from(order['tracking'])
        : <String, dynamic>{};
    final trackingNumber = tracking['tracking_number'] ??
        tracking['number'] ??
        order['tracking_number'];
    final trackingUrl = tracking['tracking_url'] ??
        tracking['url'] ??
        order['tracking_url'];
    final courier = tracking['courier'] ??
        tracking['provider'] ??
        order['courier_name'] ??
        order['tracking_provider'];

    return Scaffold(
      appBar: AppBar(title: Text('Order #${_value(order['number'], fallback: _value(order['id']))}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: brandMaroon.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ORDER STATUS',
                    style: TextStyle(
                        color: Colors.black54,
                        fontSize: 11,
                        letterSpacing: 1)),
                const SizedBox(height: 8),
                Text(_value(status, fallback: 'Received'),
                    style: const TextStyle(
                        color: brandMaroon,
                        fontSize: 21,
                        fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text('Placed on ${_date(order['date_created'])}',
                    style: const TextStyle(color: Colors.black54)),
              ],
            ),
          ),
          _sectionTitle('Order Items'),
          if (items.isEmpty)
            const Text('Item details are not available in this response.')
          else
            ...items.map((item) {
              final name = _value(item['name'], fallback: 'Product');
              final quantity = item['quantity'] ?? 1;
              final total = item['total'] ?? item['subtotal'];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text(name,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Quantity: $quantity'),
                  trailing: total == null
                      ? null
                      : Text('Rs. $total',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              );
            }),
          _sectionTitle('Payment & Delivery'),
          _infoRow('Payment', order['payment_method_title']),
          _infoRow('Payment status', order['payment_status']),
          if (shippingLines.isNotEmpty)
            ...shippingLines.map((line) =>
                _infoRow('Shipping', '${_value(line['method_title'], fallback: 'Delivery')} — Rs. ${_value(line['total'], fallback: '0')}')),
          _infoRow('Courier', courier),
          _infoRow('Tracking number', trackingNumber),
          _infoRow('Tracking link', trackingUrl),
          if (_value(trackingNumber) == '—' && _value(trackingUrl) == '—')
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Courier tracking details will appear here when the website provides them.',
                style: TextStyle(color: Colors.black54, height: 1.4),
              ),
            ),
          _sectionTitle('Order Summary'),
          _infoRow('Subtotal', order['subtotal']),
          _infoRow('Delivery', order['shipping_total']),
          _infoRow('Discount', order['discount_total']),
          _infoRow('Order total', 'Rs. ${_value(order['total'], fallback: '0')}'),
          _infoRow('Net reseller profit', 'Rs. ${_value(order['net_reseller_profit'], fallback: '0')}'),
        ],
      ),
    );
  }
}
