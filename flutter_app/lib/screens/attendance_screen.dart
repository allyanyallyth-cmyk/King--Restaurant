import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key, required this.user});
  final AppUser user;
  @override State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  bool busy = false;
  CollectionReference<Map<String,dynamic>> get records => FirebaseFirestore.instance.collection('attendance');
  Query<Map<String,dynamic>> get myRecords => widget.user.role==AppRole.supervisor
      ? records.where('restaurantId',isEqualTo:widget.user.restaurantId).orderBy('checkIn',descending:true).limit(100)
      : records.where('restaurantId',isEqualTo:widget.user.restaurantId).where('userId',isEqualTo:widget.user.uid).orderBy('checkIn',descending:true).limit(20);

  Future<void> punch(bool checkIn) async {
    if (busy) return;
    setState(()=>busy=true);
    try {
      final now=DateTime.now();
      if (checkIn) {
        final active=await records.where('restaurantId',isEqualTo:widget.user.restaurantId).where('userId',isEqualTo:widget.user.uid).where('checkOut',isNull: true).limit(1).get();
        if(active.docs.isNotEmpty) throw StateError('لديك تسجيل دخول مفتوح بالفعل.');
        final cutoff=DateTime(now.year,now.month,now.day,9);
        final delay=now.isAfter(cutoff)?now.difference(cutoff).inMinutes:0;
        await records.add({'restaurantId':widget.user.restaurantId,'userId':widget.user.uid,'employeeName':widget.user.name,'checkIn':Timestamp.fromDate(now),'delayMinutes':delay,'checkOut':null,'createdAt':FieldValue.serverTimestamp()});
      } else {
        final active=await records.where('restaurantId',isEqualTo:widget.user.restaurantId).where('userId',isEqualTo:widget.user.uid).where('checkOut',isNull: true).limit(1).get();
        if(active.docs.isEmpty) throw StateError('لا يوجد تسجيل دخول مفتوح.');
        await active.docs.first.reference.update({'checkOut':Timestamp.fromDate(now),'updatedAt':FieldValue.serverTimestamp()});
      }
      if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(checkIn?'تم تسجيل الدخول':'تم تسجيل الخروج')));
    } catch(e) { if(mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString()))); }
    finally { if(mounted) setState(()=>busy=false); }
  }

  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('الحضور والانصراف'),actions:[IconButton(onPressed:()=>AuthService.instance.signOut(),icon:const Icon(Icons.logout))]),
    body:Column(children:[
      Padding(padding:const EdgeInsets.all(16),child:Row(children:[
        Expanded(child:FilledButton.icon(onPressed:busy?null:()=>punch(true),icon:const Icon(Icons.login),label:const Text('دخول'))),
        const SizedBox(width:12),
        Expanded(child:OutlinedButton.icon(onPressed:busy?null:()=>punch(false),icon:const Icon(Icons.logout),label:const Text('خروج'))),
      ])),
      Expanded(child:StreamBuilder(stream:myRecords.snapshots(),builder:(c,s){
        if(s.hasError)return Center(child:Text('تعذر تحميل السجل: ${s.error}'));
        if(!s.hasData)return const Center(child:CircularProgressIndicator());
        return ListView(children:s.data!.docs.map((d){
          final x=d.data(); final a=(x['checkIn'] as Timestamp?)?.toDate(); final b=(x['checkOut'] as Timestamp?)?.toDate();
          return ListTile(leading:const Icon(Icons.event_available),title:Text('${widget.user.role==AppRole.supervisor?'${x['employeeName']??x['userId']} • ':''}${a==null?'—':TimeOfDay.fromDateTime(a).format(context)}'),subtitle:Text('الخروج: ${b==null?'لم يسجل':TimeOfDay.fromDateTime(b).format(context)} • التأخير: ${x['delayMinutes']??0} دقيقة'));
        }).toList());
      }))
    ])
  );
}
