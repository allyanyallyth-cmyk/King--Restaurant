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
    if(q.docs.isNotEmpty){final candidate=q.docs.first;if(candidate.data()['closed']!=true){shiftId=candidate.id;open.text='${candidate.data()['openAmount']??0}';}}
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
        if(!shift.exists||shift.data()?['closed']==true)throw StateError('الشيفت مغلق مسبقاً أو غير موجود.');
        tx.update(col.doc(shiftId),{'closed':true,'closedAt':FieldValue.serverTimestamp()});
        tx.set(ref,{'restaurantId':widget.user.restaurantId,'type':'shift_close','shiftId':shiftId,'cashierId':widget.user.uid,'openAmount':startAmount,'salesTotal':total,'expectedAmount':exp,'closeAmount':actual,'shortage':exp-actual,'createdAt':FieldValue.serverTimestamp()});
      });
      shiftId=null;open.clear();close.clear();msg('تم إغلاق الشيفت وحفظ العجز/الزيادة.');
    }catch(e){msg(e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> closeEmployeeShift(QueryDocumentSnapshot<Map<String,dynamic>> shift) async {
    if(widget.user.role!=AppRole.supervisor)return;
    final data=shift.data();
    if(data['closed']==true){msg('هذا الشيفت مغلق بالفعل.');return;}
    final controller=TextEditingController();
    final actual=await showDialog<double>(context:context,builder:(context)=>AlertDialog(
      title:const Text('إغلاق شيفت موظف'),
      content:TextField(controller:controller,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'المبلغ الفعلي في الدرج')),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context),child:const Text('إلغاء')),
        FilledButton(onPressed:()=>Navigator.pop(context,double.tryParse(controller.text.trim())),child:const Text('تأكيد الإغلاق')),
      ],
    ));
    controller.dispose();
    if(!mounted||actual==null||actual<0)return;
    setState(()=>busy=true);
    try{
      final cashierId=(data['cashierId']??'').toString();
      final startedAt=data['createdAt'] as Timestamp?;
      if(cashierId.isEmpty||startedAt==null)throw StateError('بيانات الشيفت غير مكتملة.');
      final sales=await col.where('restaurantId',isEqualTo:widget.user.restaurantId)
        .where('cashierId',isEqualTo:cashierId)
        .where('type',whereIn:['sale','cash_sale','cash_reversal'])
        .where('createdAt',isGreaterThanOrEqualTo:startedAt).get();
      final total=sales.docs.fold<double>(0,(v,d)=>v+((d.data()['amount'] as num?)?.toDouble()??0));
      final startAmount=(data['openAmount'] as num?)?.toDouble()??0;
      final expectedAmount=startAmount+total;
      final closeRef=col.doc('${shift.id}_close');
      await FirebaseFirestore.instance.runTransaction((tx)async{
        final current=await tx.get(shift.reference);
        final previousClose=await tx.get(closeRef);
        if(!current.exists||current.data()?['closed']==true||previousClose.exists){
          throw StateError('تم إغلاق هذا الشيفت مسبقاً.');
        }
        tx.update(shift.reference,{'closed':true,'closedAt':FieldValue.serverTimestamp(),'closedBy':widget.user.uid});
        tx.set(closeRef,{
          'restaurantId':widget.user.restaurantId,'type':'shift_close','shiftId':shift.id,
          'cashierId':cashierId,'closedBy':widget.user.uid,'openAmount':startAmount,
          'salesTotal':total,'expectedAmount':expectedAmount,'closeAmount':actual,
          'shortage':expectedAmount-actual,'createdAt':FieldValue.serverTimestamp(),
        });
      });
      msg('تم إغلاق شيفت الموظف وحفظ نتيجة الدرج.');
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
    ])),
    if(widget.user.role==AppRole.supervisor) ...[
      const SizedBox(height:24),
      Text('متابعة درج جميع الكاشيرين',style:Theme.of(context).textTheme.titleLarge),
      const SizedBox(height:8),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
        stream:col.where('restaurantId',isEqualTo:widget.user.restaurantId).limit(150).snapshots(),
        builder:(context,s){
          if(s.hasError)return Text('تعذر تحميل سجلات الدرج: ${s.error}');
          if(!s.hasData)return const Center(child:CircularProgressIndicator());
          final docs=[...s.data!.docs];
          docs.sort((a,b){
            final ta=(a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch??0;
            final tb=(b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch??0;
            return tb.compareTo(ta);
          });
          if(docs.isEmpty)return const Text('لا توجد حركات درج مسجلة لهذا المطعم.');
          return Column(children:docs.map((d){
            final x=d.data();
            final type=(x['type']??'').toString();
            final cashier=(x['cashierId']??'غير محدد').toString();
            final title=switch(type){
              'shift_open'=>'فتح شيفت • ${x['closed']==true?'مغلق':'مفتوح'}',
              'shift_close'=>'إغلاق شيفت',
              'cash_reversal'=>'مرتجع نقدي',
              'card_reversal'=>'عكس عملية شبكة',
              'sale'=>'مبيعات نقدية',
              'cash_sale'=>'مبيعات نقدية',
              _=>'حركة درج • $type',
            };
            final detail=switch(type){
              'shift_open'=>'بداية الشيفت: ${x['openAmount']??0} • الكاشير: $cashier',
              'shift_close'=>'المتوقع: ${x['expectedAmount']??0} • الفعلي: ${x['closeAmount']??0} • العجز/الزيادة: ${x['shortage']??0} • الكاشير: $cashier',
              _=>'المبلغ: ${x['amount']??0} • الكاشير: $cashier',
            };
            return Card(child:ListTile(
              leading:Icon(type=='shift_open'?Icons.lock_open:type=='shift_close'?Icons.lock:Icons.receipt_long),
              title:Text(title),
              subtitle:Text(detail),
              isThreeLine:true,
              trailing:type=='shift_open'&&x['closed']!=true
                ? TextButton(onPressed:busy?null:()=>closeEmployeeShift(d),child:const Text('إغلاق الشيفت'))
                : null,
            ));
          }).toList());
        },
      ),
    ],
  ])));
}
