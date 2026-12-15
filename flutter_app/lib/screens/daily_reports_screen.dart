import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../models/app_user.dart';

const Color _green = Color(0xff7B1E3A);
const Color _gold = Color(0xffA64D68);
const Color _soft = Color(0xffF5F7F5);

class DailyReportsScreen extends StatefulWidget {
  const DailyReportsScreen({super.key, required this.user, this.initialTab = 0});
  final AppUser user;
  final int initialTab;
  @override
  State<DailyReportsScreen> createState() => _DailyReportsScreenState();
}

class _DailyReportsScreenState extends State<DailyReportsScreen> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final DateTime today = DateTime.now();
  final TextEditingController itemName = TextEditingController();
  final TextEditingController openingQty = TextEditingController();
  final TextEditingController receiptQty = TextEditingController();
  final TextEditingController rawTaken = TextEditingController(text: '0');
  final TextEditingController extraDish = TextEditingController();
  final TextEditingController extraDishQty = TextEditingController();
  final Map<String, TextEditingController> outputs = {
    'مضبي': TextEditingController(text: '0'),
    'مشوي': TextEditingController(text: '0'),
    'مضغوط': TextEditingController(text: '0'),
  };
  final Map<String, TextEditingController> soldInputs = {};
  final Map<String, TextEditingController> wasteInputs = {};
  final Map<String, TextEditingController> actualInputs = {};
  final Map<String, TextEditingController> quantityInputs = {};
  List<QueryDocumentSnapshot<Map<String, dynamic>>> rawRows = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> cookingRows = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> closingRows = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> invoiceRows = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> complaintRows = [];
  List<QueryDocumentSnapshot<Map<String, dynamic>>> attendanceRows = [];
  Map<String, dynamic> salesData = {};
  bool locked = false;
  bool busy = false;
  String? selectedRaw;
  String unit = 'حبة';
  String? sentTime;
  int tab = 0;

  String get restaurantId => widget.user.restaurantId;
  String get day => today.year.toString().padLeft(4, '0') + '-' +
      today.month.toString().padLeft(2, '0') + '-' + today.day.toString().padLeft(2, '0');
  bool get manager => widget.user.role == AppRole.manager || widget.user.role == AppRole.supervisor;
  bool get kitchen => widget.user.role == AppRole.kitchen;
  CollectionReference<Map<String, dynamic>> collection(String name) => db.collection(name);

  String cleanDigits(String value) => value
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x0660 + 48))
      .replaceAllMapped(RegExp('[۰-۹]'), (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x06f0 + 48))
      .replaceAll('٫', '.').replaceAll('،', '.').replaceAll(',', '.');
  double number(String? value) => double.tryParse(cleanDigits(value ?? '').replaceAll(',', '.')) ?? 0;

  @override
  void initState() {
    super.initState();
    tab = kitchen ? 1 : (manager ? widget.initialTab.clamp(0, 3) : 0);
    refreshData();
  }

  @override
  void dispose() {
    itemName.dispose(); openingQty.dispose(); receiptQty.dispose(); rawTaken.dispose();
    extraDish.dispose(); extraDishQty.dispose();
    for (final c in outputs.values) { c.dispose(); }
    for (final c in [...soldInputs.values, ...wasteInputs.values, ...actualInputs.values, ...quantityInputs.values]) { c.dispose(); }
    super.dispose();
  }

  Future<void> refreshData() async {
    try {
      final result = await Future.wait([
        collection('raw_inventory').where('restaurantId', isEqualTo: restaurantId).where('date', isEqualTo: day).get(),
        collection('daily_cooking').where('restaurantId', isEqualTo: restaurantId).where('date', isEqualTo: day).get(),
        collection('daily_closing').where('restaurantId', isEqualTo: restaurantId).where('date', isEqualTo: day).get(),
        collection('daily_reports').doc(restaurantId + '_' + day).get(),
        collection('daily_invoices').where('restaurantId', isEqualTo: restaurantId).get(),
        collection('daily_sales').doc(restaurantId + '_' + day).get(),
      ]);
      if (!mounted) return;
      var loadedComplaints = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      var loadedAttendance = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      if (widget.user.role == AppRole.supervisor) {
        final adminRecords = await Future.wait([
          collection('customer_complaints').where('restaurantId', isEqualTo: restaurantId).get(),
          collection('attendance').where('restaurantId', isEqualTo: restaurantId).get(),
        ]);
        loadedComplaints = (adminRecords[0] as QuerySnapshot<Map<String, dynamic>>).docs.where((d) => d.data()['date'] == day).toList();
        loadedAttendance = (adminRecords[1] as QuerySnapshot<Map<String, dynamic>>).docs.where((d) {
          final checkIn = (d.data()['checkIn'] as Timestamp?)?.toDate();
          return checkIn != null && checkIn.year == today.year && checkIn.month == today.month && checkIn.day == today.day;
        }).toList();
      }
      setState(() {
        rawRows = (result[0] as QuerySnapshot<Map<String, dynamic>>).docs;
        for (final row in rawRows) {
          quantityInputs.putIfAbsent(row.id, () => TextEditingController());
          quantityInputs[row.id]!.text = (row.data()['quantity'] ?? 0).toString();
        }
        cookingRows = (result[1] as QuerySnapshot<Map<String, dynamic>>).docs;
        closingRows = (result[2] as QuerySnapshot<Map<String, dynamic>>).docs;
        final report = (result[3] as DocumentSnapshot<Map<String, dynamic>>).data();
        invoiceRows = (result[4] as QuerySnapshot<Map<String, dynamic>>).docs.where((d) => d.data()['date'] == day).toList();
        salesData = (result[5] as DocumentSnapshot<Map<String, dynamic>>).data() ?? {};
        complaintRows = loadedComplaints;
        attendanceRows = loadedAttendance;
        locked = report?['isLocked'] == true;
        sentTime = report?['sentTimeFormatted'] as String?;
        if (selectedRaw == null || !rawRows.any((r) => r.id == selectedRaw)) {
          selectedRaw = rawRows.isEmpty ? null : rawRows.first.id;
        }
        for (final row in closingRows) {
          final x = row.data();
          soldInputs.putIfAbsent(row.id, () => TextEditingController());
          wasteInputs.putIfAbsent(row.id, () => TextEditingController());
          actualInputs.putIfAbsent(row.id, () => TextEditingController());
          soldInputs[row.id]!.text = (x['sold'] ?? 0).toString();
          wasteInputs[row.id]!.text = (x['waste'] ?? 0).toString();
          actualInputs[row.id]!.text = (x['actualRemaining'] ?? 0).toString();
        }
      });
    } catch (e) {
      if (mounted) notify('تعذر تحميل بيانات التقارير: ' + e.toString(), error: true);
    }
  }

  void notify(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message, textDirection: TextDirection.rtl),
      backgroundColor: error ? Colors.red.shade800 : _green,
    ));
  }

  Future<void> execute(Future<void> Function() task, String message) async {
    if (busy || locked) return;
    setState(() => busy = true);
    try {
      await task();
      await refreshData();
      if (mounted) notify(message);
    } catch (e) {
      if (mounted) notify(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> createRaw() => execute(() async {
    final name = itemName.text.trim();
    final qty = number(openingQty.text);
    if (name.isEmpty || qty <= 0) throw StateError('أدخل اسم الصنف والرصيد الافتتاحي.');
    if (rawRows.any((d) => d.data()['itemName'] == name)) throw StateError('الصنف موجود مسبقاً.');
    await collection('raw_inventory').add({
      'restaurantId': restaurantId, 'itemName': name, 'opening': qty,
      'added': 0, 'consumed': 0, 'quantity': qty, 'unit': unit,
      'date': day, 'lastUpdated': FieldValue.serverTimestamp(),
    });
    itemName.clear(); openingQty.clear();
  }, 'تمت إضافة الصنف إلى المخزون الخام');

  Future<void> receiveRaw(String id) => execute(() async {
    final qty = number(receiptQty.text);
    if (qty <= 0) throw StateError('أدخل كمية وارد صحيحة.');
    final ref = collection('raw_inventory').doc(id);
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists || snap.data()?['restaurantId'] != restaurantId) throw StateError('الصنف غير موجود.');
      final x = snap.data()!;
      tx.update(ref, {
        'added': (x['added'] as num? ?? 0) + qty,
        'quantity': (x['quantity'] as num? ?? 0) + qty,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    });
    receiptQty.clear();
  }, 'تم تسجيل الوارد');

  Future<void> saveRawQuantities() => execute(() async {
    final batch = db.batch();
    for (final row in rawRows) {
      final x = row.data();
      final quantity = number(quantityInputs[row.id]?.text);
      if (quantity < 0) throw StateError('لا يمكن أن يكون رصيد المخزون سالباً.');
      final consumed = (x['consumed'] as num? ?? 0).toDouble();
      final added = (x['added'] as num? ?? 0).toDouble();
      var opening = quantity + consumed - added;
      if (opening < 0) opening = quantity;
      batch.update(row.reference, {
        'quantity': quantity,
        'opening': opening,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    }
    if (rawRows.isNotEmpty) await batch.commit();
  }, 'تم حفظ وتحديث دفتر المخزون الخام');

  Future<void> deleteRaw(String id) async {
    final matches = rawRows.where((r) => r.id == id).toList();
    if (matches.isEmpty) return;
    final row = matches.first;
    final x = row.data();
    final hasMovements = (x['consumed'] as num? ?? 0) > 0 ||
        cookingRows.any((c) => c.data()['rawItemId'] == id);
    if (hasMovements) {
      notify('لا يمكن حذف "${x["itemName"]}" لوجود حركات صرف مسجلة عليه.', error: true);
      return;
    }
    if (rawRows.length <= 1) {
      notify('يجب الاحتفاظ بصنف خام واحد على الأقل.', error: true);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف صنف المخزون'),
        content: Text('هل تريد حذف "${x["itemName"]}"؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true) return;
    await execute(() async {
      final ref = collection('raw_inventory').doc(id);
      await db.runTransaction((tx) async {
        final snap = await tx.get(ref);
        if (!snap.exists || snap.data()?['restaurantId'] != restaurantId) {
          throw StateError('الصنف غير موجود.');
        }
        if ((snap.data()?['consumed'] as num? ?? 0) > 0) {
          throw StateError('لا يمكن حذف صنف عليه حركات صرف.');
        }
        tx.delete(ref);
      });
      if (selectedRaw == id) selectedRaw = null;
    }, 'تم حذف الصنف');
  }

  double pendingFor(String id) {
    final rows = cookingRows.where((d) => d.data()['rawItemId'] == id).toList();
    rows.sort((a, b) => ((b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0)
        .compareTo((a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
    return rows.isEmpty ? 0 : (rows.first.data()['pendingAfter'] as num? ?? 0).toDouble();
  }

  Future<void> approveCooking() => execute(() async {
    final id = selectedRaw;
    if (id == null) throw StateError('أضف صنفاً خاماً أولاً.');
    final taken = number(rawTaken.text);
    final dishes = <String, double>{};
    outputs.forEach((name, controller) {
      final qty = number(controller.text);
      if (qty > 0) dishes[name] = qty;
    });
    if (extraDish.text.trim().isNotEmpty && number(extraDishQty.text) > 0) {
      dishes[extraDish.text.trim()] = number(extraDishQty.text);
    }
    final cooked = dishes.values.fold<double>(0, (a, b) => a + b);
    if (cooked <= 0) throw StateError('أدخل كمية مطبوخة واحدة على الأقل.');
    final rawRef = collection('raw_inventory').doc(id);
    final batchRef = collection('daily_cooking').doc();
    await db.runTransaction((tx) async {
      final rawSnap = await tx.get(rawRef);
      if (!rawSnap.exists || rawSnap.data()?['restaurantId'] != restaurantId) throw StateError('صنف المخزون غير موجود.');
      final raw = rawSnap.data()!;
      final available = (raw['quantity'] as num? ?? 0).toDouble();
      final previousPending = (raw['pendingInKitchen'] as num?)?.toDouble() ?? pendingFor(id);
      if (taken < 0 || taken > available) throw StateError('المسحوب يتجاوز المتاح: ' + available.toString());
      if (cooked > taken + previousPending) throw StateError('المطبوخ يتجاوز المسحوب والمعلق.');
      final pending = taken + previousPending - cooked;
      final closeRefs = dishes.keys.map((name) => collection('daily_closing')
          .doc((day + '_' + id + '_' + name).replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_'))).toList();
      final closeSnaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final ref in closeRefs) { closeSnaps.add(await tx.get(ref)); }
      final approvedByRaw = Map<String, dynamic>.from(raw['approvedByRaw'] ?? {});
      for (final entry in dishes.entries) {
        approvedByRaw[entry.key] = ((approvedByRaw[entry.key] as num?)?.toDouble() ?? 0) + entry.value;
      }
      tx.update(rawRef, {
        'quantity': available - taken,
        'consumed': (raw['consumed'] as num? ?? 0) + taken,
        'pendingInKitchen': pending,
        'approvedByRaw': approvedByRaw,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      tx.set(batchRef, {
        'restaurantId': restaurantId, 'date': day, 'rawItem': raw['itemName'],
        'rawItemId': id, 'rawTaken': taken, 'cookedItems': dishes,
        'totalCooked': cooked, 'pendingAfter': pending,
        'createdAt': FieldValue.serverTimestamp(),
      });
      var i = 0;
      for (final entry in dishes.entries) {
        final old = closeSnaps[i].data() ?? {};
        final prepared = (old['prepared'] as num? ?? 0).toDouble() + entry.value;
        final sold = (old['sold'] as num? ?? 0).toDouble();
        final waste = (old['waste'] as num? ?? 0).toDouble();
        tx.set(closeRefs[i], {
          'restaurantId': restaurantId, 'date': day, 'itemName': entry.key,
          'rawSource': raw['itemName'], 'rawItemId': id, 'unit': raw['unit'] ?? 'حبة',
          'prepared': prepared, 'sold': sold, 'waste': waste,
          'actualRemaining': (old['actualRemaining'] as num? ?? 0).toDouble() + entry.value,
          'expectedRemaining': prepared - sold - waste, 'difference': 0,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        i++;
      }
    });
    rawTaken.text = '0'; extraDish.clear(); extraDishQty.clear();
    outputs.forEach((_, c) => c.text = '0');
  }, 'تم اعتماد الطبخ وخصم المسحوب من المخزون');

  Future<void> saveClosing() => execute(() async {
    final batch = db.batch();
    for (final row in closingRows) {
      final x = row.data();
      final prepared = (x['prepared'] as num? ?? 0).toDouble();
      final sold = number(soldInputs[row.id]?.text);
      final waste = number(wasteInputs[row.id]?.text);
      final actual = number(actualInputs[row.id]?.text);
      if (sold < 0 || waste < 0 || actual < 0 || sold + waste > prepared || actual > prepared) {
        throw StateError('تحقق من الكميات: البيع + الهدر والباقي الفعلي لا يجوز أن تتجاوز كل منها المجهز للصنف: ' + (x['itemName'] ?? '').toString());
      }
      final expected = prepared - sold - waste;
      batch.update(row.reference, {
        'sold': sold, 'waste': waste, 'actualRemaining': actual,
        'expectedRemaining': expected, 'difference': expected - actual,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }, 'تم حفظ الجرد الختامي');

  Map<String, List<Map<String, dynamic>>> buildGroups() {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final row in rawRows) {
      final x = row.data();
      final unitName = (x['unit'] ?? 'حبة').toString();
      final cooked = cookingRows.where((d) => d.data()['rawItemId'] == row.id)
          .fold<double>(0, (sum, d) => sum + (d.data()['totalCooked'] as num? ?? 0).toDouble());
      final related = closingRows.where((d) => d.data()['rawItemId'] == row.id);
      final waste = related.fold<double>(0, (sum, d) => sum + (d.data()['waste'] as num? ?? 0).toDouble());
      final pulled = (x['consumed'] as num? ?? 0).toDouble();
      final opening = (x['opening'] as num? ?? 0).toDouble();
      final pending = pulled - cooked - waste;
      (groups[unitName] ??= []).add({
        'name': x['itemName'], 'start': opening,
        'pulled': pulled, 'remaining': opening - pulled,
        'cooked': cooked, 'waste': waste, 'pending': pending,
      });
    }
    return groups;
  }

  String buildReportText() {
    final cash = (salesData['cash'] as num? ?? 0).toDouble();
    final network = (salesData['network'] as num? ?? 0).toDouble();
    final returns = invoiceRows.where((r) => r.data()['type'] == 'مرتجع').fold<double>(0, (v, r) => v + ((r.data()['amount'] as num?)?.toDouble() ?? 0));
    final out = StringBuffer('تقرير مطعمي اليومي - جدة\\nالتاريخ: ' + day + '\\n');
    out.writeln('ملخص المبيعات: كاش ' + cash.toString() + ' + شبكة ' + network.toString() + ' + المرتجعات النقدية (+) ' + returns.toString() + ' = الإجمالي ' + (cash + network + returns).toString());
    out.writeln('الفواتير:');
    for (final invoice in invoiceRows) {
      final x = invoice.data();
      out.writeln((x['name'] ?? '').toString() + ' • ' + (x['type'] ?? '').toString() + ' • ' + (x['amount'] ?? 0).toString());
    }
    out.writeln('الحضور والانصراف:');
    for (final row in attendanceRows) {
      final x = row.data();
      out.writeln((x['employeeName'] ?? x['userId'] ?? '').toString() + ' • دخول: ' +
          ((x['checkIn'] as Timestamp?)?.toDate().toString() ?? '—') + ' • خروج: ' +
          ((x['checkOut'] as Timestamp?)?.toDate().toString() ?? 'لم يسجل') + ' • تأخير: ' + (x['delayMinutes'] ?? 0).toString());
    }
    out.writeln('شكاوى الزبائن:');
    for (final row in complaintRows) {
      out.writeln((row.data()['name'] ?? '').toString() + ' • ' + (row.data()['details'] ?? '').toString());
    }
    for (final group in buildGroups().entries) {
      out.writeln('\\nالوحدة: ' + group.key);
      for (final row in group.value) {
        out.writeln(row['name'].toString() + ': أول اليوم ' + row['start'].toString() +
            '، مسحوب ' + row['pulled'].toString() + '، متبقي ' + row['remaining'].toString() +
            '، مطبوخ ' + row['cooked'].toString() + '، هدر ' + row['waste'].toString() +
            '، معلق بالمطبخ ' + row['pending'].toString());
      }
    }
    out.writeln('\\nالجرد الختامي:');
    for (final row in closingRows) {
      final x = row.data();
      out.writeln(x['itemName'].toString() + ': جهزنا ' + x['prepared'].toString() +
          '، بعنا ' + (x['sold'] ?? 0).toString() + '، هدر ' + (x['waste'] ?? 0).toString() +
          '، باقي فعلي ' + (x['actualRemaining'] ?? 0).toString() + '، فرق ' + (x['difference'] ?? 0).toString());
    }
    return out.toString();
  }

  Future<void> sendReport() => execute(() async {
    if (cookingRows.isEmpty) throw StateError('اعتمد دفعة طبخ واحدة على الأقل قبل الإرسال.');
    final closingBatch = db.batch();
    for (final row in closingRows) {
      final x = row.data();
      final prepared = (x['prepared'] as num? ?? 0).toDouble();
      final sold = number(soldInputs[row.id]?.text);
      final waste = number(wasteInputs[row.id]?.text);
      final actual = number(actualInputs[row.id]?.text);
      if (sold < 0 || waste < 0 || actual < 0 || sold + waste > prepared || actual > prepared) {
        throw StateError('يوجد صنف تجاوز فيه البيع أو الهدر أو الباقي الفعلي الكمية المجهزة: ' + x['itemName'].toString());
      }
      final expected = prepared - sold - waste;
      closingBatch.update(row.reference, {
        'sold': sold, 'waste': waste, 'actualRemaining': actual,
        'expectedRemaining': expected, 'difference': expected - actual,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    if (closingRows.isNotEmpty) await closingBatch.commit();
    final t = TimeOfDay.now();
    final formatted = (t.hourOfPeriod == 0 ? 12 : t.hourOfPeriod).toString() + ':' +
        t.minute.toString().padLeft(2, '0') + (t.period == DayPeriod.am ? ' ص' : ' م');
    await collection('daily_reports').doc(restaurantId + '_' + day).set({
      'restaurantId': restaurantId, 'date': day, 'isLocked': true,
      'sentTimeFormatted': formatted, 'sentAt': FieldValue.serverTimestamp(),
      'sentBy': widget.user.uid,
    }, SetOptions(merge: true));
  }, 'تم إرسال التقرير وقفل التعديل لهذا اليوم');

  Future<pw.Document> _createDailyPdf() async {
    final font = await PdfGoogleFonts.notoNaskhArabicRegular();
    final pdf = pw.Document();
    final groups = buildGroups();
    final cash = (salesData['cash'] as num? ?? 0).toDouble();
    final network = (salesData['network'] as num? ?? 0).toDouble();
    final returns = invoiceRows.where((r) => r.data()['type'] == 'مرتجع')
        .fold<double>(0, (v, r) => v + ((r.data()['amount'] as num?)?.toDouble() ?? 0));
    final cancelled = invoiceRows.where((r) => r.data()['type'] == 'ملغية')
        .fold<double>(0, (v, r) => v + ((r.data()['amount'] as num?)?.toDouble() ?? 0));
    final hospitality = invoiceRows.where((r) => r.data()['type'] == 'ضيافة')
        .fold<double>(0, (v, r) => v + ((r.data()['amount'] as num?)?.toDouble() ?? 0));
    final titleStyle = pw.TextStyle(font: font, fontSize: 17, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xff7B1E3A));
    final sectionStyle = pw.TextStyle(font: font, fontSize: 13, fontWeight: pw.FontWeight.bold, color: PdfColor.fromInt(0xff7B1E3A));
    final bodyStyle = pw.TextStyle(font: font, fontSize: 9);
    final headerStyle = pw.TextStyle(font: font, fontSize: 8, fontWeight: pw.FontWeight.bold, color: PdfColors.white);
    final tableBorder = pw.TableBorder.all(color: PdfColors.grey400, width: 0.5);
    pw.Widget heading(String text) => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 12, bottom: 6),
      child: pw.Text(text, style: sectionStyle, textDirection: pw.TextDirection.rtl),
    );
    pw.Widget table(List<String> headers, List<List<String>> rows) => pw.Table.fromTextArray(
      headers: headers,
      data: rows,
      headerStyle: headerStyle,
      cellStyle: bodyStyle,
      headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xff7B1E3A)),
      cellAlignment: pw.Alignment.centerRight,
      headerAlignment: pw.Alignment.centerRight,
      border: tableBorder,
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
      headerPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 7),
    );
    pdf.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      theme: pw.ThemeData.withFont(base: font),
      textDirection: pw.TextDirection.rtl,
      header: (context) => pw.Container(
        alignment: pw.Alignment.centerRight,
        padding: const pw.EdgeInsets.only(bottom: 7),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: PdfColor.fromInt(0xffA64D68), width: 1.2))),
        child: pw.Text('KING RESTAURANT • التقرير الإداري اليومي', style: pw.TextStyle(font: font, fontSize: 10, color: PdfColor.fromInt(0xff7B1E3A))),
      ),
      footer: (context) => pw.Container(
        alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text('التاريخ: $day     •     الصفحة ${context.pageNumber} من ${context.pagesCount}',
          style: pw.TextStyle(font: font, fontSize: 8, color: PdfColors.grey700)),
      ),
      build: (context) => [
        pw.SizedBox(height: 8),
        pw.Text('تقرير العمليات اليومية للمطعم', style: titleStyle, textDirection: pw.TextDirection.rtl),
        pw.SizedBox(height: 4),
        pw.Text('التاريخ: $day     |     أُعدّ التقرير: ${DateTime.now().toString().substring(0, 16)}',
          style: bodyStyle, textDirection: pw.TextDirection.rtl),
        heading('1. الملخص المالي والمبيعات'),
        table(['البيان', 'المبلغ (ر.س)'], [
          ['المبيعات النقدية - كاش', cash.toStringAsFixed(2)],
          ['مبيعات الشبكة', network.toStringAsFixed(2)],
          ['المرتجعات النقدية (+)', returns.toStringAsFixed(2)],
          ['الفواتير الملغية', cancelled.toStringAsFixed(2)],
          ['الضيافة', hospitality.toStringAsFixed(2)],
          ['إجمالي المبيعات حسب المعادلة المعتمدة', (cash + network + returns).toStringAsFixed(2)],
        ]),
        heading('2. سجل الفواتير والمرتجعات والضيافة'),
        table(['رقم / اسم الفاتورة', 'التصنيف', 'المبلغ (ر.س)', 'التفاصيل'], [
          for (final invoice in invoiceRows) [
            (invoice.data()['name'] ?? '—').toString(),
            (invoice.data()['type'] ?? '—').toString(),
            ((invoice.data()['amount'] as num?)?.toStringAsFixed(2) ?? '0.00'),
            (invoice.data()['details'] ?? '—').toString(),
          ],
          if (invoiceRows.isEmpty) ['لا توجد فواتير مسجلة', '—', '0.00', '—'],
        ]),
        heading('3. حركة المخزون الخام حسب الوحدة'),
        for (final group in groups.entries) ...[
          pw.Padding(padding: const pw.EdgeInsets.only(top: 5, bottom: 4),
            child: pw.Text('الوحدة: ${group.key}', style: bodyStyle, textDirection: pw.TextDirection.rtl)),
          table(['الصنف', 'رصيد أول اليوم', 'المسحوب للمطبخ', 'الرصيد المتبقي', 'المطبوخ', 'الهدر', 'باقي خام بالمطبخ'], [
            for (final row in group.value) [
              row['name'].toString(), row['start'].toString(), row['pulled'].toString(),
              row['remaining'].toString(), row['cooked'].toString(), row['waste'].toString(), row['pending'].toString(),
            ],
            if (group.value.length >= 2) [
              'إجمالي الوحدة',
              for (final key in ['start','pulled','remaining','cooked','waste','pending'])
                group.value.fold<double>(0, (sum, row) => sum + (row[key] as num).toDouble()).toStringAsFixed(2),
            ],
          ]),
        ],
        heading('4. دفعات الطبخ المعتمدة'),
        table(['الصنف الخام', 'الكمية المسحوبة', 'إجمالي المطبوخ', 'المتبقي المعلق'], [
          for (final row in cookingRows) [
            (row.data()['rawItem'] ?? '—').toString(),
            (row.data()['rawTaken'] ?? 0).toString(),
            (row.data()['totalCooked'] ?? 0).toString(),
            (row.data()['pendingAfter'] ?? 0).toString(),
          ],
          if (cookingRows.isEmpty) ['لا توجد دفعات طبخ', '0', '0', '0'],
        ]),
        heading('5. الجرد الختامي والمطابقة'),
        table(['الصنف', 'المجهز', 'المباع', 'الهدر', 'الباقي الفعلي', 'المتبقي المتوقع', 'الفرق'], [
          for (final row in closingRows) [
            (row.data()['itemName'] ?? '—').toString(),
            (row.data()['prepared'] ?? 0).toString(),
            (row.data()['sold'] ?? 0).toString(),
            (row.data()['waste'] ?? 0).toString(),
            (row.data()['actualRemaining'] ?? 0).toString(),
            (row.data()['expectedRemaining'] ?? 0).toString(),
            (row.data()['difference'] ?? 0).toString(),
          ],
          if (closingRows.isEmpty) ['لا توجد بيانات جرد ختامي', '0', '0', '0', '0', '0', '0'],
        ]),
        heading('6. حضور وانصراف العاملين'),
        table(['اسم الموظف', 'وقت الدخول', 'وقت الخروج', 'التأخير بالدقائق'], [
          for (final row in attendanceRows) [
            (row.data()['employeeName'] ?? row.data()['userId'] ?? '—').toString(),
            ((row.data()['checkIn'] as Timestamp?)?.toDate().toString() ?? '—'),
            ((row.data()['checkOut'] as Timestamp?)?.toDate().toString() ?? 'لم يسجل'),
            (row.data()['delayMinutes'] ?? 0).toString(),
          ],
          if (attendanceRows.isEmpty) ['لا توجد سجلات حضور اليوم', '—', '—', '0'],
        ]),
        heading('7. شكاوى الزبائن والإجراءات'),
        table(['اسم الزبون', 'تفاصيل الشكوى والإجراء'], [
          for (final row in complaintRows) [
            (row.data()['name'] ?? '—').toString(),
            (row.data()['details'] ?? '—').toString(),
          ],
          if (complaintRows.isEmpty) ['لا توجد شكاوى مسجلة اليوم', '—'],
        ]),
        heading('8. الملاحظات والتنبيهات'),
        pw.Text(
          (groups.values.expand((g) => g).any((r) => (r['pending'] as num) < 0 || (r['remaining'] as num) < 0) ||
            closingRows.any((r) => ((r.data()['difference'] as num?)?.toDouble() ?? 0) != 0))
            ? 'تنبيه: توجد أرصدة سالبة أو فروقات جرد. يرجى المراجعة قبل الاعتماد.'
            : 'لم تُسجل فروقات في أرصدة المخزون أو الجرد ضمن البيانات المتاحة.',
          style: bodyStyle, textDirection: pw.TextDirection.rtl),
        pw.SizedBox(height: 18),
        pw.Row(children: [
          pw.Expanded(child: pw.Text('اعتماد المشرف: ................................', style: bodyStyle, textDirection: pw.TextDirection.rtl)),
          pw.SizedBox(width: 20),
          pw.Expanded(child: pw.Text('اعتماد الإدارة: ................................', style: bodyStyle, textDirection: pw.TextDirection.rtl)),
        ]),
      ],
    ));
    return pdf;
  }

  Future<void> exportPdf() async {
    try {
      final pdf = await _createDailyPdf();
      await Printing.layoutPdf(onLayout: (_) async => pdf.save(), name: 'king-restaurant-daily-report-$day.pdf');
    } catch (e) {
      if (mounted) notify('تعذر إنشاء ملف PDF: $e', error: true);
    }
  }

  Future<void> sharePdf() async {
    try {
      final pdf = await _createDailyPdf();
      final bytes = await pdf.save();
      await Printing.sharePdf(bytes: bytes, filename: 'king-restaurant-daily-report-$day.pdf');
    } catch (e) {
      if (mounted) notify('تعذرت مشاركة ملف PDF: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = manager ? [0, 1, 2, 3] : (kitchen ? [1] : [0, 3]);
    final safeTab = pages.contains(tab) ? tab : pages.first;
    final titles = ['المخزون الخام - بداية اليوم','الطبخ - الصباح','الجرد - نهاية اليوم','التقرير اليومي النهائي'];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: _soft,
      appBar: AppBar(
        backgroundColor: _green, foregroundColor: Colors.white,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titles[safeTab], style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          Text('تقارير مطعمي Reports • ' + day, style: const TextStyle(color: _gold, fontSize: 11)),
        ]),
        actions: [IconButton(onPressed: refreshData, icon: const Icon(Icons.refresh), tooltip: 'تحديث')],
      ),
      body: Column(children: [
        if (locked) Container(width: double.infinity, color: Colors.red.shade50, padding: const EdgeInsets.all(9),
          child: const Text('🔒 تم إرسال التقرير للمدير — التعديل مغلق لهذا اليوم',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
        Expanded(child: busy ? const Center(child: CircularProgressIndicator()) : _page(safeTab)),
      ]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: const Color(0xff64182F), indicatorColor: _gold.withOpacity(.25),
        selectedIndex: pages.indexOf(safeTab),
        onDestinationSelected: (i) => setState(() => tab = pages[i]),
        destinations: [
          if (manager || widget.user.role == AppRole.inventory) const NavigationDestination(icon: Icon(Icons.inventory_2_outlined, color: Colors.white), label: 'المخزون'),
          if (manager || kitchen) const NavigationDestination(icon: Icon(Icons.soup_kitchen_outlined, color: Colors.white), label: 'الطبخ'),
          if (manager) const NavigationDestination(icon: Icon(Icons.fact_check_outlined, color: Colors.white), label: 'الجرد'),
          if (manager || widget.user.role == AppRole.inventory) const NavigationDestination(icon: Icon(Icons.assessment_outlined, color: Colors.white), label: 'التقرير'),
        ],
      ),
    ));
  }

  Widget _page(int index) {
    if (index == 0) return _rawPage();
    if (index == 1) return _cookingPage();
    if (index == 2) return _closingPage();
    return _reportPage();
  }

  Widget section(String title, Widget child) => Card(
    color: Colors.white, elevation: 1,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xffE0E6E2))),
    child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(color: _green, fontWeight: FontWeight.bold, fontSize: 15)),
      const SizedBox(height: 10), child,
    ])),
  );

  Widget numberField(TextEditingController controller, String label) => TextField(
    controller: controller, enabled: !locked,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textDirection: TextDirection.ltr,
    onChanged: (value) {
      final clean = cleanDigits(value);
      if (clean != value) controller.value = TextEditingValue(text: clean, selection: TextSelection.collapsed(offset: clean.length));
      if (mounted) setState(() {});
    },
    decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
  );

  Widget _rawPage() => ListView(padding: const EdgeInsets.all(12), children: [
    section('الرصيد الحالي للمخزون الخام', Column(children: [
      const Align(alignment: Alignment.centerRight, child: Text('المتاح = افتتاحي + الوارد - المنصرف', style: TextStyle(color: _green, fontSize: 11))),
      for (final row in rawRows) Builder(builder: (_) {
        final x = row.data();
        final qty = (x['quantity'] as num? ?? 0).toDouble();
        final consumed = (x['consumed'] as num? ?? 0).toDouble();
        final moved = consumed > 0 || cookingRows.any((c) => c.data()['rawItemId'] == row.id);
        final low = qty <= 10;
        return Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: low ? _gold : const Color(0xffE0E6E2)),
            ),
            child: Column(children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x['itemName'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text('افتتاحي: ${x["opening"] ?? 0} • وارد: +${x["added"] ?? 0} • منصرف: -${x["consumed"] ?? 0}',
                    style: const TextStyle(fontSize: 10, color: Colors.black54)),
                ])),
                SizedBox(width: 92, child: numberField(quantityInputs[row.id]!, 'الرصيد')),
                const SizedBox(width: 5),
                Text((x['unit'] ?? 'حبة').toString(), style: const TextStyle(color: _green, fontWeight: FontWeight.bold)),
                if (rawRows.length > 1) IconButton(
                  tooltip: moved ? 'لا يمكن حذف صنف عليه حركات صرف' : 'حذف الصنف',
                  onPressed: locked || moved ? null : () => deleteRaw(row.id),
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                ),
              ]),
              if (low) Align(
                alignment: Alignment.centerRight,
                child: Text('⚠️ تنبيه مخزن: الرصيد منخفض (${qty.toString()} ${x["unit"] ?? "حبة"})',
                  style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold, fontSize: 11)),
              ),
            ]),
          ),
        );
      }),
      if (rawRows.isEmpty) const Text('لا توجد أصناف خام بعد.'),
      const SizedBox(height: 8),
      FilledButton.icon(
        onPressed: locked || rawRows.isEmpty ? null : saveRawQuantities,
        style: FilledButton.styleFrom(backgroundColor: _green),
        icon: const Icon(Icons.save_outlined),
        label: const Text('حفظ المخزون'),
      ),
    ])),
    const SizedBox(height: 10),
    section('إضافة صنف جديد', Column(children: [
      for (final row in rawRows) Builder(builder: (_) {
        final x = row.data(); final qty = (x['quantity'] as num? ?? 0).toDouble();
        return ListTile(contentPadding: EdgeInsets.zero,
          title: Text(x['itemName'].toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('افتتاحي: ' + (x['opening'] ?? 0).toString() + ' • وارد: ' +
              (x['added'] ?? 0).toString() + ' • منصرف: ' + (x['consumed'] ?? 0).toString()),
          trailing: Text(qty.toString() + ' ' + (x['unit'] ?? 'حبة').toString(),
              style: TextStyle(color: qty <= 10 ? Colors.red : _green, fontWeight: FontWeight.bold)),
        );
      }),
      if (rawRows.isEmpty) const Text('لا توجد أصناف خام بعد.'),
    ])),
    const SizedBox(height: 10),
    section('إضافة صنف جديد', Column(children: [
      TextField(controller: itemName, enabled: !locked, decoration: const InputDecoration(labelText: 'اسم الصنف')),
      const SizedBox(height: 8), numberField(openingQty, 'الرصيد الافتتاحي'),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(value: unit, decoration: const InputDecoration(labelText: 'الوحدة'),
        items: const [
          DropdownMenuItem(value: 'حبة', child: Text('حبة')), DropdownMenuItem(value: 'كيلو', child: Text('كيلو')),
          DropdownMenuItem(value: 'لتر', child: Text('لتر')), DropdownMenuItem(value: 'كرتون', child: Text('كرتون')),
        ], onChanged: locked ? null : (v) => setState(() => unit = v ?? 'حبة')),
      const SizedBox(height: 8),
      FilledButton(onPressed: locked ? null : createRaw, style: FilledButton.styleFrom(backgroundColor: _green), child: const Text('إضافة الصنف')),
    ])),
    if (rawRows.isNotEmpty) ...[
      const SizedBox(height: 10),
      section('تسجيل وارد جديد', Column(children: [
        DropdownButtonFormField<String>(value: rawRows.any((r) => r.id == selectedRaw) ? selectedRaw : rawRows.first.id,
          items: rawRows.map((r) => DropdownMenuItem(value: r.id, child: Text(r.data()['itemName'].toString()))).toList(),
          onChanged: locked ? null : (v) => setState(() => selectedRaw = v)),
        const SizedBox(height: 8), numberField(receiptQty, 'الكمية الواردة'),
        const SizedBox(height: 8),
        FilledButton(onPressed: locked || selectedRaw == null ? null : () => receiveRaw(selectedRaw!),
            style: FilledButton.styleFrom(backgroundColor: _green), child: const Text('اعتماد الوارد')),
      ])),
    ],
  ]);

  Widget _cookingPage() {
    final matching = rawRows.where((r) => r.id == selectedRaw);
    final raw = matching.isEmpty ? null : matching.first;
    final available = (raw?.data()['quantity'] as num? ?? 0).toDouble();
    final pending = raw == null ? 0 : pendingFor(raw.id);
    final total = outputs.values.fold<double>(0, (sum, c) => sum + number(c.text)) + number(extraDishQty.text);
    return ListView(padding: const EdgeInsets.all(12), children: [
      section('سحب الخام للطبخ', Column(children: [
        DropdownButtonFormField<String>(value: rawRows.any((r) => r.id == selectedRaw) ? selectedRaw : (rawRows.isEmpty ? null : rawRows.first.id),
          items: rawRows.map((r) => DropdownMenuItem(value: r.id, child: Text(r.data()['itemName'].toString() +
              ' (' + (r.data()['quantity'] ?? 0).toString() + ' ' + (r.data()['unit'] ?? 'حبة').toString() + ')'))).toList(),
          onChanged: locked ? null : (v) => setState(() => selectedRaw = v)),
        const SizedBox(height: 8), numberField(rawTaken, 'الكمية المسحوبة من المخزون'),
        const SizedBox(height: 8),
        Text('المتاح: ' + available.toString() + ' • المعلق: ' + pending.toString() +
            ' • الإجمالي للطبخ: ' + (available + pending).toString(),
            style: const TextStyle(color: _green, fontWeight: FontWeight.bold)),
        if (pending > 0) Text('⚠️ خام معلق بالمطبخ: ' + pending.toString(),
            style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 10),
      section('المخرجات من الطبخ', Column(children: [
        for (final entry in outputs.entries) Padding(padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Expanded(child: Text(entry.key, style: const TextStyle(fontWeight: FontWeight.bold))),
            SizedBox(width: 120, child: numberField(entry.value, 'الكمية')),
          ])),
        Row(children: [
          Expanded(child: TextField(controller: extraDish, enabled: !locked, decoration: const InputDecoration(labelText: 'طبق جديد'))),
          const SizedBox(width: 8), SizedBox(width: 120, child: numberField(extraDishQty, 'الكمية')),
        ]),
        const SizedBox(height: 8),
        Text('إجمالي المخرجات: ' + total.toString(), style: const TextStyle(fontWeight: FontWeight.bold, color: _green)),
        const SizedBox(height: 8),
        FilledButton(onPressed: locked ? null : approveCooking, style: FilledButton.styleFrom(backgroundColor: _green),
            child: const Text('اعتماد الطبخ وخصم المخزون')),
      ])),
      const SizedBox(height: 10),
      section('دفعات الطبخ المعتمدة اليوم', Column(children: [
        for (final row in cookingRows) ListTile(dense: true,
          title: Text(row.data()['rawItem'].toString() + ' • ' + row.data()['totalCooked'].toString() + ' مطبوخ'),
          subtitle: Text('مسحوب: ' + row.data()['rawTaken'].toString() + ' • معلق بعد الدفعة: ' + row.data()['pendingAfter'].toString())),
        if (cookingRows.isEmpty) const Text('لم تعتمد أي دفعة اليوم.'),
      ])),
    ]);
  }

  Widget _closingPage() => ListView(padding: const EdgeInsets.all(12), children: [
    for (final row in closingRows) Builder(builder: (_) {
      final x = row.data(); final prepared = (x['prepared'] as num? ?? 0).toDouble();
      final sold = number(soldInputs[row.id]?.text); final waste = number(wasteInputs[row.id]?.text);
      final actual = number(actualInputs[row.id]?.text); final expected = prepared - sold - waste;
      final difference = expected - actual;
      return Padding(padding: const EdgeInsets.only(bottom: 10), child: section(
        x['itemName'].toString() + ' • جهزنا ' + prepared.toString(),
        Column(children: [
          Row(children: [
            Expanded(child: Column(children: [const Text('بعنا', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)), numberField(soldInputs[row.id]!, 'الكمية')])),
            const SizedBox(width: 8),
            Expanded(child: Column(children: [const Text('هدر', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)), numberField(wasteInputs[row.id]!, 'الكمية')])),
            const SizedBox(width: 8),
            Expanded(child: Column(children: [const Text('باقي فعلي', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)), numberField(actualInputs[row.id]!, 'الكمية')])),
          ]),
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: Text('المتوقع: ' + expected.toString() + ' • الفرق: ' + difference.toString(),
              style: TextStyle(color: difference == 0 ? _green : Colors.red, fontWeight: FontWeight.bold))),
          if (sold + waste > prepared || actual > prepared) const Text('خطأ: لا يجوز أن يتجاوز البيع والهدر أو الباقي الفعلي الكمية المجهزة.', style: TextStyle(color: Colors.red)),
        ]),
      ));
    }),
    if (closingRows.isEmpty) section('الجرد الختامي', const Text('اعتمد الطبخ أولاً لترحيل الأصناف إلى الجرد.')),
    FilledButton(onPressed: locked || closingRows.isEmpty ? null : saveClosing,
        style: FilledButton.styleFrom(backgroundColor: _green), child: const Text('حفظ الجرد النهائي')),
  ]);

  Widget _reportPage() {
    final groups = buildGroups();
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final group in groups.entries) section('قسم الوحدة: ' + group.key,
        SingleChildScrollView(scrollDirection: Axis.horizontal, child: DataTable(
          columns: const [
            DataColumn(label: Text('الصنف')), DataColumn(label: Text('رصيد المخزون (أول اليوم)')),
            DataColumn(label: Text('المسحوب للمطبخ')), DataColumn(label: Text('رصيد المخزون (المتبقي)')),
            DataColumn(label: Text('المطبوخ (الاستهلاك الفعلي)')), DataColumn(label: Text('الهدر')),
            DataColumn(label: Text('باقي خام في المطبخ')),
          ],
          rows: [
            for (final row in group.value) DataRow(cells: [
              DataCell(Text(row['name'].toString())),
              for (final key in ['start','pulled','remaining','cooked','waste','pending']) DataCell(Text(row[key].toString())),
            ]),
            if (group.value.length >= 2) DataRow(cells: [
              DataCell(Text('إجمالي ' + group.key, style: const TextStyle(fontWeight: FontWeight.bold))),
              for (final key in ['start','pulled','remaining','cooked','waste','pending'])
                DataCell(Text(group.value.fold<double>(0, (sum, row) => sum + (row[key] as num).toDouble()).toString(),
                    style: const TextStyle(fontWeight: FontWeight.bold))),
            ]),
          ],
        ))),
      if (buildGroups().values.expand((g) => g).any((r) => (r['pending'] as num) < 0 || (r['remaining'] as num) < 0) || closingRows.any((r) => ((r.data()['difference'] as num?)?.toDouble() ?? 0) != 0))
        section('تنبيه: فروقات الجرد', const Text('يوجد عجز أو فرق جرد. راجع الكميات قبل إرسال التقرير.', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
      section('ملخص الجرد الختامي', Column(children: [
        for (final row in closingRows) ListTile(dense: true,
          title: Text(row.data()['itemName'].toString()),
          subtitle: Text('جهزنا ' + row.data()['prepared'].toString() + ' • بعنا ' +
              (row.data()['sold'] ?? 0).toString() + ' • هدر ' + (row.data()['waste'] ?? 0).toString() +
              ' • باقي فعلي ' + (row.data()['actualRemaining'] ?? 0).toString() +
              ' • فرق ' + (row.data()['difference'] ?? 0).toString())),
      ])),
      if (locked) section('حالة التقرير', Text('تم الإرسال للمدير ' + (sentTime ?? '') + ' — التعديل مغلق.')),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton.icon(onPressed: () => Share.share(buildReportText()), icon: const Icon(Icons.chat), label: const Text('مشاركة ملخص نصي')),
        OutlinedButton.icon(onPressed: exportPdf, icon: const Icon(Icons.picture_as_pdf), label: const Text('عرض / حفظ PDF')),
        FilledButton.icon(onPressed: sharePdf, icon: const Icon(Icons.share), label: const Text('مشاركة ملف PDF')),
      ]),
      const SizedBox(height: 8),
      if (manager) FilledButton.icon(onPressed: locked ? null : sendReport,
          style: FilledButton.styleFrom(backgroundColor: _green), icon: const Icon(Icons.lock),
          label: Text(locked ? 'التقرير مقفل' : 'إرسال التقرير للمدير وقفل اليوم')),
    ]);
  }
}