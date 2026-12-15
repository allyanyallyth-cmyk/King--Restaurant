import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/app_user.dart';

class DailyOperationsScreen extends StatefulWidget {
  const DailyOperationsScreen({super.key, required this.user, required this.complaints});
  final AppUser user;
  final bool complaints;
  @override
  State<DailyOperationsScreen> createState() => _DailyOperationsScreenState();
}

class _DailyOperationsScreenState extends State<DailyOperationsScreen> {
  final db = FirebaseFirestore.instance;
  final name = TextEditingController();
  final details = TextEditingController();
  final amount = TextEditingController();
  String invoiceType = 'مرتجع';
  bool busy = false;

  String get day {
    final d = DateTime.now();
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String normalize(String value) => value
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 48))
      .replaceAllMapped(RegExp('[۰-۹]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x06f0 + 48))
      .replaceAll('٫', '.').replaceAll('،', '.').replaceAll(',', '.');

  @override
  void dispose() { name.dispose(); details.dispose(); amount.dispose(); super.dispose(); }

  Future<void> save() async {
    if (busy) return;
    final n = name.text.trim();
    final detail = details.text.trim();
    final a = double.tryParse(normalize(amount.text)) ?? 0;
    if (n.isEmpty || detail.isEmpty || (!widget.complaints && a < 0)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أكمل البيانات المطلوبة بشكل صحيح.')));
      return;
    }
    setState(() => busy = true);
    try {
      final collection = widget.complaints ? 'customer_complaints' : 'daily_invoices';
      await db.collection(collection).add({
        'restaurantId': widget.user.restaurantId,
        'date': day,
        'name': n,
        'details': detail,
        if (!widget.complaints) 'type': invoiceType,
        if (!widget.complaints) 'amount': a,
        'createdBy': widget.user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
      name.clear(); details.clear(); amount.clear();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ بنجاح.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذر الحفظ: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.complaints ? 'customer_complaints' : 'daily_invoices';
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      appBar: AppBar(title: Text(widget.complaints ? 'شكاوى الزبائن' : 'المرتجع والضيافة')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.complaints ? 'تسجيل شكوى جديدة' : 'إضافة فاتورة', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 10),
          TextField(controller: name, decoration: InputDecoration(labelText: widget.complaints ? 'اسم الزبون' : 'اسم / رقم الفاتورة')),
          const SizedBox(height: 8),
          if (!widget.complaints) DropdownButtonFormField<String>(
            value: invoiceType, decoration: const InputDecoration(labelText: 'نوع الفاتورة'),
            items: const [
              DropdownMenuItem(value: 'مرتجع', child: Text('مرتجع')),
              DropdownMenuItem(value: 'ملغية', child: Text('ملغية')),
              DropdownMenuItem(value: 'ضيافة', child: Text('ضيافة')),
            ], onChanged: (v) => setState(() => invoiceType = v ?? 'مرتجع'),
          ),
          if (!widget.complaints) const SizedBox(height: 8),
          if (!widget.complaints) TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'المبلغ')),
          const SizedBox(height: 8),
          TextField(controller: details, maxLines: 3, decoration: InputDecoration(labelText: widget.complaints ? 'تفاصيل الشكوى والإجراء' : 'ملاحظات الفاتورة')),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: busy ? null : save, icon: const Icon(Icons.save_outlined), label: Text(busy ? 'جارٍ الحفظ...' : 'حفظ')),
        ]))),
        const SizedBox(height: 12),
        Text(widget.complaints ? 'سجل الشكاوى اليوم' : 'فواتير اليوم', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: db.collection(collection).where('restaurantId', isEqualTo: widget.user.restaurantId).snapshots(),
          builder: (context, snap) {
            if (snap.hasError) return Text('تعذر تحميل السجل: ${snap.error}');
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final docs = snap.data!.docs.where((d) => d.data()['date'] == day).toList()
              ..sort((a,b) => ((b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0).compareTo((a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
            if (docs.isEmpty) return const Padding(padding: EdgeInsets.all(18), child: Text('لا توجد سجلات لهذا اليوم.', textAlign: TextAlign.center));
            return Column(children: docs.map((d) {
              final x = d.data();
              return Card(child: ListTile(
                leading: CircleAvatar(child: Icon(widget.complaints ? Icons.report_problem_outlined : Icons.receipt_long)),
                title: Text((x['name'] ?? '').toString()),
                subtitle: Text(widget.complaints ? (x['details'] ?? '').toString() : '${x['type']} • ${x['amount'] ?? 0} ر.س\n${x['details'] ?? ''}'),
                isThreeLine: !widget.complaints,
                trailing: widget.complaints ? null : Text((x['amount'] ?? 0).toString()),
              ));
            }).toList());
          },
        ),
      ]),
    ));
  }
}
