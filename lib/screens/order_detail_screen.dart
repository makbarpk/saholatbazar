import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../main.dart';
import '../state/app_state.dart';

class OrderDetailScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  const OrderDetailScreen({super.key, required this.order});
  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Map<String, dynamic> _order;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _order = Map<String, dynamic>.from(widget.order);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshOrder());
  }

  Future<void> _refreshOrder() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      final id = _order['id']?.toString();
      final number = _order['number']?.toString();
      Map<String, dynamic>? latest;
      // Older orders may not be included in the first 100 results.
      for (var page = 1; page <= 10 && latest == null; page++) {
        final result = await context.read<AppState>().api.orders(
              page: page,
              perPage: 100,
            );
        final rows = (result['orders'] as List? ?? [])
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList();
        for (final row in rows) {
          if ((id != null && row['id']?.toString() == id) ||
              (number != null && row['number']?.toString() == number)) {
            latest = row;
            break;
          }
        }
        if (rows.length < 100) break;
      }
      if (mounted && latest != null) setState(() => _order = latest!);
    } catch (_) {
      // Preserve the last known order while offline.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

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
    final order = _order;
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
      appBar: AppBar(
        title: Text('Order #${_value(order['number'], fallback: _value(order['id']))}'),
        actions: [
          IconButton(
            tooltip: 'Refresh order and tracking',
            onPressed: _refreshing ? null : _refreshOrder,
            icon: _refreshing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshOrder,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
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
              final eventsRaw = parcel['events'] ?? parcel['tracking_events'] ?? parcel['entries'] ?? parcel['history'];
              final events = eventsRaw is List ? eventsRaw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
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
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final orderId = int.tryParse(order['id']?.toString() ?? '') ?? 0;
                            final orderKey = _value(order['order_key'], fallback: '');
                            final pageUrl = _value(
                              order['view_url'] ?? order['order_url'] ?? order['permalink'],
                              fallback: 'https://saholatbazar.com/my-account/view-order/$orderId/',
                            );
                            final uri = Uri.parse(pageUrl);
                            final trackingPage = orderKey.isNotEmpty
                                ? uri.replace(queryParameters: {
                                    ...uri.queryParameters,
                                    'key': orderKey,
                                  })
                                : uri;
                            Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => _WebsiteTrackingPage(
                                url: trackingPage,
                                orderNumber: _value(order['number'], fallback: orderId.toString()),
                              ),
                            ));
                          },
                          icon: const Icon(Icons.local_shipping_outlined),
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
      ),
    );
  }
}


class _NativeTrackingScreen extends StatefulWidget {
  final int orderId;
  final String websiteStatus;
  final String courier;
  final String trackingNumber;
  final String courierStatus;
  final List<Map<String, dynamic>> events;

  const _NativeTrackingScreen({
    required this.orderId,
    required this.websiteStatus,
    required this.courier,
    required this.trackingNumber,
    required this.courierStatus,
    required this.events,
  });

  @override
  State<_NativeTrackingScreen> createState() => _NativeTrackingScreenState();
}

class _NativeTrackingScreenState extends State<_NativeTrackingScreen> {
  late String _websiteStatus;
  late String _courierStatus;
  late List<Map<String, dynamic>> _events;
  bool _refreshing = false;

