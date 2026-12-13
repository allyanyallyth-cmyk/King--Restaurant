import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/restaurant_service.dart';

class BasePage extends StatelessWidget {
 const BasePage({super.key,required this.user,required this.title,required this.child});
 final AppUser user; final String title; final Widget child;
 @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(title),actions:[IconButton(onPressed:()=>AuthService.instance.signOut(),icon:const Icon(Icons.logout))]),body:child);
}
class CashierScreen extends StatefulWidget {const CashierScreen({super.key,required this.user});final AppUser user;@override State<CashierScreen> createState()=>_CashierState();}
class _CashierState extends State<CashierScreen>{
 late final service=RestaurantService(widget.user.restaurantId); final cart=<String,Map<String,dynamic>>{}; final reason=TextEditingController(); bool busy=false;
 @override Widget build(BuildContext context)=>BasePage(user:widget.user,title:'الكاشير',child:Column(children:[
 Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:service.menu(),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());return GridView.count(crossAxisCount:2,children:s.data!.docs.map((d){final x=d.data();return Card(child:InkWell(onTap:(){setState((){final old=cart[d.id];cart[d.id]={'menuItemId':d.id,'name':x['name'],'price':x['price'],'quantity':((old?['quantity']??0) as int)+1,'recipe':x['recipe']??{}};});},child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(x['name']??''),Text('${x['price']??0}')] ))));}).toList());})),
 Text('عدد الأصناف: ${cart.values.fold<int>(0,(a,b)=>a+(b['quantity'] as int))}'),
 FilledButton(onPressed:cart.isEmpty||busy?null:()async{setState(()=>busy=true);try{await service.placeOrder(cart.values.toList());setState(cart.clear);}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>busy=false);}},child:const Text('إتمام الطلب')),
 Expanded(child:StreamBuilder(stream:service.readyOrders(),builder:(c,s)=>ListView(children:(s.data?.docs??[]).map((d)=>ListTile(title:Text('طلب جاهز ${d.id}'),subtitle:Text('${d.data()['items']}'))).toList())))
 ]));
}
class KitchenScreen extends StatelessWidget {const KitchenScreen({super.key,required this.user});final AppUser user;
 @override Widget build(BuildContext context){final svc=RestaurantService(user.restaurantId);return BasePage(user:user,title:'المطبخ',child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:svc.newOrders(),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());return ListView(children:s.data!.docs.map((d){final x=d.data();return Card(child:ListTile(title:Text('طلب #${d.id}'),subtitle:Text((x['items'] as List).map((e)=>'${e['name']} × ${e['quantity']}').join('\n')),trailing:FilledButton(onPressed:()=>svc.markReady(d.id),child:const Text('تم التجهيز'))));}).toList());}));}
}
class InventoryScreen extends StatelessWidget {const InventoryScreen({super.key,required this.user});final AppUser user;
 @override Widget build(BuildContext context){final svc=RestaurantService(user.restaurantId);return BasePage(user:user,title:'المخزون',child:StreamBuilder(stream:svc.inventory(),builder:(c,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());return ListView(children:s.data!.docs.map((d){final x=d.data();final low=(x['quantity'] as num? ??0)<=(x['minQuantity'] as num? ??0);return ListTile(title:Text(x['itemName']??''),subtitle:Text('${x['quantity']} ${x['unit']??''}'),trailing:low?const Text('الصنف على وشك النفاد',style:TextStyle(color:Colors.red)):null);}).toList());}));}
}
class SupervisorDashboard extends StatelessWidget {const SupervisorDashboard({super.key,required this.user});final AppUser user;
 @override Widget build(BuildContext context){final db=FirebaseFirestore.instance;final rid=user.restaurantId;Widget count(String collection,String title)=>StreamBuilder(stream:db.collection(collection).where('restaurantId',isEqualTo:rid).snapshots(),builder:(c,s)=>Card(child:ListTile(title:Text(title),trailing:Text('${s.data?.docs.length??0}'))));
 return BasePage(user:user,title:'لوحة المشرف',child:ListView(children:[count('orders','الطلبات'),count('cancelled_orders','الفواتير الملغاة'),count('cash_drawer','حركات الدرج'),StreamBuilder(stream:db.collection('inventory').where('restaurantId',isEqualTo:rid).snapshots(),builder:(c,s){final low=(s.data?.docs??[]).where((d)=>(d.data()['quantity'] as num? ??0)<=(d.data()['minQuantity'] as num? ??0)).length;return Card(child:ListTile(title:const Text('أصناف منخفضة المخزون'),trailing:Text('$low')));}),count('attendance','سجلات الحضور') ]));}
}
