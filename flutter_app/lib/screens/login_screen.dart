import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final username = TextEditingController();
  final password = TextEditingController();
  AppRole role = AppRole.cashier;
  bool busy = false;
  bool hidePassword = true;
  String? error;

  static const roles = <AppRole, String>{
    AppRole.supervisor: 'المشرف',
    AppRole.inventory: 'المخزن',
    AppRole.kitchen: 'المطبخ',
    AppRole.cashier: 'الكاشير',
  };

  @override
  void dispose() { username.dispose(); password.dispose(); super.dispose(); }

  Future<void> submit() async {
    if (username.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'أدخل اسم المستخدم وكلمة المرور.');
      return;
    }
    setState(() { busy = true; error = null; });
    try {
      await AuthService.instance.signIn(username.text, password.text, role);
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.restaurant, size: 68, color: Color(0xffd4a72c)),
              const SizedBox(height: 14),
              const Text('إدارة المطعم', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('اختر القسم ثم أدخل بيانات الدخول الخاصة بك', textAlign: TextAlign.center),
              const SizedBox(height: 24),
              DropdownButtonFormField<AppRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'الدخول إلى القسم', border: OutlineInputBorder(), prefixIcon: Icon(Icons.badge_outlined)),
                items: roles.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
                onChanged: busy ? null : (v) { if (v != null) setState(() => role = v); },
              ),
              const SizedBox(height: 14),
              TextField(controller: username, textInputAction: TextInputAction.next, autocorrect: false,
                decoration: const InputDecoration(labelText: 'اسم المستخدم', hintText: 'أدخِل الاسم الذي عيّنه المشرف', border: OutlineInputBorder(), prefixIcon: Icon(Icons.person_outline))),
              const SizedBox(height: 14),
              TextField(controller: password, obscureText: hidePassword, onSubmitted: (_) => busy ? null : submit(),
                decoration: InputDecoration(labelText: 'كلمة المرور', border: const OutlineInputBorder(), prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(onPressed: () => setState(() => hidePassword = !hidePassword), icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off)))),
              if (error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(error!, style: const TextStyle(color: Colors.redAccent), textAlign: TextAlign.center)),
              const SizedBox(height: 20),
              FilledButton(onPressed: busy ? null : submit, style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 15), backgroundColor: const Color(0xffb8860b)),
                child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('تسجيل الدخول')),
              const SizedBox(height: 28),
              const Text(
                'تطوير وبرمجة م/ صلاح العلياني',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xffb8860b),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ]),
          ),
        ),
      ),
    ),
  );
}
