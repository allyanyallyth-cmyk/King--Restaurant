import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';
import '../services/restaurant_service.dart';
import 'attendance_screen.dart';
import 'cash_drawer_screen.dart';
import 'daily_reports_screen.dart';
import 'daily_operations_screen.dart';
import 'user_management_screen.dart';

class BasePage extends StatelessWidget {
 const BasePage({super.key,required this.user,required this.title,required this.child});
 final AppUser user; final String title; final Widget child;

 int get _selected => switch(title) {
  'لوحة المشرف' => 0,
  'حضور العمال' => 1,
  'المخزون' => 2,
  'شكاوى الزبائن' => 3,
  'المرتجع والضيافة' => 4,
  'تقرير نهاية اليوم' => 5,
  _ => 0,
 };

 void _go(BuildContext context,int index) {
  if(index==_selected)return;
  Widget page;
  switch(index) {
   case 0: page=SupervisorDashboard(user:user); break;
   case 1: page=AttendanceScreen(user:user); break;
   case 2: page=DailyReportsScreen(user:user,initialTab:0); break;
   case 3: page=DailyOperationsScreen(user:user,complaints:true); break;
   case 4: page=DailyOperationsScreen(user:user,complaints:false); break;
   default: page=DailyReportsScreen(user:user,initialTab:3); break;
  }
  Navigator.pushReplacement(context,MaterialPageRoute(builder:(_)=>page));
 }

 @override Widget build(BuildContext context)=>Scaffold(
  appBar:AppBar(title:Text(title),actions:[
   if(user.role!=AppRole.cashier) IconButton(tooltip:'تقارير اليوم',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>DailyReportsScreen(user:user,initialTab:user.role==AppRole.manager||user.role==AppRole.supervisor?3:user.role==AppRole.kitchen?1:0))),icon:const Icon(Icons.assessment_outlined)),
   if(user.role==AppRole.supervisor) IconButton(tooltip:'إدارة المستخدمين',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>UserManagementScreen(user:user))),icon:const Icon(Icons.manage_accounts)),
   IconButton(tooltip:'الحضور والانصراف',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AttendanceScreen(user:user))),icon:const Icon(Icons.event_available)),
   if(user.role==AppRole.cashier)IconButton(tooltip:'درج الكاشير',onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CashDrawerScreen(user:user))),icon:const Icon(Icons.point_of_sale)),
   IconButton(onPressed:()=>AuthService.instance.signOut(),icon:const Icon(Icons.logout))
  ]),
  body:child,
  bottomNavigationBar:user.role==AppRole.supervisor ? NavigationBar(
   selectedIndex:_selected,
   onDestinationSelected:(i)=>_go(context,i),
   destinations:const [
    NavigationDestination(icon:Icon(Icons.dashboard_outlined),selectedIcon:Icon(Icons.dashboard),label:'لوحة التحكم'),
    NavigationDestination(icon:Icon(Icons.event_available_outlined),selectedIcon:Icon(Icons.event_available),label:'حضور العمال'),
    NavigationDestination(icon:Icon(Icons.inventory_2_outlined),selectedIcon:Icon(Icons.inventory_2),label:'المخزون'),
    NavigationDestination(icon:Icon(Icons.report_problem_outlined),selectedIcon:Icon(Icons.report_problem),label:'الشكاوى'),
    NavigationDestination(icon:Icon(Icons.receipt_long_outlined),selectedIcon:Icon(Icons.receipt_long),label:'المرتجع والضيافة'),
    NavigationDestination(icon:Icon(Icons.summarize_outlined),selectedIcon:Icon(Icons.summarize),label:'نهاية اليوم'),
   ],
  ):null,
 );
}

