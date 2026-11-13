import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class CheckoutScreen extends StatefulWidget { const CheckoutScreen({super.key}); @override State<CheckoutScreen> createState() => _CheckoutScreenState(); }
class _CheckoutScreenState extends State<CheckoutScreen> {
  final name = TextEditingController(); final phone = TextEditingController(); final email = TextEditingController();
  final address = TextEditingController(); final city = TextEditingController(); final note = TextEditingController(); final profit = TextEditingController(text: '0'); final coupon = TextEditingController();
  bool saveCustomer = true; bool loadingSettings = true; bool submitting = false; String payment = 'cod'; String bankOption = 'delivery';
  Map<String, dynamic>? preview; String? settingsError;
  @override void initState() { super.initState(); WidgetsBinding.instance.addPostFrameCallback((_) => _requireLoginThenLoadSettings()); }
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
    if (mounted) await loadSettings();
  }
  @override void dispose() { for (final c in [name,phone,email,address,city,note,profit,coupon]) { c.dispose(); } super.dispose(); }
  Future<void> loadSettings() async { try { await context.read<AppState>().api.checkoutSettings(); } catch(e) { settingsError=e.toString(); } if(mounted) setState(()=>loadingSettings=false); }
  Map<String, dynamic> get basePayload => {
    'items': context.read<AppState>().cart.map((e)=>e.toOrderJson()).toList(),
    'total_profit': payment == 'cod' ? (double.tryParse(profit.text) ?? 0) : 0,
    'payment_method': payment,
    'bank_option': bankOption,
    'customer_name': name.text.trim(), 'customer_phone': phone.text.trim(), 'customer_email': email.text.trim(),
    'address_1': address.text.trim(), 'city': city.text.trim(), 'order_note': note.text.trim(),
    'save_customer': saveCustomer,
    if (coupon.text.trim().isNotEmpty) 'coupons': [coupon.text.trim()],
  };
  Future<void> refreshPreview() async {
    if (payment != 'cod') { setState(()=>preview=null); return; }
    setState(()=>submitting=true);
    try { final p = await context.read<AppState>().api.preview({'items': basePayload['items'], 'total_profit': basePayload['total_profit'], 'payment_method': 'cod'}); if(mounted) setState(()=>preview=p); }
    catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Preview: $e'))); }
    finally { if(mounted) setState(()=>submitting=false); }
  }
  Future<void> placeOrder() async {
    if(name.text.trim().isEmpty || phone.text.trim().isEmpty || (payment != 'sm_pickup' && (address.text.trim().isEmpty || city.text.trim().isEmpty))) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please complete customer name, phone and delivery address/city.'))); return;
    }
    if(payment == 'cod' && (double.tryParse(profit.text) ?? -1) < 0) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a valid reseller profit amount.'))); return; }
    if(payment == 'cod' && preview == null) { await refreshPreview(); if(preview == null) return; }
    final confirmed = await showDialog<bool>(context: context, builder: (_) => AlertDialog(title: const Text('Confirm order'), content: Text(payment == 'cod' ? 'Customer payable: Rs. ${preview?['customer_total_before_tax'] ?? 'Please confirm'}\nReseller net profit: Rs. ${preview?['net_reseller_profit'] ?? 'Please confirm'}\n\nThe website will calculate final taxes and totals.' : 'Submit this order using ${payment == 'sm_pickup' ? 'Shop Pickup' : 'Bank Transfer'}?'), actions: [TextButton(onPressed: ()=>Navigator.pop(context,false), child: const Text('Review')), FilledButton(onPressed: ()=>Navigator.pop(context,true), child: const Text('Place order'))]));
    if(confirmed != true) return;
    setState(()=>submitting=true);
    try {
      final rng=Random.secure(); final key='sbapp-${DateTime.now().microsecondsSinceEpoch}-${rng.nextInt(999999)}';
      final result=await context.read<AppState>().api.createOrder({...basePayload, 'idempotency_key': key});
      final order=Map<String,dynamic>.from(result['order'] ?? {});
      if(!mounted)return;
      context.read<AppState>().clearCart();
      await showDialog<void>(context: context, barrierDismissible:false, builder: (_) => AlertDialog(title: const Text('Order submitted'), content: Text('Order #${order['number'] ?? order['id'] ?? ''}\nStatus: ${order['status'] ?? 'received'}\nCustomer payable: Rs. ${order['customer_payable_total'] ?? ''}\nNet reseller profit: Rs. ${order['net_reseller_profit'] ?? '0'}'), actions: [FilledButton(onPressed: ()=>Navigator.pop(context), child: const Text('Done'))]));
      if(mounted) Navigator.pop(context);
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
    finally { if(mounted) setState(()=>submitting=false); }
  }
  Widget field(String label, TextEditingController c, {TextInputType type=TextInputType.text, bool optional=false}) => Padding(padding: const EdgeInsets.only(bottom:12), child: TextField(controller:c, keyboardType:type, onChanged: (_) { if(preview!=null) setState(()=>preview=null); }, decoration: InputDecoration(labelText: optional ? '$label (optional)' : label)));
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Checkout')), body: loadingSettings ? const Center(child:CircularProgressIndicator()) : ListView(padding: const EdgeInsets.all(16), children: [
    if(settingsError!=null) Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.orange.shade50,borderRadius:BorderRadius.circular(12)), child: Text('Checkout settings warning: $settingsError')),
    const Text('Customer information',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)), const SizedBox(height:12), field('Customer full name',name), field('Mobile number',phone,type:TextInputType.phone), if(payment!='sm_pickup') field('Email',email,type:TextInputType.emailAddress,optional:true),
    const SizedBox(height:8), const Text('Delivery address',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)), const SizedBox(height:12),
    if(payment!='sm_pickup') ...[field('Complete address',address),field('City',city)],
    if(payment!='sm_pickup') field('Order note',note,optional:true),
    const SizedBox(height:8), const Text('Payment method',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
    RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'cod',groupValue:payment,onChanged:(v){setState(() { payment=v!; preview=null; });},title:const Text('Cash on Delivery')),
    RadioListTile<String>(contentPadding:EdgeInsets.zero,value:'sm_pickup',groupValue:payment,onChanged:(v){setState(() { payment=v!; preview=null; });},title:const Text('Shop Pickup')),
    const SizedBox(height:8), if(payment=='cod') ...[
      const Text('Your total reseller profit',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)), const SizedBox(height:8), field('Profit for the complete order (Rs.)',profit,type:TextInputType.number),
      field('Coupon code',coupon,optional:true),
      CheckboxListTile(contentPadding:EdgeInsets.zero,value:saveCustomer,onChanged:(v)=>setState(()=>saveCustomer=v??false),title:const Text('Save this customer in my Reseller Customer database'),subtitle:const Text('The existing checkout saves the customer when the order is placed.'),controlAffinity:ListTileControlAffinity.leading),
      OutlinedButton.icon(onPressed:submitting?null:refreshPreview,icon:const Icon(Icons.calculate_outlined),label:const Text('Calculate order using website rules')),
      if(preview!=null) Container(margin:const EdgeInsets.only(top:12),padding:const EdgeInsets.all(16),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Website checkout estimate',style:TextStyle(fontWeight:FontWeight.w800)),const SizedBox(height:10),_row('Products',preview!['items_subtotal']),_row('Delivery',preview!['delivery_charge']),_row('Handling',preview!['handling_charge']),_row('Reseller profit',preview!['total_order_profit']),_row('COD deduction from profit',preview!['cod_deducted_from_profit']),const Divider(),_row('Customer pays',preview!['customer_total_before_tax'],bold:true),_row('Net reseller profit',preview!['net_reseller_profit'],bold:true,color:Colors.green),Text(preview!['tax_note']?.toString()??'Final tax is calculated by WooCommerce.',style:const TextStyle(fontSize:11,color:Colors.black54)), const SizedBox(height:4), const Text('Coupon discounts are validated and applied by WooCommerce when the order is submitted.',style:TextStyle(fontSize:11,color:Colors.black54))])),
    ] else const Padding(padding:EdgeInsets.symmetric(vertical:8),child:Text('Pickup orders do not include reseller profit. Address fields are hidden.',style:TextStyle(color:Colors.black54))),
    const SizedBox(height:20), FilledButton(style:FilledButton.styleFrom(backgroundColor:brandMaroon,padding:const EdgeInsets.all(16)),onPressed:submitting?null:placeOrder,child:submitting?const SizedBox(height:18,width:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Text('PLACE ORDER')),
    const SizedBox(height:10), const Text('Final pricing, shipping, tax, stock and order validation are performed by your WordPress website.',textAlign:TextAlign.center,style:TextStyle(fontSize:11,color:Colors.black54)),
  ]));
  Widget _row(String label,dynamic value,{bool bold=false,Color? color})=>Padding(padding:const EdgeInsets.symmetric(vertical:4),child:Row(children:[Expanded(child:Text(label,style:TextStyle(fontWeight:bold?FontWeight.w800:FontWeight.normal,color:color))),Text('Rs. ${value??'0'}',style:TextStyle(fontWeight:bold?FontWeight.w800:FontWeight.normal,color:color))]));
}
