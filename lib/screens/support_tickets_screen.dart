import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';
import 'login_screen.dart';

class SupportTicketsScreen extends StatefulWidget {
  const SupportTicketsScreen({super.key});
  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen> {
  List<Map<String,dynamic>> _tickets=[];
  bool _loading=true;
  String? _error;
  int _page=1, _totalPages=1;

  @override
  void initState(){super.initState(); WidgetsBinding.instance.addPostFrameCallback((_)=>_load());}

  Future<void> _load({bool more=false}) async {
    final state=context.read<AppState>();
    if(!state.isLoggedIn || (more && _page>=_totalPages)) return;
    final userId=state.user?['id']?.toString();
    setState(()=>_loading=true);
    try{
      final result=await state.api.supportTickets(page:more?_page+1:1);
      final rows=(result['tickets'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
      if(!mounted || !context.read<AppState>().isLoggedIn || context.read<AppState>().user?['id']?.toString()!=userId) return;
      setState((){
        _tickets=more?[..._tickets,...rows]:rows;
        _page=more?_page+1:1;
        _totalPages=(result['total_pages'] as num?)?.toInt()??1;
        _error=null;
      });
    }catch(e){if(mounted)setState(()=>_error=e.toString());}
    finally{if(mounted)setState(()=>_loading=false);}
  }

  Future<void> _create() async {
    final done=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>const _CreateTicketScreen()));
    if(done==true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context){
    final loggedIn=context.watch<AppState>().isLoggedIn;
    return Scaffold(
      appBar:AppBar(title:const Text('Support Tickets')),
      floatingActionButton:loggedIn?FloatingActionButton.extended(
        backgroundColor:brandMaroon,foregroundColor:Colors.white,onPressed:_create,
        icon:const Icon(Icons.add),label:const Text('New ticket')):null,
      body:!loggedIn?Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.support_agent,size:54,color:Colors.black38),
        const SizedBox(height:12),const Text('Login to access your support tickets'),
        const SizedBox(height:14),
        FilledButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>const LoginScreen())),
          icon:const Icon(Icons.login),label:const Text('LOGIN')),
      ])): _loading&&_tickets.isEmpty?const Center(child:CircularProgressIndicator()):
      _error!=null&&_tickets.isEmpty?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        Text(_error!,textAlign:TextAlign.center),const SizedBox(height:12),
        OutlinedButton.icon(onPressed:()=>_load(),icon:const Icon(Icons.refresh),label:const Text('TRY AGAIN')),
      ]))):RefreshIndicator(onRefresh:()=>_load(),child:_tickets.isEmpty?
        ListView(physics:const AlwaysScrollableScrollPhysics(),children:const[
          SizedBox(height:150),Icon(Icons.support_agent,size:56,color:Colors.black26),
          SizedBox(height:12),Center(child:Text('No support tickets yet')),
          SizedBox(height:6),Center(child:Text('Tap New ticket if you need help.')),
        ]):ListView.separated(padding:const EdgeInsets.fromLTRB(14,14,14,90),
          physics:const AlwaysScrollableScrollPhysics(),
          itemCount:_tickets.length+(_page<_totalPages?1:0),
          separatorBuilder:(_,__)=>const SizedBox(height:9),
          itemBuilder:(context,i){
            if(i>=_tickets.length)return Center(child:OutlinedButton(onPressed:_loading?null:()=>_load(more:true),child:const Text('LOAD MORE')));
            final t=_tickets[i];final status=t['status']?.toString()??'open';
            final color=status=='resolved'?Colors.green:status=='awaiting'?Colors.orange:brandMaroon;
            return Card(elevation:0,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(14),side:const BorderSide(color:Color(0xFFEDE5E8))),
              child:ListTile(leading:CircleAvatar(backgroundColor:brandMaroon.withValues(alpha:.08),child:const Icon(Icons.confirmation_number_outlined,color:brandMaroon)),
                title:Text('#${t['id']} · ${t['subject']??'Support request'}',maxLines:2,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w700)),
                subtitle:Text('${t['category']??''} · ${t['status_label']??status}',style:TextStyle(color:color,fontWeight:FontWeight.w600)),
                trailing:const Icon(Icons.chevron_right),
                onTap:()async{final changed=await Navigator.push<bool>(context,MaterialPageRoute(builder:(_)=>_TicketDetailScreen(id:(t['id'] as num).toInt())));if(changed==true&&mounted)_load();}));
          })),
    );
  }
}

