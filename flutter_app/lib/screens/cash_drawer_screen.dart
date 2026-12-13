import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';

class CashDrawerScreen extends StatefulWidget {
  const CashDrawerScreen({super.key,required this.user});
  final AppUser user;
  @override State<CashDrawerScreen> createState()=>_CashDrawerScreenState();
}
class _CashDrawerScreenState extends State<CashDrawerScreen>{
  final open=TextEditingController(), close=TextEditingController();
  bool busy=false;
  String? shiftId;
  double expected=0;
  CollectionReference<Map<String,dynamic>> get col=>FirebaseFirestore.instance.collection('cash_drawer');
  Future<void> refreshShift() async {
    final q=await col.where('restaurantId',isEqualTo:widget.user.restaurantId).where('cashierId',isEqualTo:widget.user.uid).where('type',isEqualTo:'shift_open').where('closed',isEqualTo:false).limit(1).get();
    if(q.docs.isNotEmpty){final candidate=q.docs.first;final closeDoc=await col.doc('${candidate.id}_close').get();if(!closeDoc.exists){shiftId=candidate.id;open.text='${candidate.data()['openAmount']??0}';}}
    if(mounted)setState((){});
  }
  Future<void> start() async {
    final amount=double.tryParse(open.text.trim());
    if(amount==null||amount<0){msg('أدخل مبلغ بداية صحيح');return;}
    setState(()=>busy=true);
    try{
      final existing=await col.where('restaurantId',isEqualTo:widget.user.restaurantId).where('cashierId',isEqualTo:widget.user.uid).where('type',isEqualTo:'shift_open').where('closed',isEqualTo:false).limit(1).get();
      if(existing.docs.any((d)=>d.id!='')){msg('يوجد شيفت مفتوح بالفعل.');return;}
      final ref=col.doc();
      await ref.set({'restaurantId':widget.user.restaurantId,'type':'shift_open','cashierId':widget.user.uid,'openAmount':amount,'closed':false,'createdAt':FieldValue.serverTimestamp()});
      shiftId=ref.id; msg('تم فتح الشيفت');
    }catch(e){msg(e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> finish() async {
    final actual=double.tryParse(close.text.trim());
    if(actual==null||actual<0||shiftId==null){msg('أدخل المبلغ الفعلي');return;}
    setState(()=>busy=true);
    try{
      final shiftSnap=await col.doc(shiftId).get();
      if(!shiftSnap.exists)throw StateError('الشيفت غير موجود.');
      final startedAt=shiftSnap.data()?['createdAt'] as Timestamp?;
      if(startedAt==null)throw StateError('وقت فتح الشيفت غير متوفر.');
      final sales=await col.where('restaurantId',isEqualTo:widget.user.restaurantId).where('cashierId',isEqualTo:widget.user.uid).where('type',whereIn:['sale','cash_sale','cash_reversal']).where('createdAt',isGreaterThanOrEqualTo:startedAt).get();
      final total=sales.docs.fold<double>(0,(v,d)=>v+((d.data()['amount'] as num?)?.toDouble()??0));
      final startAmount=(shiftSnap.data()?['openAmount'] as num?)?.toDouble()??0;
      final exp=startAmount+total;
      final ref=col.doc('${shiftId}_close');
      await FirebaseFirestore.instance.runTransaction((tx)async{
        final shift=await tx.get(col.doc(shiftId));
        final existing=await tx.get(ref);
        if(!shift.exists||existing.exists)throw StateError('الشيفت مغلق مسبقاً أو غير موجود.');
        tx.update(col.doc(shiftId),{'closed':true,'closedAt':FieldValue.serverTimestamp()});
        tx.set(ref,{'restaurantId':widget.user.restaurantId,'type':'shift_close','shiftId':shiftId,'cashierId':widget.user.uid,'openAmount':startAmount,'salesTotal':total,'expectedAmount':exp,'closeAmount':actual,'shortage':exp-actual,'createdAt':FieldValue.serverTimestamp()});
      });
      shiftId=null;open.clear();close.clear();msg('تم إغلاق الشيفت وحفظ العجز/الزيادة.');
    }catch(e){msg(e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  void msg(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  @override void initState(){super.initState();refreshShift();}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('درج الكاشير'),actions:[IconButton(onPressed:()=>AuthService.instance.signOut(),icon:const Icon(Icons.logout))]),body:Padding(padding:const EdgeInsets.all(16),child:ListView(children:[
    Text(shiftId==null?'فتح شيفت جديد':'الشيفت مفتوح',style:Theme.of(context).textTheme.titleLarge),
    TextField(controller:open,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'مبلغ بداية الشيفت')),
    const SizedBox(height:12),
    if(shiftId==null)FilledButton(onPressed:busy?null:start,child:const Text('فتح الدرج')) else ...[
      TextField(controller:close,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ الفعلي عند الإغلاق')),
      const SizedBox(height:12),
      FilledButton(onPressed:busy?null:finish,child:const Text('إغلاق الشيفت وحفظ النتيجة'))
    ],
    const SizedBox(height:20),
    StreamBuilder(stream:col.where('restaurantId',isEqualTo:widget.user.restaurantId).where('cashierId',isEqualTo:widget.user.uid).where('type',isEqualTo:'shift_close').orderBy('createdAt',descending:true).limit(10).snapshots(),builder:(c,s)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('سجلات الإغلاق السابقة',style:Theme.of(context).textTheme.titleMedium),
      ...(s.data?.docs??[]).map((d){final x=d.data();return ListTile(title:Text('المتوقع: ${x['expectedAmount']} • الفعلي: ${x['closeAmount']}'),subtitle:Text('العجز/الزيادة: ${x['shortage']}'));})
    ]))
  ])));
}