class CashierScreen extends StatefulWidget {const CashierScreen({super.key,required this.user});final AppUser user;@override State<CashierScreen> createState()=>_CashierState();}
class _CashierState extends State<CashierScreen>{
 late final service=RestaurantService(widget.user.restaurantId);
 final cart=<String,Map<String,dynamic>>{}; bool busy=false; String paymentMethod='cash';
 double get total=>cart.values.fold<double>(0,(a,b)=>a+((b['price'] as num).toDouble()*(b['quantity'] as int)));
 Future<void> cancel(String id)async{
  final ctl=TextEditingController();
  final reason=await showDialog<String>(context:context,builder:(c)=>AlertDialog(title:const Text('إلغاء الفاتورة'),content:TextField(controller:ctl,maxLines:3,decoration:const InputDecoration(labelText:'سبب الإلغاء',hintText:'اكتب سبباً واضحاً')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('رجوع')),FilledButton(onPressed:()=>Navigator.pop(c,ctl.text),child:const Text('تأكيد الإلغاء'))]));
  if(reason==null)return;
  try{await service.cancelOrder(id,reason);if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ الإلغاء كسجل غير قابل للحذف.')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
 }
 @override Widget build(BuildContext context)=>BasePage(user:widget.user,title:'الكاشير',child:Column(children:[
  Expanded(child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:service.menu(),builder:(c,s){
   if(s.hasError)return Center(child:Text('خطأ القائمة: ${s.error}'));
   if(!s.hasData)return const Center(child:CircularProgressIndicator());
   return GridView.builder(padding:const EdgeInsets.all(8),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:1.35),itemCount:s.data!.docs.length,itemBuilder:(c,i){
    final d=s.data!.docs[i],x=d.data();return Card(child:InkWell(onTap:(){setState((){final old=cart[d.id];cart[d.id]={'menuItemId':d.id,'name':x['name'],'price':x['price'],'quantity':((old?['quantity']??0) as int)+1,'recipe':x['recipe']??{}};});},child:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[Text(x['name']??'',textAlign:TextAlign.center),Text('${x['price']??0}'),const Icon(Icons.add_circle_outline)]))));
   });
  })),
  if(cart.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:Column(children:[
   ...cart.entries.map((e)=>ListTile(dense:true,title:Text(e.value['name']),subtitle:Text('الكمية: ${e.value['quantity']}'),trailing:IconButton(onPressed:()=>setState(()=>cart.remove(e.key)),icon:const Icon(Icons.remove_circle_outline)))),
   Text('الإجمالي: ${total.toStringAsFixed(2)}',style:Theme.of(context).textTheme.titleLarge),
  ])),
  Padding(padding:const EdgeInsets.symmetric(horizontal:12),child:DropdownButtonFormField<String>(value:paymentMethod,decoration:const InputDecoration(labelText:'طريقة الدفع'),items:const [DropdownMenuItem(value:'cash',child:Text('نقداً')),DropdownMenuItem(value:'card',child:Text('الشبكة / البطاقة'))],onChanged:(v){if(v!=null)setState(()=>paymentMethod=v);})),
  Padding(padding:const EdgeInsets.all(12),child:FilledButton.icon(onPressed:cart.isEmpty||busy?null:()async{
   setState(()=>busy=true);try{await service.placeOrder(cart.values.toList(),paymentMethod:paymentMethod);if(mounted)setState(cart.clear);}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}finally{if(mounted)setState(()=>busy=false);}
  },icon:const Icon(Icons.check),label:Text(busy?'جارٍ الحفظ...':'إتمام الطلب • ${total.toStringAsFixed(2)}'))),
  const Divider(),
  const Padding(padding:EdgeInsets.all(8),child:Align(alignment:Alignment.centerRight,child:Text('حالة طلبات الكاشير'))),
  SizedBox(height:150,child:StreamBuilder(stream:widget.user.role==AppRole.supervisor?service.restaurantOrders():service.cashierOrders(),builder:(c,s){
   if(s.hasError)return Text('تعذر تحميل الطلبات: ${s.error}');
   return ListView(children:(s.data?.docs??[]).map((d)=>ListTile(title:Text('طلب #${d.id.substring(0,6)}'),subtitle:Text('${d.data()['status']} • '+(d.data()['items'] as List).map((e)=>'${e['name']} × ${e['quantity']}').join('، ')),trailing:d.data()['status']=='cancelled'?const Text('ملغاة'):TextButton(onPressed:()=>cancel(d.id),child:const Text('إلغاء فاتورة')))).toList());
  }))
 ]));
}