class _CreateTicketScreen extends StatefulWidget{
  const _CreateTicketScreen();
  @override
  State<_CreateTicketScreen> createState()=>_CreateTicketScreenState();
}
class _CreateTicketScreenState extends State<_CreateTicketScreen>{
  final _form=GlobalKey<FormState>();final _subject=TextEditingController();final _message=TextEditingController();
  final Map<String,TextEditingController> _values={};
  final Map<String,String> _selectValues={};
  Map<String,dynamic> _config={};String? _category;int _order=0;bool _loading=true,_saving=false;String? _error;
  @override
  void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_)=>_load());}
  Future<void> _load()async{try{
    final d=await context.read<AppState>().api.supportCategories();if(!mounted)return;
    final fields=(d['fields'] as List? ?? []).whereType<Map>();
    for(final f in fields){final k=f['key'].toString();_values[k]=TextEditingController();}
    final cats=(d['categories'] as List? ?? []).map((e)=>e.toString()).toList();
    setState(() { _config=d; _category=cats.isNotEmpty?cats.first:null; _loading=false; });
  }catch(e){if(mounted)setState(() { _error=e.toString(); _loading=false; });}}
  Future<void> _submit()async{
    if(!_form.currentState!.validate())return;setState(()=>_saving=true);
    try{
      final fields=<String,String>{for(final e in _values.entries)e.key:e.value.text.trim(),..._selectValues};
      await context.read<AppState>().api.createSupportTicket(subject:_subject.text.trim(),message:_message.text.trim(),category:_category??'',orderId:_order,fields:fields);
      if(!mounted)return;ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Support ticket submitted.')));Navigator.pop(context,true);
    }catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>_saving=false);}
  }
  @override
  void dispose(){_subject.dispose();_message.dispose();for(final c in _values.values){c.dispose();}super.dispose();}
  @override
  Widget build(BuildContext context){
    final cats=(_config['categories'] as List? ?? []).map((e)=>e.toString()).toList();
    final orders=(_config['orders'] as List? ?? []).whereType<Map>().toList();
    final fields=(_config['fields'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
    return Scaffold(appBar:AppBar(title:const Text('Open a Support Ticket')),
      body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(_error!,textAlign:TextAlign.center))):
      Form(key:_form,child:ListView(padding:const EdgeInsets.all(16),children:[
        DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'Category',border:OutlineInputBorder()),
          items:cats.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>setState(()=>_category=v),
          validator:(v)=>v==null?'Select a category':null),
        const SizedBox(height:14),
        TextFormField(controller:_subject,maxLength:190,decoration:const InputDecoration(labelText:'Subject',border:OutlineInputBorder()),
          validator:(v)=>v==null||v.trim().isEmpty?'Enter a subject':null),
        if(orders.isNotEmpty)...[
          const SizedBox(height:14),
          DropdownButtonFormField<int>(value:_order,decoration:const InputDecoration(labelText:'Related order (optional)',border:OutlineInputBorder()),
            items:[const DropdownMenuItem(value:0,child:Text('No order selected')),...orders.map((o)=>DropdownMenuItem(value:(o['id'] as num).toInt(),child:Text(o['label'].toString())))],
            onChanged:(v)=>setState(()=>_order=v??0)),
        ],
        for(final f in fields)...[
          const SizedBox(height:14),
          if(f['type']=='select')
            DropdownButtonFormField<String>(value:_selectValues[f['key'].toString()],decoration:InputDecoration(labelText:f['label'].toString(),border:const OutlineInputBorder()),
              items:((f['options'] as List? ?? []).map((e)=>e.toString())).map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),
              onChanged:(v)=>setState(()=>_selectValues[f['key'].toString()]=v??''),
              validator:f['required']==true?(v)=>v==null||v.isEmpty?'This field is required':null:null)
          else TextFormField(controller:_values[f['key'].toString()],maxLines:f['type']=='textarea'?3:1,
            keyboardType:f['type']=='number'?TextInputType.number:TextInputType.text,
            decoration:InputDecoration(labelText:'${f['label']}${f['required']==true?' *':''}',border:const OutlineInputBorder()),
            validator:f['required']==true?(v)=>v==null||v.trim().isEmpty?'This field is required':null:null),
        ],
        const SizedBox(height:14),
        TextFormField(controller:_message,minLines:5,maxLines:8,decoration:const InputDecoration(labelText:'Describe your issue',alignLabelWithHint:true,border:OutlineInputBorder()),
          validator:(v)=>v==null||v.trim().isEmpty?'Describe your issue':null),
        const SizedBox(height:20),
        FilledButton.icon(onPressed:_saving?null:_submit,
          icon:_saving?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send),
          label:Text(_saving?'SUBMITTING...':'SUBMIT TICKET')),
      ])));
  }
}

