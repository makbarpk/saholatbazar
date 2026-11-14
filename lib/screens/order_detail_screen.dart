import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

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
    final status = order['status_label'] ?? order['status'];
    final rawTracking = order['tracking'];
    final trackingParcels = rawTracking is List
        ? rawTracking
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList()
        : rawTracking is Map
            ? [Map<String, dynamic>.from(rawTracking)]
            : <Map<String, dynamic>>[];
    if (trackingParcels.isEmpty &&
        (order['tracking_number'] != null || order['tracking_url'] != null)) {
      trackingParcels.add({
        'courier_name': order['courier_name'],
        'tracking_number': order['tracking_number'],
        'tracking_url': order['tracking_url'],
        'tracking_status': order['tracking_status'],
      });
    }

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
              final total = item['line_total'] ?? item['total'] ?? item['subtotal'];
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
          _sectionTitle('Payment'),
          _infoRow('Method', order['payment_method_title']),
          if (trackingParcels.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'Courier tracking details will appear here when the website provides them.',
                style: TextStyle(color: Colors.black54, height: 1.4),
              ),
            )
          else
            ...trackingParcels.asMap().entries.map((entry) {
              final parcel = entry.value;
              final courier = parcel['courier_name'] ?? parcel['courier'];
              final number = parcel['tracking_number'] ?? parcel['number'];
              final url = parcel['tracking_url'] ?? parcel['url'];
              final parcelStatus = parcel['tracking_status'] ?? parcel['status'];
              final trackingUri = Uri.tryParse(url?.toString() ?? '');
              final canOpen = trackingUri != null &&
                  (trackingUri.scheme == 'https' || trackingUri.scheme == 'http');
              return Card(
                margin: const EdgeInsets.only(top: 8),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trackingParcels.length > 1
                            ? 'Parcel ${entry.key + 1}'
                            : 'Courier Tracking',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      _infoRow('Courier', courier),
                      _infoRow('Tracking number', number),
                      _infoRow('Status', parcelStatus),
                      if (canOpen)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () async {
                              await launchUrl(
                                trackingUri,
                                mode: LaunchMode.externalApplication,
                              );
                            },
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: const Text('Track Shipment'),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          _sectionTitle('Order Summary'),
          _infoRow('Order total', '${_value(order['currency'], fallback: 'PKR')} ${_value(order['total'], fallback: '0')}'),
          _infoRow('Net reseller profit', 'Rs. ${_value(order['net_reseller_profit'], fallback: '0')}'),
        ],
      ),
    );
  }
}
