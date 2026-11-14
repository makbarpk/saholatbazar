import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';

import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});
  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  bool loading = true, loadingMore = false, busy = false;
  final ImagePicker _imagePicker = ImagePicker();
  String? error;
  List<Map<String, dynamic>> transactions = [], accounts = [], topups = [], withdrawals = [];
  Map<String, dynamic> settings = {};
  int page = 1, totalPages = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.read<AppState>().isLoggedIn) load();
      else setState(() => loading = false);
    });
  }

  Future<void> _login() async {
    final result = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
    if (mounted && (result == true || context.read<AppState>().isLoggedIn)) await load();
  }

  Future<void> load({bool nextPage = false}) async {
    final state = context.read<AppState>();
    if (!state.isLoggedIn || busy || (nextPage && page >= totalPages)) return;
    final userId = state.user?['id']?.toString();
    final targetPage = nextPage ? page + 1 : 1;
    busy = true;
    setState(() {
      if (nextPage) loadingMore = true;
      else { loading = true; error = null; page = 1; }
    });
    try {
      if (!nextPage) {
        final failures = <String>[];

        Future<T> safeLoad<T>(
          String label,
          Future<T> Function() request,
          T fallback,
        ) async {
          try {
            return await request();
          } catch (e) {
            failures.add('$label: $e');
            return fallback;
          }
        }

        // Balance and each wallet section load independently. A single
        // unavailable endpoint must not prevent the other sections appearing.
        try {
          await state.loadWallet();
        } catch (e) {
          failures.add('Balance: $e');
        }

        final results = await Future.wait<dynamic>([
          safeLoad<Map<String, dynamic>>(
            'Ledger',
            () => state.api.walletTransactions(page: 1, perPage: 20),
            <String, dynamic>{},
          ),
          safeLoad<Map<String, dynamic>>(
            'Wallet settings',
            () => state.api.walletSettings(),
            <String, dynamic>{},
          ),
          safeLoad<List<dynamic>>(
            'Payout accounts',
            () => state.api.walletAccounts(),
            <dynamic>[],
          ),
          safeLoad<List<dynamic>>(
            'Top-up requests',
            () => state.api.walletTopups(),
            <dynamic>[],
          ),
          safeLoad<List<dynamic>>(
            'Withdrawal requests',
            () => state.api.walletWithdrawals(),
            <dynamic>[],
          ),
        ]);

        if (!mounted || !context.read<AppState>().isLoggedIn || context.read<AppState>().user?['id']?.toString() != userId) return;
        final ledger = results[0] as Map<String, dynamic>;
        setState(() {
          transactions = (ledger['transactions'] as List? ?? []).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
          settings = results[1] as Map<String,dynamic>;
          accounts = (results[2] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
          topups = (results[3] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
          withdrawals = (results[4] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
          page = 1;
          totalPages = (ledger['total_pages'] as num?)?.toInt() ?? 1;
          error = failures.isEmpty ? null : failures.join('\\n');
        });
      } else {
        final result = await state.api.walletTransactions(page: targetPage, perPage: 20);
        final rows = (result['transactions'] as List? ?? []).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
        if (!mounted || !context.read<AppState>().isLoggedIn || context.read<AppState>().user?['id']?.toString() != userId) return;
        setState(() {
          final ids = transactions.map((e) => e['id']?.toString()).toSet();
          transactions.addAll(rows.where((e) => !ids.contains(e['id']?.toString())));
          page = targetPage; totalPages = (result['total_pages'] as num?)?.toInt() ?? targetPage;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      busy = false;
      if (mounted) setState(() { loading = false; loadingMore = false; });
    }
  }

  Future<Map<String, String>?> _formDialog(String title, List<_Field> fields) async {
    final controllers = <String, TextEditingController>{for (final f in fields) f.key: TextEditingController()};
    String? selected;
    for (final field in fields) { if (field.options.isNotEmpty) { selected = field.options.first['id']; break; } }
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<Map<String,String>>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, setDialog) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Form(key: formKey, child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final f in fields) ...[
            if (f.bankOnly && !fields
                .where((item) => item.options.isNotEmpty)
                .expand((item) => item.options)
                .where((option) => option['id'] == selected)
                .any((option) => '${option['id']} ${option['label']}'.toLowerCase().contains('bank'))) const SizedBox.shrink() else ...[
            if (f.options.isNotEmpty)
              DropdownButtonFormField<String>(
                value: selected,
                decoration: InputDecoration(labelText: f.label),
                items: f.options.map((o) => DropdownMenuItem(value: o['id'].toString(), child: Text(o['label'].toString()))).toList(),
                onChanged: (v) => setDialog(() => selected = v),
                validator: (v) => v == null ? 'Please select one' : null,
              )
            else
              TextFormField(
                controller: controllers[f.key],
                decoration: InputDecoration(labelText: f.label),
                keyboardType: f.numeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : (f.numeric && (num.tryParse(v.trim()) ?? 0) <= 0 ? 'Enter a valid amount' : null),
              ),
            const SizedBox(height: 12),
            ],
          ],
        ]))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('CANCEL')),
          FilledButton(onPressed: () {
            if (!formKey.currentState!.validate()) return;
            final values = <String,String>{for (final e in controllers.entries) e.key: e.value.text.trim()};
            if (selected != null) values['selected'] = selected!;
            Navigator.pop(dialogContext, values);
          }, child: const Text('CONTINUE')),
        ],
      ),
    ));
    for (final c in controllers.values) { c.dispose(); }
    return result;
  }

  Future<void> _addAccount() async {
    final methods = (settings['payout_methods'] as List? ?? []).whereType<Map>().map((e) => {'id': e['id'].toString(), 'label': e['label'].toString()}).toList();
    if (methods.isEmpty) { _message('Payout methods are not configured.'); return; }
    final v = await _formDialog('Add payout account', [
      _Field('method','Payout method',options:methods),
      _Field('title','Account holder name'),
      _Field('number','Mobile number / IBAN'),
      _Field('bank_name','Bank name', bankOnly:true),
    ]);
    if (v == null || !mounted) return;
    await _action(() => context.read<AppState>().api.saveWalletAccount(method:v['selected']!,title:v['title']!,number:v['number']!,bankName:v['bank_name'] ?? ''), 'Payout account saved.');
  }

  Future<void> _topup() async {
    final methods = (settings['topup_methods'] as List? ?? []).whereType<Map>().map((e) => {'id':e['id'].toString(),'label':e['label'].toString()}).toList();
    if (methods.isEmpty) { _message('Top-up payment methods are not configured.'); return; }
    final v = await _formDialog('Request wallet top-up', [
      _Field('amount','Amount (Rs.)',numeric:true),
      _Field('method','Payment method',options:methods),
      _Field('sender_number','Sender mobile/account number'),
      _Field('trx_id','Transaction ID'),
    ]);
    if (v == null || !mounted) return;
    final method = (settings['topup_methods'] as List).firstWhere((e) => e['id'].toString() == v['selected']);
    final accountInfo = [method['title'],method['bank_name'],method['account_number']].where((e) => e != null && e.toString().isNotEmpty).join('\n');
    if (accountInfo.isNotEmpty) {
      final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: Text(method['label'].toString()),content: SelectableText(accountInfo),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('CANCEL')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('I HAVE PAID'))]));
      if (ok != true || !mounted) return;
    }
    XFile? receipt;
    final attach = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Payment receipt'),
        content: const Text('Kya aap payment receipt ki image attach karna chahte hain?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('SKIP')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ATTACH IMAGE')),
        ],
      ),
    );
    if (attach == true && mounted) {
      try {
        receipt = await _imagePicker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (receipt != null && await receipt.length() > 3 * 1024 * 1024) {
          _message('Receipt image 3 MB se choti honi chahiye.');
          return;
        }
      } catch (e) {
        _message('Receipt select nahi ho saki: $e');
        return;
      }
    }
    if (!mounted) return;
    await _action(() => context.read<AppState>().api.createWalletTopup(
      amount: num.parse(v['amount']!),
      method: v['selected']!,
      senderNumber: v['sender_number']!,
      transactionId: v['trx_id']!,
      receiptPath: receipt?.path,
    ), 'Top-up request submitted for verification.');
  }

  Future<void> _withdraw() async {
    if (accounts.isEmpty) {
      _message('Please add a payout account first.');
      await _addAccount();
      return;
    }
    final validAccounts = accounts.where((a) {
      final id = (a['id'] ?? a['account_id'] ?? a['payout_account_id'])?.toString().trim() ?? '';
      final number = (a['number'] ?? a['account_number'] ?? a['iban'] ?? a['mobile_number'])?.toString().trim() ?? '';
      return id.isNotEmpty && id != 'null' && number.isNotEmpty;
    }).toList();
    if (validAccounts.isEmpty) {
      _message('Saved payout account details are incomplete. Please add the account again.');
      await _addAccount();
      return;
    }
    final opts = validAccounts.map((a) {
      final method = (a['method_label'] ?? a['method_name'] ?? a['method'] ?? 'Payout').toString();
      final title = (a['title'] ?? a['account_title'] ?? a['account_name'] ?? a['holder_name'] ?? '').toString();
      final number = (a['number'] ?? a['account_number'] ?? a['iban'] ?? a['mobile_number']).toString();
      final bank = (a['bank_name'] ?? a['bank'] ?? '').toString();
      final id = (a['id'] ?? a['account_id'] ?? a['payout_account_id']).toString();
      return {'id': id, 'label': [method, title, number, bank].where((s) => s.trim().isNotEmpty).join(' · ')};
    }).toList();
    final v = await _formDialog('Request withdrawal', [
      _Field('amount','Amount (Rs.)',numeric:true),
      _Field('account','Payee / payout account',options:opts),
    ]);
    if (v == null || !mounted) return;
    final accountId = v['selected']?.trim() ?? '';
    if (accountId.isEmpty || accountId == 'null') {
      _message('Please select a valid payout account.');
      return;
    }
    await _action(() => context.read<AppState>().api.createWalletWithdrawal(
      amount: num.parse(v['amount']!),
      accountId: accountId,
    ), 'Withdrawal request submitted.');
  }

  Future<void> _action(Future<dynamic> Function() task, String success) async {
    try { await task(); if (!mounted) return; _message(success); await load(); }
    catch (e) { if (mounted) _message(e.toString()); }
  }

  Future<void> _deleteAccount(String id) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Remove payout account?'),content: const Text('This account will be removed from your saved payout methods.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('CANCEL')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('REMOVE'))]));
    if (ok == true && mounted) await _action(() => context.read<AppState>().api.deleteWalletAccount(id), 'Payout account removed.');
  }

  void _message(String text) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text))); }
  String _date(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '');
    if (d == null) return '';
    final x = d.toLocal();
    return '${x.day.toString().padLeft(2,'0')}/${x.month.toString().padLeft(2,'0')}/${x.year}';
  }

  Widget _requests(String title, List<Map<String,dynamic>> rows) => Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    const SizedBox(height:20),Text(title,style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
    if(rows.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('No requests yet',style:TextStyle(color:Colors.black54))),
    for(final r in rows.take(8)) Card(elevation:0,child:ListTile(
      title:Text('Rs. ${r['amount'] ?? '0.00'}',style:const TextStyle(fontWeight:FontWeight.w700)),
      subtitle:Text('${r['method_label'] ?? ''} · ${_date(r['created_at'])}${(r['admin_note'] ?? '').toString().isNotEmpty ? '\n${r['admin_note']}' : ''}'),
      trailing:Container(padding:const EdgeInsets.symmetric(horizontal:9,vertical:5),decoration:BoxDecoration(color:r['status']=='approved'?Colors.green.withValues(alpha:.12):r['status']=='rejected'?Colors.red.withValues(alpha:.12):Colors.orange.withValues(alpha:.12),borderRadius:BorderRadius.circular(20)),child:Text((r['status'] ?? 'pending').toString().toUpperCase(),style:const TextStyle(fontSize:10,fontWeight:FontWeight.w800))),
    )),
  ]);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('My Wallet'),actions:[if(context.watch<AppState>().isLoggedIn)IconButton(onPressed:loading?null:()=>load(),icon:const Icon(Icons.refresh))]),
    body:Consumer<AppState>(builder:(context,state,_) {
      if (!state.isLoggedIn) return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.account_balance_wallet_outlined,size:56),const SizedBox(height:12),const Text('Login required'),const SizedBox(height:14),FilledButton(onPressed:_login,child:const Text('LOGIN'))]));
      if (loading) return const Center(child:CircularProgressIndicator());
      if (error != null && transactions.isEmpty && settings.isEmpty) return Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(error!,textAlign:TextAlign.center),const SizedBox(height:12),OutlinedButton(onPressed:load,child:const Text('TRY AGAIN'))])));
      final wallet = state.walletData ?? {};
      return RefreshIndicator(onRefresh:load,child:ListView(padding:const EdgeInsets.all(16),physics:const AlwaysScrollableScrollPhysics(),children:[
        Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[brandMaroon,Color(0xFF9C4264)]),borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('AVAILABLE WALLET BALANCE',style:TextStyle(color:Colors.white70,fontSize:11,letterSpacing:1)),
          const SizedBox(height:12),Text('Rs. ${wallet['balance'] ?? '0.00'}',style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),
          const SizedBox(height:8),Text('Withdrawable: Rs. ${wallet['withdrawable'] ?? '0.00'}',style:const TextStyle(color:Colors.white70)),
        ])),
        const SizedBox(height:14),
        Wrap(spacing:8,runSpacing:8,children:[
          FilledButton.icon(onPressed:_topup,icon:const Icon(Icons.add_card),label:const Text('TOP UP')),
          OutlinedButton.icon(onPressed:_withdraw,icon:const Icon(Icons.account_balance),label:const Text('WITHDRAW')),
          OutlinedButton.icon(onPressed:_addAccount,icon:const Icon(Icons.manage_accounts),label:const Text('PAYOUT ACCOUNTS')),
        ]),
        if (error != null) Padding(padding:const EdgeInsets.only(top:8),child:Text(error!,style:const TextStyle(color:Colors.red))),
        const SizedBox(height:20),const Text('Saved payout accounts',style:TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
        if(accounts.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:10),child:Text('No payout account saved yet.',style:TextStyle(color:Colors.black54))),
        for(final a in accounts) Card(elevation:0,child:ListTile(leading:const Icon(Icons.account_balance_wallet_outlined),title:Text(a['title']?.toString() ?? ''),subtitle:Text('${a['method_label'] ?? a['method']} · ${a['number'] ?? ''}${(a['bank_name'] ?? '').toString().isNotEmpty ? ' · ${a['bank_name']}' : ''}'),trailing:IconButton(tooltip:'Remove account',icon:const Icon(Icons.delete_outline),onPressed:()=>_deleteAccount(a['id'].toString())))),
        _requests('Top-up requests',topups),_requests('Withdrawal requests',withdrawals),
        const SizedBox(height:22),const Text('Wallet Ledger',style:TextStyle(fontSize:18,fontWeight:FontWeight.w800)),
        if(transactions.isEmpty) const Padding(padding:EdgeInsets.symmetric(vertical:22),child:Center(child:Text('No wallet transactions yet'))),
        for(final t in transactions) Card(margin:const EdgeInsets.only(top:8),elevation:0,child:ListTile(
          leading:CircleAvatar(backgroundColor:t['type']=='credit'?Colors.green.withValues(alpha:.1):Colors.red.withValues(alpha:.1),child:Icon(t['type']=='credit'?Icons.add:Icons.remove,color:t['type']=='credit'?Colors.green:Colors.red)),
          title:Text(t['source_label']?.toString() ?? t['source']?.toString() ?? 'Wallet activity',style:const TextStyle(fontWeight:FontWeight.w700)),
          subtitle:Text('${(t['note'] ?? '').toString()}${_date(t['created_at']).isNotEmpty ? ' · ${_date(t['created_at'])}' : ''}'),
          trailing:Text('${t['type']=='credit'?'+':'-'} Rs. ${t['amount'] ?? '0.00'}',style:TextStyle(fontWeight:FontWeight.w800,color:t['type']=='credit'?Colors.green:Colors.red)),
        )),
        if(page<totalPages) Center(child:TextButton(onPressed:loadingMore?null:()=>load(nextPage:true),child:loadingMore?const CircularProgressIndicator():const Text('LOAD MORE TRANSACTIONS'))),
        const SizedBox(height:12),const Text('All wallet credits, withdrawals and profit releases are verified and processed by Saholat Bazar Wallet.',style:TextStyle(color:Colors.black54,height:1.5)),
      ]));
    }),
  );
}

class _Field {
  final String key, label;
  final bool numeric;
  final bool bankOnly;
  final List<Map<String,String>> options;
  _Field(this.key,this.label,{this.numeric=false,this.bankOnly=false,this.options=const []});
}
