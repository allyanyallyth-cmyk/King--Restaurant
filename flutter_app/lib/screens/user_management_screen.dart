import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';

class UserManagementScreen extends StatelessWidget {
 const UserManagementScreen({super.key,required this.user});
 final AppUser user;
 static const roles=<String,String>{'supervisor':'مشرف','inventory':'مخزن','kitchen':'مطبخ','cashier':'كاشير','manager':'مدير'};

 Future<void> _changeRole(BuildContext context,DocumentSnapshot<Map<String,dynamic>> doc) async {
  final current=doc.data()?['role']?.toString()??'cashier';
  String selected=roles.containsKey(current)?current:'cashier';
  final value=await showDialog<String>(context:context,builder:(c)=>StatefulBuilder(builder:(c,set)=>AlertDialog(
   title:const Text('تعديل صلاحية الموظف'),
   content:DropdownButtonFormField<String>(value:selected,items:roles.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:(v){if(v!=null)set(()=>selected=v);}),
   actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(c,selected),child:const Text('حفظ الصلاحية'))],
  )));
  if(value==null||value==current)return;
  await doc.reference.update({'role':value});
 }
 Future<void> _remove(BuildContext context,DocumentSnapshot<Map<String,dynamic>> doc) async {
  if(doc.id==FirebaseAuth.instance.currentUser?.uid){
   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('لا يمكن للمشرف إلغاء صلاحية حسابه الحالي.')));
   return;
  }
  final yes=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
   title:const Text('إلغاء صلاحية الموظف'),
   content:const Text('سيتم حذف ملف الصلاحيات من هذا المطعم، وبالتالي لن يتمكن الحساب من الدخول إلى التطبيق. سيبقى حساب Firebase Authentication وسجلاته التاريخية محفوظة.'),
   actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('تراجع')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('تأكيد الإلغاء'))],
  ));
  if(yes==true)await doc.reference.delete();
 }
 @override Widget build(BuildContext context){
  if(user.role!=AppRole.supervisor)return const Scaffold(body:Center(child:Text('هذه الصفحة متاحة للمشرف فقط.')));
  final stream=FirebaseFirestore.instance.collection('users').where('restaurantId',isEqualTo:user.restaurantId).snapshots();
  return Directionality(textDirection:TextDirection.rtl,child:Scaffold(
   appBar:AppBar(title:const Text('إدارة الموظفين')),
   body:StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:stream,builder:(context,s){
    if(s.hasError)return Center(child:Text('تعذر تحميل الموظفين: ${s.error}'));
    if(!s.hasData)return const Center(child:CircularProgressIndicator());
    final docs=s.data!.docs;
    return ListView(padding:const EdgeInsets.all(14),children:[
     Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Row(children:[Icon(Icons.admin_panel_settings_outlined),SizedBox(width:8),Text('إدارة كاملة لصلاحيات الفريق',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17))]),
      const SizedBox(height:8),
      const Text('يمكنك تعديل دور الموظف أو إلغاء وصوله للتطبيق. إنشاء حساب دخول جديد أو تغيير كلمة المرور يتطلب Firebase Authentication Console حالياً لأن المشروع يعمل على خطة Spark المجانية.'),
      const SizedBox(height:8),
      Text('المطعم: ${user.restaurantId}',style:const TextStyle(fontWeight:FontWeight.bold)),
     ]))),
     Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('فريق المطعم',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold)),Text('${docs.length} حساب')]),
     ...docs.map((doc){
      final d=doc.data();final role=d['role']?.toString()??'';
      return Card(child:ListTile(
       leading:CircleAvatar(child:Icon(role=='supervisor'?Icons.admin_panel_settings:Icons.person_outline)),
       title:Text((d['name']??'موظف').toString()),
       subtitle:Text('${roles[role]??role} • ${(d['phone']??'بدون هاتف').toString()}'),
       trailing:PopupMenuButton<String>(
        tooltip:'إجراءات الموظف',
        onSelected:(v)async{try{if(v=='role')await _changeRole(context,doc);if(v=='remove')await _remove(context,doc);}catch(e){if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('تعذر تنفيذ العملية: $e')));}},
        itemBuilder:(_)=>const [PopupMenuItem(value:'role',child:ListTile(leading:Icon(Icons.manage_accounts),title:Text('تعديل الصلاحية'))),PopupMenuItem(value:'remove',child:ListTile(leading:Icon(Icons.person_remove_outlined),title:Text('إلغاء الوصول')))],
       ),
      ));
     }),
    ]);
   }),
  ));
 }
}