class KitchenScreen extends StatelessWidget {const KitchenScreen({super.key,required this.user});final AppUser user;
 @override Widget build(BuildContext context){final svc=RestaurantService(user.restaurantId);return BasePage(user:user,title:'المطبخ',child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:svc.newOrders(),builder:(c,s){
  if(s.hasError)return Center(child:Text('تعذر تحميل الطلبات: ${s.error}'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  if(s.data!.docs.isEmpty)return const Center(child:Text('لا توجد طلبات جديدة'));
  return ListView(children:s.data!.docs.map((d){final x=d.data();final time=(x['createdAt'] as Timestamp?)?.toDate();return Card(child:ListTile(title:Text('طلب #${d.id.substring(0,6)}'),subtitle:Text('${(x['items'] as List).map((e)=>'${e['name']} × ${e['quantity']}').join('\n')}\n${time==null?'':TimeOfDay.fromDateTime(time).format(context)}'),isThreeLine:true,trailing:FilledButton(onPressed:()=>svc.markReady(d.id),child:const Text('تم التجهيز'))));}).toList());
 }));}
}

class InventoryScreen extends StatelessWidget {
 const InventoryScreen({super.key,required this.user});final AppUser user;
 Future<void> _edit(BuildContext context,{DocumentSnapshot<Map<String,dynamic>>? doc})async{
  final d=doc?.data()??{};
  final name=TextEditingController(text:(d['itemName']??'').toString());
  final qty=TextEditingController(text:(d['quantity']??0).toString());
  final min=TextEditingController(text:(d['minQuantity']??0).toString());
  final unit=TextEditingController(text:(d['unit']??'حبة').toString());
  final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(doc==null?'إضافة صنف للمخزون':'تعديل بيانات المخزون'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:name,decoration:const InputDecoration(labelText:'اسم الصنف')),
   TextField(controller:qty,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'الكمية الحالية')),
   TextField(controller:min,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'حد التنبيه')),
   TextField(controller:unit,decoration:const InputDecoration(labelText:'الوحدة')),
  ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))]));
  if(yes!=true)return;
  final n=name.text.trim(),q=int.tryParse(qty.text),m=int.tryParse(min.text);
  if(n.isEmpty||q==null||q<0||m==null||m<0){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تحقق من الاسم والكميات.')));return;}
  final payload=<String,dynamic>{'itemName':n,'quantity':q,'minQuantity':m,'unit':unit.text.trim().isEmpty?'حبة':unit.text.trim(),'restaurantId':user.restaurantId,'updatedAt':FieldValue.serverTimestamp()};
  final col=FirebaseFirestore.instance.collection('inventory');
  if(doc==null){await col.add(payload);}else{await doc.reference.update(payload);}
 }
 Future<void> _delete(BuildContext context,DocumentSnapshot<Map<String,dynamic>> doc)async{
  final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('حذف صنف المخزون'),content:const Text('تأكد من عدم ارتباط الصنف بوصفات أو عمليات جارية. ستبقى حركات المخزون السابقة محفوظة.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('تراجع')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حذف الصنف'))]));
  if(yes==true)await doc.reference.delete();
 }
 @override Widget build(BuildContext context){final svc=RestaurantService(user.restaurantId);return BasePage(user:user,title:'المخزون',child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:svc.inventory(),builder:(c,s){
  if(s.hasError)return Center(child:Text('خطأ المخزون: ${s.error}'));
  if(!s.hasData)return const Center(child:CircularProgressIndicator());
  return ListView(padding:const EdgeInsets.all(12),children:[
   Row(children:[const Expanded(child:Text('أصناف المخزون',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold))),if(user.role==AppRole.supervisor)FilledButton.icon(onPressed:()=>_edit(context),icon:const Icon(Icons.add),label:const Text('إضافة صنف'))]),
   const SizedBox(height:8),
   ...s.data!.docs.map((d){final x=d.data();final low=(x['quantity'] as num? ??0)<=(x['minQuantity'] as num? ??0);return Card(child:ListTile(
    leading:CircleAvatar(child:Icon(low?Icons.warning_amber:Icons.inventory_2,color:low?Colors.red:null)),
    title:Text(x['itemName']??''),subtitle:Text('${x['quantity']} ${x['unit']??''} • الحد الأدنى ${x['minQuantity']??0}'),
    trailing:Wrap(spacing:0,children:[
     IconButton(tooltip:'استلام بضاعة',icon:const Icon(Icons.add_box_outlined),onPressed:()=>_receive(context,svc,d.id)),
     if(user.role==AppRole.supervisor)IconButton(tooltip:'تعديل',icon:const Icon(Icons.edit_outlined),onPressed:()=>_edit(context,doc:d)),
     if(user.role==AppRole.supervisor)IconButton(tooltip:'حذف',icon:const Icon(Icons.delete_outline,color:Colors.red),onPressed:()=>_delete(context,d)),
    ]),
   ));}),
  ]);
 }));}
 Future<void> _receive(BuildContext context,RestaurantService svc,String id)async{
  final ctl=TextEditingController();
  final value=await showDialog<int>(context:context,builder:(c)=>AlertDialog(title:const Text('إضافة بضاعة'),content:TextField(controller:ctl,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'الكمية المستلمة')),actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,int.tryParse(ctl.text)),child:const Text('حفظ'))]));
  if(value==null)return;try{await svc.receiveStock(id,value);}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString())));}
 }
}

