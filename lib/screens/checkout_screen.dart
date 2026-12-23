
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';

import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final name = TextEditingController();
  final phone = TextEditingController();
  final email = TextEditingController();
  final address = TextEditingController();
  final city = TextEditingController();
  final note = TextEditingController();
  final profit = TextEditingController(text: '0');
  final advance = TextEditingController(text: '0');
  final coupon = TextEditingController();

  bool saveCustomer = true;
  bool loadingSettings = true;
  bool submitting = false;
  bool uploadingSlip = false;
  String? paymentSlipName;
  String payment = 'cod';
  String bankOption = 'delivery';
  String? checkoutAttemptKey;

  String get _checkoutAttemptStorageKey =>
      'sb_reseller_checkout_attempt_${context.read<AppState>().user?['id'] ?? 'unknown'}';

  String get _checkoutSlipStorageKey =>
      'sb_reseller_checkout_slip_${context.read<AppState>().user?['id'] ?? 'unknown'}';

  final FlutterSecureStorage _checkoutStorage =
      const FlutterSecureStorage();

  Map<String, dynamic>? preview;
  Map<String, dynamic>? checkoutSettings;
  List<Map<String, dynamic>> bankGateways = [];
  List<String> cityOptions = [];
  String? settingsError;

  bool get isBankTransfer =>
      bankGateways.any((gateway) => gateway['id']?.toString() == payment);

  bool get isPickup =>
      payment == 'sm_pickup' ||
      (isBankTransfer && bankOption == 'pickup');

  bool get canAddProfit {
    final allowed = checkoutSettings?['payment_methods_allowed_for_profit'];
    return payment == 'cod' && allowed is List &&
        allowed.map((value) => value.toString()).contains('cod');
  }

  String get selectedPaymentTitle {
    if (payment == 'cod') return 'Cash on Delivery';
    if (payment == 'sm_pickup') return 'Shop Pickup';

    final selected =
        bankGateways.where((g) => g['id']?.toString() == payment);

    return selected.isEmpty
        ? 'Bank Transfer'
        : selected.first['title']?.toString() ?? 'Bank Transfer';
  }

  String get bankDeliveryLabel {
    final bank = checkoutSettings?['bank_transfer'];
    return bank is Map
        ? bank['delivery_label']?.toString() ?? 'Deliver with Zero COD'
        : 'Deliver with Zero COD';
  }

  String get bankPickupLabel {
    final bank = checkoutSettings?['bank_transfer'];
    return bank is Map
        ? bank['pickup_label']?.toString() ?? 'Paid Pickup'
        : 'Paid Pickup';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _requireLoginThenLoadSettings(),
    );
  }

  Future<void> _requireLoginThenLoadSettings() async {
    final state = context.read<AppState>();

    if (!state.isLoggedIn) {
      final loggedIn = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );

      if (!mounted) return;

      if (loggedIn != true || !context.read<AppState>().isLoggedIn) {
        Navigator.pop(context);
        return;
      }
    }

    if (mounted && !context.read<AppState>().isReseller) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This checkout is currently available to approved Reseller accounts.')));
      Navigator.pop(context);
      return;
    }
    if (mounted) {
      await loadSettings();
      await _restoreCheckoutAttempt();
    }
  }

  @override
  void dispose() {
    for (final controller in [
      name,
      phone,
      email,
      address,
      city,
      note,
      profit,
      advance,
      coupon,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> loadSettings() async {
    try {
      final result =
          await context.read<AppState>().api.checkoutSettings();

      final bank = result['bank_transfer'];
      final rawGateways = bank is Map ? bank['gateways'] : null;

      final gateways = rawGateways is List
          ? rawGateways
              .whereType<Map>()
              .map((row) => Map<String, dynamic>.from(row))
              .where((row) =>
                  (row['id']?.toString() ?? '').isNotEmpty)
              .toList()
          : <Map<String, dynamic>>[];

      if (mounted) {
        setState(() {
          checkoutSettings = result;
          bankGateways = gateways;
        });
      }
    } catch (e) {
      settingsError = e.toString();
    }

    try {
      final cities = await context.read<AppState>().api.pakistanCities();
      if (mounted) {
        setState(() => cityOptions = cities);
      }
    } catch (_) {
      // Keep checkout usable; the city picker still allows a custom city.
    }

    if (mounted) {
      setState(() => loadingSettings = false);
    }
  }

  Future<void> _restoreCheckoutAttempt() async {
    try {
      final savedSlip = await _checkoutStorage.read(key: _checkoutSlipStorageKey);
      if (savedSlip != null && savedSlip.isNotEmpty && mounted) {
        paymentSlipName = savedSlip;
        setState(() {});
      }
      final raw = await _checkoutStorage.read(
        key: _checkoutAttemptStorageKey,
      );

      if (raw == null || raw.isEmpty || !mounted) return;

      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;

      final saved = Map<String, dynamic>.from(decoded);
      final payload = saved['payload'];
      final key = saved['key']?.toString() ?? '';

      if (payload is! Map || key.isEmpty) return;

      final draft = Map<String, dynamic>.from(payload);

      name.text = draft['customer_name']?.toString() ?? '';
      phone.text = draft['customer_phone']?.toString() ?? '';
      email.text = draft['customer_email']?.toString() ?? '';
      address.text = draft['address_1']?.toString() ?? '';
      city.text = draft['city']?.toString() ?? '';
      note.text = draft['order_note']?.toString() ?? '';
      profit.text = draft['total_profit']?.toString() ?? '0';
      advance.text = draft['advance_payment']?.toString() ?? '0';

      final coupons = draft['coupons'];
      coupon.text = coupons is List && coupons.isNotEmpty
          ? coupons.first.toString()
          : '';

      payment = draft['payment_method']?.toString() ?? 'cod';
      bankOption = draft['bank_option']?.toString() ?? 'delivery';
      saveCustomer = draft['save_customer'] == true;

      if (jsonEncode(basePayload) == jsonEncode(draft)) {
        checkoutAttemptKey = key;

        if (mounted) {
          setState(() {});
        }
      } else {
        await _clearCheckoutAttempt();
      }
    } catch (_) {
      await _clearCheckoutAttempt();
    }
  }

  Future<void> _persistCheckoutAttempt() async {
    final key = checkoutAttemptKey;
    if (key == null) return;

    try {
      await _checkoutStorage.write(
        key: _checkoutAttemptStorageKey,
        value: jsonEncode({
          'key': key,
          'payload': basePayload,
        }),
      );
    } catch (_) {
      // Checkout remains available if secure storage fails.
    }
  }

  Future<void> _clearCheckoutAttempt() async {
    try {
      await _checkoutStorage.delete(
        key: _checkoutAttemptStorageKey,
      );
    } catch (_) {
      // Ignore local cleanup failures.
    }
  }


  void _invalidateCheckoutAttempt() {
    checkoutAttemptKey = null;
    _clearCheckoutAttempt();
  }

  Map<String, dynamic> get basePayload => {
        'items': context
            .read<AppState>()
            .cart
            .map((e) => e.toOrderJson())
            .toList(),
        'total_profit': canAddProfit ? (double.tryParse(profit.text) ?? 0) : 0,
        'advance_payment': payment == 'cod' ? (double.tryParse(advance.text) ?? 0) : 0,
        'payment_method': payment,
        'bank_option': bankOption,
        'customer_name': name.text.trim(),
        'customer_phone': phone.text.trim(),
        'customer_email': email.text.trim(),
        'address_1': address.text.trim(),
        'city': city.text.trim(),
        'order_note': note.text.trim(),
        'save_customer': saveCustomer,
        if (coupon.text.trim().isNotEmpty)
          'coupons': [coupon.text.trim()],
      };

  Future<void> _uploadPaymentSlip() async {
    if (uploadingSlip || submitting) return;
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      allowMultiple: false,
      withData: false,
    );
    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null || path.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected file.')),
      );
      return;
    }
    setState(() => uploadingSlip = true);
    try {
      final result = await context.read<AppState>().api.uploadCheckoutSlip(path);
      if (!mounted) return;
      setState(() {
        paymentSlipName = result['name']?.toString() ?? picked.files.single.name;
      });
      await _checkoutStorage.write(
        key: _checkoutSlipStorageKey,
        value: paymentSlipName!,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment slip uploaded securely.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => uploadingSlip = false);
    }
  }

  Future<void> refreshPreview() async {
    if (payment != 'cod') {
      setState(() => preview = null);
      return;
    }

    setState(() => submitting = true);

    try {
      final result =
          await context.read<AppState>().api.preview(basePayload);

      if (mounted) {
        setState(() => preview = result);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Preview: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }

  void _selectPayment(String value) {
    checkoutAttemptKey = null;
    _clearCheckoutAttempt();

    setState(() {
      payment = value;
      bankOption = 'delivery';
      preview = null;
    });
  }

  String _newIdempotencyKey() {
    final random = Random.secure();

    return 'sbapp-${DateTime.now().microsecondsSinceEpoch}-${random.nextInt(999999)}';
  }

  Future<void> placeOrder() async {
    if (submitting) return;

    if (context.read<AppState>().cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your cart is empty. Add products before placing an order.',
          ),
        ),
      );
      return;
    }

    if (name.text.trim().isEmpty ||
        phone.text.trim().isEmpty ||
        (!isPickup &&
            (address.text.trim().isEmpty ||
                city.text.trim().isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please complete customer name, phone and delivery address/city.',
          ),
        ),
      );
      return;
    }

    if (canAddProfit &&
        (double.tryParse(profit.text) ?? -1) < 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid reseller profit amount.'),
        ),
      );
      return;
    }

    if (isBankTransfer &&
        !['delivery', 'pickup'].contains(bankOption)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose Bank Transfer delivery or paid pickup.',
          ),
        ),
      );
      return;
    }

    final advanceAmount = payment == 'cod' ? (double.tryParse(advance.text) ?? 0) : 0;
    if ((advanceAmount > 0 || isBankTransfer) && paymentSlipName == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isBankTransfer
            ? 'Upload the bank-transfer payment slip before placing this order.'
            : 'Upload the bank-transfer payment slip for your advance.')),
      );
      return;
    }

    if (payment == 'cod' && preview == null) {
      await refreshPreview();
      if (preview == null || !mounted) return;
    }

    final confirmationText = payment == 'cod'
        ? 'Customer payable: Rs. ${preview?['customer_total_before_tax'] ?? 'Please confirm'}\n'
            'Advance by bank transfer: Rs. ${preview?['advance_payment'] ?? '0'}\n'
            'Courier COD balance: Rs. ${preview?['cod_due_after_advance'] ?? preview?['customer_total_before_tax'] ?? 'Please confirm'}\n'
            'Reseller net profit: Rs. ${preview?['net_reseller_profit'] ?? 'Please confirm'}\n'
            '${(double.tryParse(preview?['cod_deducted_from_wallet']?.toString() ?? '0') ?? 0) > 0 ? 'COD charge from your wallet: Rs. ${preview?['cod_deducted_from_wallet']}\n' : ''}\n'
            'Final totals and tax are calculated by Saholat Bazar Systems.'
        : 'Payment: $selectedPaymentTitle'
            '${isBankTransfer ? '\nOption: ${bankOption == 'pickup' ? bankPickupLabel : bankDeliveryLabel}' : ''}'
            '\n\nSubmit this order using the existing website checkout rules?';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Confirm order'),
        content: Text(confirmationText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Review'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Place order'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => submitting = true);

    checkoutAttemptKey ??= _newIdempotencyKey();
    await _persistCheckoutAttempt();

    try {
      final result =
          await context.read<AppState>().api.createOrder({
        ...basePayload,
        'idempotency_key': checkoutAttemptKey,
      });

      final order = Map<String, dynamic>.from(
        result['order'] ?? {},
      );

      if (!mounted) return;

      context.read<AppState>().clearCart();

      checkoutAttemptKey = null;
      await _clearCheckoutAttempt();
      await _checkoutStorage.delete(key: _checkoutSlipStorageKey);
      paymentSlipName = null;

      final needsReview =
          result['success'] == false && result['order_created'] == true;

      final detail =
          'Order #${order['number'] ?? order['id'] ?? ''}\n'
          'Status: ${order['status'] ?? 'received'}\n'
          'Customer payable: Rs. ${order['customer_payable_total'] ?? order['total'] ?? ''}\n'
          'Advance paid: Rs. ${order['advance_paid'] ?? '0'}\n'
          'Courier COD balance: Rs. ${order['cod_due'] ?? order['customer_payable_total'] ?? ''}\n'
          'Payment slip: ${order['payment_slip_status'] ?? 'not_required'}\n'
          'Net reseller profit: Rs. ${order['net_reseller_profit'] ?? '0'}'
          '${needsReview ? '\n\n${result['message'] ?? 'The order was created. Please check its status before taking any further action.'}' : ''}';

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: Text(
            needsReview
                ? 'Order created — review required'
                : 'Order submitted',
          ),
          content: Text(detail),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      );

      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }


  Future<void> _chooseCity() async {
    var query = '';
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          final term = query.trim().toLowerCase();
          final matches = cityOptions
              .where((item) => term.isEmpty || item.toLowerCase().contains(term))
              .toList();

          return SafeArea(
            child: SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.78,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 12,
                ),
                child: Column(
                  children: [
                    const Text(
                      'Choose city',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      autofocus: true,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        labelText: 'Search city',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (value) => setSheetState(() => query = value),
                    ),
                    if (query.trim().isNotEmpty &&
                        !cityOptions.any(
                          (item) => item.toLowerCase() == query.trim().toLowerCase(),
                        ))
                      ListTile(
                        leading: const Icon(Icons.add_location_alt_outlined),
                        title: Text('Use "${query.trim()}"'),
                        subtitle: const Text('City not in list? Use this name'),
                        onTap: () => Navigator.pop(sheetContext, query.trim()),
                      ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: matches.isEmpty
                          ? const Center(child: Text('No matching city found.'))
                          : ListView.builder(
                              itemCount: matches.length,
                              itemBuilder: (_, index) => ListTile(
                                dense: true,
                                title: Text(matches[index]),
                                onTap: () => Navigator.pop(sheetContext, matches[index]),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    if (selected != null && selected.isNotEmpty && mounted) {
      city.text = selected;
      _invalidateCheckoutAttempt();
      if (preview != null) {
        setState(() => preview = null);
      } else {
        setState(() {});
      }
    }
  }

  Widget cityPickerField() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: city,
          readOnly: true,
          onTap: _chooseCity,
          decoration: const InputDecoration(
            labelText: 'City',
            hintText: 'Tap to search or choose city',
            suffixIcon: Icon(Icons.arrow_drop_down),
          ),
        ),
      );

  Widget field(
    String label,
    TextEditingController controller, {
    TextInputType type = TextInputType.text,
    bool optional = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          keyboardType: type,
          onChanged: (_) {
            _invalidateCheckoutAttempt();
            setState(() {
              if (preview != null) preview = null;
            });
          },
          decoration: InputDecoration(
            labelText: optional ? '$label (optional)' : label,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Checkout')),
        body: loadingSettings
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (settingsError != null)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Checkout settings warning: $settingsError',
                      ),
                    ),
                  const Text(
                    'Customer information',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  field('Customer full name', name),
                  field(
                    'Mobile number',
                    phone,
                    type: TextInputType.phone,
                  ),
                  if (!isPickup)
                    field(
                      'Email',
                      email,
                      type: TextInputType.emailAddress,
                      optional: true,
                    ),
                  if (!isPickup) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Delivery address',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    field('Complete address', address),
                    cityPickerField(),
                    field('Order note', note, optional: true),
                  ],
                  const SizedBox(height: 8),
                  const Text(
                    'Payment method',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: 'cod',
                    groupValue: payment,
                    onChanged: (value) => _selectPayment(value!),
                    title: const Text('Cash on Delivery'),
                  ),
                  RadioListTile<String>(
                    contentPadding: EdgeInsets.zero,
                    value: 'sm_pickup',
                    groupValue: payment,
                    onChanged: (value) => _selectPayment(value!),
                    title: const Text('Shop Pickup'),
                  ),
                  if (bankGateways.isNotEmpty) ...[
                    const Divider(),
                    const Text(
                      'Bank Transfer',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    ...bankGateways.map((gateway) {
                      final id = gateway['id'].toString();

                      return RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: id,
                        groupValue: payment,
                        onChanged: (value) => _selectPayment(value!),
                        title: Text(
                          gateway['title']?.toString() ??
                              'Bank Transfer',
                        ),
                        subtitle: const Text(
                          'No reseller profit / no COD collection',
                        ),
                      );
                    }),
                  ],
                  if (isBankTransfer) ...[
                    const SizedBox(height: 4),
                    OutlinedButton.icon(
                      onPressed: uploadingSlip || submitting ? null : _uploadPaymentSlip,
                      icon: uploadingSlip
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.upload_file),
                      label: Text(uploadingSlip ? 'Uploading payment slip...' : 'Upload bank transfer payment slip'),
                    ),
                    if (paymentSlipName != null)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.verified_outlined, color: Colors.green),
                        title: Text(paymentSlipName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: const Text('Admin approval is required before the order is released'),
                      ),
                    const Text(
                      'Bank transfer orders remain On hold until the payment slip is verified.',
                      style: TextStyle(fontSize: 12, color: Colors.black54),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Choose bank transfer fulfilment',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: 'delivery',
                      groupValue: bankOption,
                      onChanged: (value) {
                        _invalidateCheckoutAttempt();
                        setState(() {
                          bankOption = value!;
                          preview = null;
                        });
                      },
                      title: Text(bankDeliveryLabel),
                    ),
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: 'pickup',
                      groupValue: bankOption,
                      onChanged: (value) {
                        _invalidateCheckoutAttempt();
                        setState(() {
                          bankOption = value!;
                          preview = null;
                        });
                      },
                      title: Text(bankPickupLabel),
                    ),
                  ],
                  if (payment == 'cod') ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Your total reseller profit',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (canAddProfit)
                      field(
                        'Profit for the complete order (Rs.)',
                        profit,
                        type: TextInputType.number,
                      )
                    else
                      const Text(
                        'The website checkout settings do not allow reseller profit for this payment method.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    field(
                      'Advance payment (Rs.)',
                      advance,
                      type: TextInputType.number,
                      optional: true,
                    ),
                    const Padding(
                      padding: EdgeInsets.only(bottom: 8),
                      child: Text(
                        'Optional: customer pays this amount now by bank transfer. It is deducted from the courier COD balance. An advance must be less than the order total.',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ),
                    if ((double.tryParse(advance.text) ?? 0) > 0) ...[
                      OutlinedButton.icon(
                        onPressed: uploadingSlip || submitting ? null : _uploadPaymentSlip,
                        icon: uploadingSlip
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_file),
                        label: Text(uploadingSlip ? 'Uploading payment slip...' : 'Upload advance payment slip'),
                      ),
                      if (paymentSlipName != null)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.verified_outlined, color: Colors.green),
                          title: Text(paymentSlipName!, maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: const Text('Uploaded securely; admin approval is required'),
                        ),
                    ],
                    OutlinedButton.icon(
                      onPressed: submitting ? null : refreshPreview,
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text(
                        'Calculate order using website rules',
                      ),
                    ),
                    if (preview != null)
                      Container(
                        margin: const EdgeInsets.only(top: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Website checkout estimate',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _row('Products', preview!['items_subtotal']),
                            _row('Delivery', preview!['delivery_charge']),
                            _row('Handling', preview!['handling_charge']),
                            _row(
                              'Reseller profit',
                              preview!['total_order_profit'],
                            ),
                            _row(
                              'COD charge deducted from profit (${preview!['cod_rate_percent'] ?? '0'}%)',
                              preview!['cod_deducted_from_profit'],
                            ),
                            if ((double.tryParse(preview!['advance_payment']?.toString() ?? '0') ?? 0) > 0) ...[
                              _row('Advance paid by bank transfer', preview!['advance_payment']),
                              _row('To pay on delivery (COD)', preview!['cod_due_after_advance'], bold: true),
                            ],
                            const Divider(),
                            _row(
                              'Customer pays',
                              preview!['customer_total_before_tax'],
                              bold: true,
                            ),
                            _row(
                              'Net reseller profit',
                              preview!['net_reseller_profit'],
                              bold: true,
                              color: Colors.green,
                            ),
                            if ((double.tryParse(preview!['cod_deducted_from_wallet']?.toString() ?? '0') ?? 0) > 0)
                              _row(
                                'COD charge deducted from wallet',
                                preview!['cod_deducted_from_wallet'],
                              ),
                            Text(
                              preview!['tax_note']?.toString() ??
                                  'Final tax is calculated by WooCommerce.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Coupon discounts are validated and applied by WooCommerce when the order is submitted.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                  if (!isPickup)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: saveCustomer,
                      onChanged: (value) {
                        checkoutAttemptKey = null;
                        setState(() {
                          saveCustomer = value ?? false;
                        });
                      },
                      title: const Text(
                        'Save this customer in my Reseller Customer database',
                      ),
                      subtitle: const Text(
                        'The existing checkout saves the customer when the order is placed.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  const SizedBox(height: 8),
                  field('Coupon code', coupon, optional: true),
                  if (isPickup)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Pickup orders do not include delivery address, reseller profit or delivery charges.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    )
                  else if (isBankTransfer)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Bank Transfer does not include reseller profit or COD deduction. Delivery / Paid Pickup charges follow the existing website settings.',
                        style: TextStyle(color: Colors.black54),
                      ),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: brandMaroon,
                      padding: const EdgeInsets.all(16),
                    ),
                    onPressed: submitting ? null : placeOrder,
                    child: submitting
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('PLACE ORDER'),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Final pricing, shipping, tax, stock and order validation are performed by your WordPress website.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
      );

  Widget _row(
    String label,
    dynamic value, {
    bool bold = false,
    Color? color,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight:
                      bold ? FontWeight.w800 : FontWeight.normal,
                  color: color,
                ),
              ),
            ),
            Text(
              'Rs. ${value ?? '0'}',
              style: TextStyle(
                fontWeight:
                    bold ? FontWeight.w800 : FontWeight.normal,
                color: color,
              ),
            ),
          ],
        ),
      );
}
