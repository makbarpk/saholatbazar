import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../main.dart';
import '../state/app_state.dart';

class WalletScreen extends StatefulWidget { const WalletScreen({super.key}); @override State<WalletScreen> createState()=>_WalletScreenState(); }
class _WalletScreenState extends State<WalletScreen> {
  bool loading=true; String? error;
  @override void initState(){super.initState();load();}
  Future<void> load()async{try{await context.read<AppState>().loadWallet();}catch(e){error=e.toString();}if(mounted)setState(()=>loading=false);}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('My Wallet'),actions:[IconButton(onPressed:load,icon:const Icon(Icons.refresh))]),body:loading?const Center(child:CircularProgressIndicator()):error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Text(error!,textAlign:TextAlign.center))):Consumer<AppState>(builder:(context,state,_) {final w=state.walletData??{};return ListView(padding:const EdgeInsets.all(16),children:[Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(gradient:const LinearGradient(colors:[brandMaroon,Color(0xFF9C4264)]),borderRadius:BorderRadius.circular(20)),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('AVAILABLE WALLET BALANCE',style:TextStyle(color:Colors.white70,fontSize:11,letterSpacing:1)),const SizedBox(height:12),Text('Rs. ${w['balance']??'0.00'}',style:const TextStyle(color:Colors.white,fontSize:30,fontWeight:FontWeight.w900)),const SizedBox(height:8),Text('Withdrawable: Rs. ${w['withdrawable']??'0.00'}',style:const TextStyle(color:Colors.white70))]),),const SizedBox(height:16),const Text('Wallet is connected in read-only mode. Transactions and profit releases are managed by your existing Saholat Bazar wallet and reseller ledger.',style:TextStyle(color:Colors.black54,height:1.5))]);}));
}