class MenuManagementScreen extends StatefulWidget {
 const MenuManagementScreen({super.key,required this.user});final AppUser user;
 @override State<MenuManagementScreen> createState()=>_MenuManagementScreenState();
}
class _MenuManagementScreenState extends State<MenuManagementScreen>{
 final db=FirebaseFirestore.instance;
 Future<void> _edit(BuildContext context,{DocumentSnapshot<Map<String,dynamic>>? doc})async{
  final d=doc?.data()??{};final name=TextEditingController(text:(d['name']??'').toString());final price=TextEditingController(text:(d['price']??'').toString());
  final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:Text(doc==null?'إضافة صنف':'تعديل الصنف'),content:Column(mainAxisSize:MainAxisSize.min,children:[
   TextField(controller:name,decoration:const InputDecoration(labelText:'اسم الصنف')),
   TextField(controller:price,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'السعر بالريال')),
  ]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حفظ'))]));
  if(yes!=true)return;final n=name.text.trim(),p=double.tryParse(price.text.trim());
  if(n.isEmpty||p==null||p<0){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل اسماً وسعراً صحيحاً.')));return;}
  final payload=<String,dynamic>{'name':n,'price':p,'restaurantId':widget.user.restaurantId,'active':true,'recipe':Map<String,dynamic>.from(d['recipe']??{})};
  if(doc==null){await db.collection('menu').add(payload);}else{await doc.reference.update(payload);}
 }
 Future<void> _delete(BuildContext context,DocumentSnapshot<Map<String,dynamic>> doc)async{
  final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('حذف الصنف'),content:const Text('سيختفي الصنف من قائمة البيع. الطلبات السابقة وسجلاتها لن تتأثر.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('حذف'))]));
  if(yes==true)await doc.reference.delete();
 }
 @override Widget build(BuildContext context)=>BasePage(user:widget.user,title:'إدارة القائمة',child:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:db.collection('menu').where('restaurantId',isEqualTo:widget.user.restaurantId).snapshots(),builder:(c,s){
  if(s.hasError)return Center(child:Text('تعذر تحميل القائمة: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());
  return ListView(padding:const EdgeInsets.all(12),children:[
   Row(children:[const Expanded(child:Text('قائمة الطعام',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold))),FilledButton.icon(onPressed:()=>_edit(context),icon:const Icon(Icons.add),label:const Text('إضافة صنف'))]),
   ...s.data!.docs.map((d){final x=d.data();return Card(child:ListTile(leading:const CircleAvatar(child:Icon(Icons.restaurant_menu)),title:Text((x['name']??'صنف').toString()),subtitle:Text('${x['price']??0} ر.س'),trailing:Wrap(children:[
    IconButton(onPressed:()=>_edit(context,doc:d),icon:const Icon(Icons.edit_outlined)),
    IconButton(onPressed:()=>_delete(context,d),icon:const Icon(Icons.delete_outline,color:Colors.red)),
   ])));}),
  ]);
 }));
}

Widget _action(BuildContext context,String title,String subtitle,IconData icon,Widget page)=>Card(
 child:InkWell(borderRadius:BorderRadius.circular(18),onTap:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>page)),
  child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[
   Icon(icon,size:27,color:Theme.of(context).colorScheme.primary),const SizedBox(height:7),
   Text(title,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:15)),
   Text(subtitle,maxLines:1,overflow:TextOverflow.ellipsis,style:Theme.of(context).textTheme.bodySmall),
  ]))),
 );