  @override
  void initState() {
    super.initState();
    _websiteStatus = widget.websiteStatus;
    _courierStatus = widget.courierStatus;
    _events = List<Map<String, dynamic>>.from(widget.events);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh() async {
    if (_refreshing || widget.orderId <= 0) return;
    setState(() => _refreshing = true);
    try {
      Map<String, dynamic>? order;
      // Search paginated results so older orders can refresh as well.
      for (var page = 1; page <= 10 && order == null; page++) {
        final result = await context.read<AppState>().api.orders(
              page: page,
              perPage: 100,
            );
        final rows = (result['orders'] as List? ?? []).whereType<Map>().toList();
        for (final raw in rows) {
          final candidate = Map<String, dynamic>.from(raw);
          if (candidate['id']?.toString() == widget.orderId.toString()) {
            order = candidate;
            break;
          }
        }
        if (rows.length < 100) break;
      }
      if (order != null) {
        final status = (order['status_label'] ?? order['status'])?.toString().trim();
        final rawTracking = order['tracking'];
        final parcels = rawTracking is List
            ? rawTracking.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : rawTracking is Map ? [Map<String, dynamic>.from(rawTracking)] : <Map<String, dynamic>>[];
        Map<String, dynamic>? parcel;
        for (final item in parcels) {
          if ((item['tracking_number'] ?? item['number'])?.toString() == widget.trackingNumber) {
            parcel = item;
            break;
          }
        }
        parcel ??= parcels.isNotEmpty ? parcels.first : null;
        final courierStatus = parcel?['tracking_status'] ?? parcel?['status'];
        final rawEvents = parcel?['events'] ?? parcel?['tracking_events'] ?? parcel?['entries'] ?? parcel?['history'];
        final events = rawEvents is List
            ? rawEvents.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
            : <Map<String, dynamic>>[];
        if (mounted) {
          setState(() {
            if (status != null && status.isNotEmpty) _websiteStatus = status;
            if (courierStatus != null && courierStatus.toString().trim().isNotEmpty) {
              _courierStatus = courierStatus.toString().trim();
            }
            if (events.isNotEmpty) _events = events;
          });
        }
      }
    } catch (_) {
      // Keep the last known website status if the network is unavailable.
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  String _eventValue(Map<String, dynamic> event, List<String> keys, {String fallback = ''}) {
    for (final key in keys) {
      final value = event[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) return value;
    }
    return fallback;
  }

  DateTime? _parseTrackingDate(String raw) {
    final numeric = num.tryParse(raw.trim());
    if (numeric != null) {
      final milliseconds = numeric.abs() < 100000000000
          ? (numeric * 1000).round()
          : numeric.round();
      return DateTime.fromMillisecondsSinceEpoch(milliseconds, isUtc: true);
    }
    return DateTime.tryParse(raw);
  }

  String _formatDate(String raw) {
    final parsed = _parseTrackingDate(raw);
    if (parsed == null) return raw;
    final local = parsed.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}  ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final orderedEvents = [..._events];
    orderedEvents.sort((a, b) {
      final ad = _parseTrackingDate(_eventValue(a, ['date', 'datetime', 'timestamp', 'created_at', 'time']));
      final bd = _parseTrackingDate(_eventValue(b, ['date', 'datetime', 'timestamp', 'created_at', 'time']));
      if (ad == null || bd == null) return 0;
      return ad.compareTo(bd);
    });
    return Scaffold(
      appBar: AppBar(
        title: const Text('Shipment Tracking'),
        actions: [
          IconButton(
            tooltip: 'Refresh website status',
            onPressed: _refreshing ? null : _refresh,
            icon: _refreshing
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.courier, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text('Tracking number: ${widget.trackingNumber}', style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 14),
                    const Text('LATEST WEBSITE ORDER STATUS', style: TextStyle(fontSize: 11, color: Colors.black54, letterSpacing: 1)),
                    const SizedBox(height: 5),
                    Text(_websiteStatus, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: brandMaroon)),
                    const SizedBox(height: 12),
                    const Text('COURIER RESPONSE', style: TextStyle(fontSize: 11, color: Colors.black54, letterSpacing: 1)),
                    const SizedBox(height: 5),
                    Text(_courierStatus, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Tracking History', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            _timelineItem(
              title: 'Website order status: $_websiteStatus',
              location: 'Latest status saved on Saholat Bazar website',
              rawDate: '',
              isLast: orderedEvents.isEmpty,
            ),
            if (orderedEvents.isEmpty)
              const Padding(
                padding: EdgeInsets.only(left: 28, top: 6),
                child: Text('Courier scan history will appear here when available from the website.',
                    style: TextStyle(color: Colors.black54, height: 1.4)),
              )
            else
              ...orderedEvents.asMap().entries.map((entry) {
                final event = entry.value;
                return _timelineItem(
                  title: _eventValue(event, ['status', 'description', 'activity', 'event', 'details', 'message'], fallback: 'Tracking update'),
                  location: _eventValue(event, ['location', 'city', 'station', 'address']),
                  rawDate: _eventValue(event, ['date', 'datetime', 'timestamp', 'created_at', 'time']),
                  isLast: entry.key == orderedEvents.length - 1,
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _timelineItem({required String title, required String location, required String rawDate, required bool isLast}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(width: 12, height: 12,
                    decoration: const BoxDecoration(color: brandMaroon, shape: BoxShape.circle)),
                if (!isLast) Expanded(child: Container(width: 2, color: Colors.black12)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (location.isNotEmpty) Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(location, style: const TextStyle(color: Colors.black54)),
                  ),
                  if (rawDate.isNotEmpty) Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(_formatDate(rawDate), style: const TextStyle(color: Colors.black54, fontSize: 12)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _WebsiteTrackingPage extends StatefulWidget {
  final Uri url;
  final String orderNumber;

  const _WebsiteTrackingPage({
    required this.url,
    required this.orderNumber,
  });

  @override
  State<_WebsiteTrackingPage> createState() => _WebsiteTrackingPageState();
}

class _WebsiteTrackingPageState extends State<_WebsiteTrackingPage> {
  late final WebViewController _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() {
            _loading = true;
            _error = null;
          });
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (error) {
          if (error.isForMainFrame == true && mounted) {
            setState(() {
              _loading = false;
              _error = 'Tracking page load nahi ho saka. Internet check karke Refresh karein.';
            });
          }
        },
      ))
      ..loadRequest(widget.url);
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Track Order #${widget.orderNumber}'),
        actions: [
          IconButton(
            tooltip: 'Refresh tracking page',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading)
            const LinearProgressIndicator(),
          if (_error != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                      label: const Text('TRY AGAIN'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