class _TicketDetailScreen extends StatefulWidget{
  final int id;const _TicketDetailScreen({required this.id});
  @override
  State<_TicketDetailScreen> createState()=>_TicketDetailScreenState();
}
class _TicketDetailScreenState extends State<_TicketDetailScreen>{
  final _reply=TextEditingController();Map<String,dynamic>? _ticket;List<Map<String,dynamic>> _replies=[];
  bool _loading=true,_sending=false;String? _error;
  @override
  void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_)=>_load());}
  Future<void> _load()async{try{
    final d=await context.read<AppState>().api.supportTicket(widget.id);if(!mounted)return;
    setState(() { _ticket=Map<String,dynamic>.from(d['ticket'] as Map); _replies=(d['replies'] as List? ?? []).whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList(); _loading=false; _error=null; });
  }catch(e){if(mounted)setState(() { _error=e.toString(); _loading=false; });}}
  Future<void> _send()async{if(_reply.text.trim().isEmpty)return;setState(()=>_sending=true);
    try{await context.read<AppState>().api.replySupportTicket(widget.id,_reply.text.trim());_reply.clear();await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Reply sent.')));}
    catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
    finally{if(mounted)setState(()=>_sending=false);}}
  @override
  void dispose(){_reply.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text('Ticket #${widget.id}')),
    body:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Text(_error!)):Column(children:[
      if(_ticket!=null)Container(width:double.infinity,padding:const EdgeInsets.all(14),color:brandMaroon.withValues(alpha:.06),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(_ticket!['subject']?.toString()??'',style:const TextStyle(fontSize:17,fontWeight:FontWeight.w800)),
        const SizedBox(height:5),Text('${_ticket!['category']??''} · ${_ticket!['status_label']??_ticket!['status']??''}',style:const TextStyle(color:brandMaroon,fontWeight:FontWeight.w600)),
      ])),
      Expanded(child:ListView(padding:const EdgeInsets.all(14),children:[
        for(final r in _replies)Align(alignment:r['is_customer']==true?Alignment.centerRight:Alignment.centerLeft,child:Container(
          constraints:const BoxConstraints(maxWidth:320),margin:const EdgeInsets.only(bottom:10),padding:const EdgeInsets.all(12),
          decoration:BoxDecoration(color:r['is_customer']==true?brandMaroon.withValues(alpha:.08):const Color(0xFFF0F1F5),borderRadius:BorderRadius.circular(13)),
          child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(r['author']?.toString()??'Support team',style:const TextStyle(fontSize:11,fontWeight:FontWeight.w800)),
            const SizedBox(height:5),Text(r['message']?.toString()??''),const SizedBox(height:5),
            Text(r['created']?.toString()??'',style:const TextStyle(fontSize:10,color:Colors.black45)),
          ]))),
      ])),
      SafeArea(top:false,child:Padding(padding:const EdgeInsets.fromLTRB(12,8,12,10),child:Row(children:[
        Expanded(child:TextField(controller:_reply,minLines:1,maxLines:4,decoration:const InputDecoration(hintText:'Write a reply...',border:OutlineInputBorder(),isDense:true))),
        const SizedBox(width:8),
        IconButton.filled(onPressed:_sending?null:_send,icon:_sending?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.send),
          color:Colors.white,style:IconButton.styleFrom(backgroundColor:brandMaroon)),
      ]))),
    ]));
}