class SalesSummaryCard extends StatefulWidget {
 const SalesSummaryCard({super.key,required this.user});
 final AppUser user;
 @override State<SalesSummaryCard> createState()=>_SalesSummaryCardState();
}
class _SalesSummaryCardState extends State<SalesSummaryCard> {
 final cash=TextEditingController(),network=TextEditingController(),invoiceName=TextEditingController(),invoiceAmount=TextEditingController();
 String invoiceType='مرتجع'; bool busy=false;
 String get day {final d=DateTime.now();return '${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';}
 String normalize(String v)=>v.replaceAllMapped(RegExp('[٠-٩]'),(m)=>String.fromCharCode(m[0]!.codeUnitAt(0)-0x0660+48)).replaceAllMapped(RegExp('[۰-۹]'),(m)=>String.fromCharCode(m[0]!.codeUnitAt(0)-0x06f0+48)).replaceAll('٫','.').replaceAll('،','.').replaceAll(',','.');
 double val(String v)=>double.tryParse(normalize(v))??0;
 @override void dispose(){cash.dispose();network.dispose();invoiceName.dispose();invoiceAmount.dispose();super.dispose();}
 Future<void> saveSales() async {
  if(busy)return; final c=val(cash.text),n=val(network.text);
  if(c<0||n<0){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('لا يمكن إدخال مبيعات سالبة.')));return;}
  setState(()=>busy=true);
  try{await FirebaseFirestore.instance.collection('daily_sales').doc('${widget.user.restaurantId}_$day').set({'restaurantId':widget.user.restaurantId,'date':day,'cash':c,'network':n,'updatedAt':FieldValue.serverTimestamp(),'updatedBy':widget.user.uid},SetOptions(merge:true));}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر حفظ المبيعات: $e')));}
  finally{if(mounted)setState(()=>busy=false);}
 }
 Future<void> addInvoice() async {
  final n=invoiceName.text.trim(),a=val(invoiceAmount.text);
  if(n.isEmpty||a<0){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('أدخل رقم الفاتورة ومبلغاً صحيحاً.')));return;}
  try{await FirebaseFirestore.instance.collection('daily_invoices').add({'restaurantId':widget.user.restaurantId,'date':day,'name':n,'type':invoiceType,'amount':a,'details':'فاتورة مسجلة من لوحة التحكم','createdBy':widget.user.uid,'createdAt':FieldValue.serverTimestamp()});invoiceName.clear();invoiceAmount.clear();}
  catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر إضافة الفاتورة: $e')));}
 }
 @override Widget build(BuildContext context){
  final db=FirebaseFirestore.instance;
  return StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(
   stream:db.collection('daily_sales').doc('${widget.user.restaurantId}_$day').snapshots(),
   builder:(context,salesSnap){
    final data=salesSnap.data?.data()??{};
    if(cash.text.isEmpty&&data['cash']!=null)cash.text=data['cash'].toString();
    if(network.text.isEmpty&&data['network']!=null)network.text=data['network'].toString();
    return StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
     stream:db.collection('daily_invoices').where('restaurantId',isEqualTo:widget.user.restaurantId).snapshots(),
     builder:(context,invoiceSnap){
      final invoices=(invoiceSnap.data?.docs??[]).where((d)=>d.data()['date']==day).toList();
      final returns=invoices.where((d)=>d.data()['type']=='مرتجع').fold<double>(0,(v,d)=>v+((d.data()['amount'] as num?)?.toDouble()??0));
      final c=val(cash.text.isEmpty?(data['cash']??0).toString():cash.text),n=val(network.text.isEmpty?(data['network']??0).toString():network.text);
      final total=c+n+returns;
      return Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
       const Text('مبيعات اليوم',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),
       Text(total.toStringAsFixed(2)+' ر.س',style:Theme.of(context).textTheme.headlineMedium),
       Text('كاش: ${c.toStringAsFixed(2)} | شبكة: ${n.toStringAsFixed(2)} | مرتجع: ${returns.toStringAsFixed(2)}'),
       const SizedBox(height:10),
       Row(children:[Expanded(child:TextField(controller:cash,keyboardType:const TextInputType.numberWithOptions(decimal:true),textDirection:TextDirection.ltr,decoration:const InputDecoration(labelText:'الكاش'),onChanged:(_)=>setState((){}))),const SizedBox(width:8),Expanded(child:TextField(controller:network,keyboardType:const TextInputType.numberWithOptions(decimal:true),textDirection:TextDirection.ltr,decoration:const InputDecoration(labelText:'الشبكة'),onChanged:(_)=>setState((){})))]),
       const SizedBox(height:8),FilledButton(onPressed:busy?null:saveSales,child:const Text('حفظ المبيعات')),
       const Divider(height:22),
       const Text('إضافة فاتورة',style:TextStyle(fontWeight:FontWeight.bold)),
       TextField(controller:invoiceName,decoration:const InputDecoration(labelText:'اسم / رقم الفاتورة')),
       const SizedBox(height:8),
       DropdownButtonFormField<String>(value:invoiceType,decoration:const InputDecoration(labelText:'نوع الفاتورة'),items:const [DropdownMenuItem(value:'مرتجع',child:Text('مرتجع')),DropdownMenuItem(value:'ملغية',child:Text('ملغية')),DropdownMenuItem(value:'ضيافة',child:Text('ضيافة'))],onChanged:(v)=>setState(()=>invoiceType=v??'مرتجع')),
       const SizedBox(height:8),
       TextField(controller:invoiceAmount,keyboardType:const TextInputType.numberWithOptions(decimal:true),textDirection:TextDirection.ltr,decoration:const InputDecoration(labelText:'المبلغ')),
       const SizedBox(height:8),OutlinedButton.icon(onPressed:addInvoice,icon:const Icon(Icons.add),label:const Text('إضافة فاتورة')),
      ])));
     });
   });
 }
}

