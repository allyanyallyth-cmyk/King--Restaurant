import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';

class UserManagementScreen extends StatelessWidget {
  const UserManagementScreen({super.key, required this.user});
  final AppUser user;

  static const roleNames = <String, String>{
    'supervisor': 'مشرف',
    'inventory': 'مخزن',
    'kitchen': 'مطبخ',
    'cashier': 'كاشير',
    'manager': 'مدير (حساب قائم)',
  };

  @override
  Widget build(BuildContext context) {
    if (user.role != AppRole.supervisor) {
      return const Scaffold(body: Center(child: Text('هذه الصفحة متاحة للمشرف فقط.')));
    }
    final users = FirebaseFirestore.instance
        .collection('users')
        .where('restaurantId', isEqualTo: user.restaurantId)
        .snapshots();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('إدارة المستخدمين'),
          backgroundColor: const Color(0xff183c32),
        ),
        body: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Row(children: [
                      Icon(Icons.info_outline, color: Color(0xffb8860b)),
                      SizedBox(width: 8),
                      Expanded(child: Text('إضافة موظف على الخطة المجانية',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                    ]),
                    const SizedBox(height: 8),
                    const Text(
                      'إنشاء حسابات Firebase Auth من داخل التطبيق يحتاج خادماً موثوقاً، '
                      'وهذه الخدمة غير متاحة حالياً على خطة Spark. للحفاظ على أمان الصلاحيات، '
                      'أنشئ الحساب من Firebase Console ثم أضف ملفه في Firestore.',
                    ),
                    const SizedBox(height: 12),
                    const Text('الخطوات المطلوبة', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    const Text('1. افتح Firebase Console ثم Authentication ← Users.'),
                    const Text('2. اختر Add user، واستخدم البريد الداخلي التالي:'),
                    const SelectableText('اسم_المستخدم@users.kingrestaurant.app',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                    const Text('استبدل اسم_المستخدم باسم إنجليزي فريد من 3 إلى 24 حرفاً أو رقماً أو (._-).'),
                    const Text('3. أدخل كلمة مرور لا تقل عن 8 أحرف، ثم أنشئ المستخدم.'),
                    const Text('4. انسخ UID الذي أنشأه Firebase.'),
                    const Text('5. افتح Firestore Database ← users ← Add document. اجعل Document ID هو UID نفسه.'),
                    const SizedBox(height: 8),
                    const Text('أضف الحقول التالية:', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SelectableText(
                      'uid: UID نفسه (String)\n'
                      'name: اسم الموظف (String)\n'
                      'phone: رقم الهاتف (String)\n'
                      'role: cashier أو kitchen أو inventory أو supervisor (String)\n'
                      'restaurantId: معرّف المطعم نفسه (String)',
                      style: TextStyle(fontFamily: 'monospace'),
                    ),
                    const SizedBox(height: 8),
                    Text('معرّف مطعمك الحالي: ' + user.restaurantId,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    const Text(
                      'مهم: لا تنشئ حساباً بدور supervisor إلا عند الحاجة الفعلية. '
                      'لا تشارك كلمات المرور ولا تحفظها في Firestore. تغيير كلمة المرور يتم من Authentication في Firebase Console.',
                      style: TextStyle(color: Colors.deepOrange),
                    ),
                    const SizedBox(height: 10),
                    const SelectableText(
                      'https://console.firebase.google.com/project/restaurants-d6b4e/authentication/users',
                    ),
                    const SizedBox(height: 4),
                    const SelectableText(
                      'https://console.firebase.google.com/project/restaurants-d6b4e/firestore',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text('حسابات هذا المطعم',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: users,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text('تعذر تحميل المستخدمين: ' + snapshot.error.toString());
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('لا توجد حسابات مسجلة لهذا المطعم.'),
                  );
                }
                return Column(
                  children: docs.map((doc) {
                    final data = doc.data();
                    final role = data['role']?.toString() ?? '';
                    final roleLabel = roleNames[role] ?? 'دور غير معروف';
                    final displayName = (data['name'] ?? 'موظف').toString();
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(role == 'supervisor'
                              ? Icons.admin_panel_settings
                              : Icons.person),
                        ),
                        title: Text(displayName),
                        subtitle: Text(roleLabel + ' • ' + (data['phone'] ?? 'بدون هاتف').toString()),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
