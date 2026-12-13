import 'package:flutter/material.dart';
import '../services/auth_service.dart';
class LoginScreen extends StatefulWidget {
 const LoginScreen({super.key});
 @override State<LoginScreen> createState()=>_LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen>{
 final email=TextEditingController(), password=TextEditingController(); bool busy=false; String? error;
 @override void dispose(){email.dispose();password.dispose();super.dispose();}
 Future<void> submit() async {
  setState(() { busy=true; error=null; });
  try { await AuthService.instance.signIn(email.text,password.text); }
  catch(e) { if(mounted) setState(()=>error=e.toString()); }
  finally { if(mounted) setState(()=>busy=false); }
 }
 @override Widget build(BuildContext context)=>Scaffold(body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:420),child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
 const Icon(Icons.restaurant,size:64,color:Color(0xffd4a72c)),const SizedBox(height:16),const Text('مشرف المطعم',style:TextStyle(fontSize:26,fontWeight:FontWeight.bold)),
 TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'البريد الإلكتروني')),
 TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'كلمة المرور')),
 if(error!=null) Text(error!,style:const TextStyle(color:Colors.red)),
 const SizedBox(height:16),FilledButton(onPressed:busy?null:submit,child:busy?const CircularProgressIndicator():const Text('تسجيل الدخول'))
 ])))));
}
