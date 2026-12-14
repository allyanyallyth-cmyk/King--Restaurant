import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../services/user_admin_service.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key, required this.user});
  final AppUser user;
  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final name = TextEditingController();
  final username = TextEditingController();
  final phone = TextEditingController();
  final password = TextEditingController();
  AppRole newRole = AppRole.cashier;
  bool busy = false;
  String? error;
  String? success;

  static const roleNames = <AppRole, String>{
    AppRole.supervisor: 'مشرف', AppRole.inventory: 'مخزن',
    AppRole.kitchen: 'مطبخ', AppRole.cashier: 'كاشير',
  };

  @override
  void dispose() { name.dispose(); username.dispose(); phone.dispose(); password.dispose(); super.dispose(); }

  Future<void> create() async {
    if (name.text.trim().isEmpty || username.text.trim().isEmpty || password.text.length < 8) {
      setState(() => error = 'أدخل اسم الموظف واسم مستخدم وكلمة مرور لا تقل عن 8 أحرف.');
      return;
    }
    setState(() { busy = true; error = null; success = null; });
    try {
      await UserAdminService.instance.createUser(
        username: username.text, name: name.text, phone: phone.text,
        password: password.text, role: newRole,
      );
      name.clear(); username.clear(); phone.clear(); password.clear();
      if (mounted) setState(() => success = 'تم إنشاء الحساب وربطه بالقسم: ' + roleNames[newRole]!);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> changePassword(String uid, String displayName) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        title: Text('تعيين كلمة مرور — $displayName'),
        content: TextField(controller: controller, obscureText: true,
          decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة', helperText: '8 أحرف على الأقل')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('حفظ كلمة المرور')),
        ],
      )),
    );
    if (value == null) { controller.dispose(); return; }
    if (value.length < 8) {
      controller.dispose();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('كلمة المرور يجب ألا تقل عن 8 أحرف.')));
      return;
    }
    try {
      await UserAdminService.instance.setPassword(uid: uid, password: value);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تحديث كلمة المرور.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر تحديث كلمة المرور: $e')));
    } finally { controller.dispose(); }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.user.role != AppRole.supervisor) return const Scaffold(body: Center(child: Text('هذه الصفحة متاحة للمشرف فقط.')));
    final users = FirebaseFirestore.instance.collection('users')
        .where('restaurantId', isEqualTo: widget.user.restaurantId).snapshots();
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: const Text('إدارة المستخدمين'), backgroundColor: const Color(0xff183c32)),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('إنشاء حساب موظف', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الموظف')),
            TextField(controller: username, autocorrect: false,
              decoration: const InputDecoration(labelText: 'اسم المستخدم', helperText: '3–24 حرفاً إنجليزياً أو رقماً، ويجب أن يكون فريداً')),
            TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'رقم الهاتف (اختياري)')),
            DropdownButtonFormField<AppRole>(value: newRole, decoration: const InputDecoration(labelText: 'القسم والصلاحية'),
              items: roleNames.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
              onChanged: busy ? null : (v) { if (v != null) setState(() => newRole = v); }),
            TextField(controller: password, obscureText: true,
              decoration: const InputDecoration(labelText: 'كلمة المرور الأولية', helperText: '8 أحرف على الأقل')),
            if (error != null) Text(error!, style: const TextStyle(color: Colors.red)),
            if (success != null) Text(success!, style: const TextStyle(color: Colors.green)),
            const SizedBox(height: 10),
            FilledButton.icon(onPressed: busy ? null : create, icon: const Icon(Icons.person_add_alt_1),
              label: Text(busy ? 'جارٍ إنشاء الحساب...' : 'إنشاء المستخدم')),
          ],
        ))),
        const SizedBox(height: 10),
        const Text('حسابات هذا المطعم', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: users, builder: (context, snapshot) {
          if (snapshot.hasError) return Text('تعذر تحميل المستخدمين: ${snapshot.error}');
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final docs = snapshot.data!.docs;
          if (docs.isEmpty) return const Padding(padding: EdgeInsets.all(16), child: Text('لا توجد حسابات مسجلة.'));
          return Column(children: docs.map((doc) {
            final data = doc.data();
            final role = data['role']?.toString() ?? '';
            final matches = AppRole.values.where((r) => r.name == role);
            final roleLabel = matches.isEmpty ? 'حساب قديم' : (roleNames[matches.first] ?? 'حساب قديم');
            final displayName = (data['name'] ?? data['username'] ?? 'موظف').toString();
            return Card(child: ListTile(
              leading: CircleAvatar(child: Icon(role == 'supervisor' ? Icons.admin_panel_settings : Icons.person)),
              title: Text(displayName),
              subtitle: Text('${data['username'] ?? 'حساب بالبريد الإلكتروني'} • $roleLabel'),
              trailing: IconButton(tooltip: 'تعيين كلمة مرور جديدة', icon: const Icon(Icons.key, color: Color(0xffb8860b)),
                onPressed: () => changePassword(doc.id, displayName)),
            ));
          }).toList());
        }),
      ]),
    ));
  }
}