class SupervisorDashboard extends StatelessWidget {const SupervisorDashboard({super.key,required this.user});final AppUser user;
 @override Widget build(BuildContext context){final db=FirebaseFirestore.instance;final rid=user.restaurantId;
  Stream<QuerySnapshot<Map<String,dynamic>>> q(String c)=>db.collection(c).where('restaurantId',isEqualTo:rid).snapshots();
  Widget metric(String c,String label)=>StreamBuilder(stream:q(c),builder:(context,s)=>Card(child:ListTile(title:Text(label),trailing:Text('${s.data?.docs.length??0}',style:Theme.of(context).textTheme.titleLarge))));
  return BasePage(user:user,title:'لوحة المشرف',child:ListView(padding:const EdgeInsets.all(12),children:[
   SalesSummaryCard(user:user),
   metric('cancelled_orders','الفواتير الملغاة'),
   StreamBuilder(stream:q('cash_drawer'),builder:(c,s){final shortage=(s.data?.docs??[]).where((d)=>d.data()['type']=='shift_close').fold<double>(0,(v,d)=>v+((d.data()['shortage'] as num?)?.toDouble()??0));return Card(child:ListTile(title:const Text('صافي العجز/الزيادة المسجلة'),trailing:Text(shortage.toStringAsFixed(2))));}),
   StreamBuilder(stream:q('raw_inventory'),builder:(c,s){final today=DateTime.now();final day='${today.year.toString().padLeft(4,'0')}-${today.month.toString().padLeft(2,'0')}-${today.day.toString().padLeft(2,'0')}';final low=(s.data?.docs??[]).where((d){final x=d.data();return x['date']==day&&(x['quantity'] as num? ??0)<=10;}).toList();return Card(child:ExpansionTile(title:Text('أصناف المخزون الخام المنخفضة: ${low.length}',style:const TextStyle(color:Colors.red)),children:low.map((d)=>ListTile(title:Text(d.data()['itemName']??''),subtitle:Text('${d.data()['quantity']} ${d.data()['unit']??''}'))).toList()));}),
   const SizedBox(height:14),const Text('إدارة المطعم',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),
   GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,childAspectRatio:1.55,crossAxisSpacing:10,mainAxisSpacing:10,children:[
    _action(context,'قائمة الطعام','إضافة وتعديل وحذف',Icons.restaurant_menu,MenuManagementScreen(user:user)),
    _action(context,'المخزون','إضافة وتعديل وحذف',Icons.inventory_2,InventoryScreen(user:user)),
    _action(context,'الكاشير','الطلبات والمبيعات',Icons.point_of_sale,CashierScreen(user:user)),
    _action(context,'المطبخ','متابعة التجهيز',Icons.soup_kitchen,KitchenScreen(user:user)),
    _action(context,'الموظفون','إدارة الصلاحيات',Icons.manage_accounts,UserManagementScreen(user:user)),
    _action(context,'الحضور','متابعة الدوام',Icons.event_available,AttendanceScreen(user:user)),
    _action(context,'التقارير','الجرد والتقرير اليومي',Icons.assessment,DailyReportsScreen(user:user,initialTab:3)),
    _action(context,'درج الكاشير','حركة الصندوق',Icons.account_balance_wallet,CashDrawerScreen(user:user)),
   ]),
   metric('attendance','سجلات الحضور'),
   StreamBuilder(stream:q('attendance'),builder:(c,s){final today=DateTime.now();final late=(s.data?.docs??[]).where((d){final x=d.data();final t=(x['checkIn'] as Timestamp?)?.toDate();return t!=null&&t.year==today.year&&t.month==today.month&&t.day==today.day&&(x['delayMinutes'] as num? ??0)>0;}).toList();return Card(child:ExpansionTile(title:Text('المتأخرون اليوم: ${late.length}'),children:late.map((d)=>ListTile(title:Text(d.data()['employeeName']??d.data()['userId']??''),trailing:Text('${d.data()['delayMinutes']} دقيقة'))).toList()));}),
  ]));
 }
}
