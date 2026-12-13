import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RestaurantService {
  RestaurantService(this.restaurantId);
  final String restaurantId;
  final db = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String,dynamic>> col(String name) => db.collection(name);

  Stream<QuerySnapshot<Map<String,dynamic>>> menu() => col('menu').where('restaurantId', isEqualTo: restaurantId).where('active', isEqualTo: true).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> newOrders() => col('kitchen_orders').where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: 'new').orderBy('createdAt').snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> readyOrders() => col('orders').where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: 'ready').orderBy('createdAt', descending: true).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> cashierOrders() => col('kitchen_orders').where('restaurantId', isEqualTo: restaurantId).orderBy('createdAt', descending: true).limit(30).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> inventory() => col('inventory').where('restaurantId', isEqualTo: restaurantId).snapshots();

  Future<void> placeOrder(List<Map<String,dynamic>> cart, {required String paymentMethod}) async {
    if (cart.isEmpty) throw StateError('الطلب فارغ.');
    if (!['cash','card'].contains(paymentMethod)) throw ArgumentError('طريقة الدفع غير صحيحة.');
    final orderRef = col('orders').doc();
    final kitchenRef = col('kitchen_orders').doc(orderRef.id);
    final cashRef = col('cash_drawer').doc();
    await db.runTransaction((tx) async {
      double total = 0;
      final required = <String,int>{};
      final items = <Map<String,dynamic>>[];
      for (final line in cart) {
        final qty = (line['quantity'] as num).toInt();
        total += (line['price'] as num).toDouble() * qty;
        items.add({...line});
        final recipe = Map<String,dynamic>.from(line['recipe'] ?? {});
        for (final entry in recipe.entries) {
          required[entry.key] = (required[entry.key] ?? 0) + (entry.value as num).toInt() * qty;
        }
      }
      final refs = required.keys.map((id) => col('inventory').doc(id)).toList();
      final docs = <String,DocumentSnapshot<Map<String,dynamic>>>{};
      for (final ref in refs) { docs[ref.id] = await tx.get(ref); }
      for (final entry in required.entries) {
        final snap = docs[entry.key]!;
        if (!snap.exists) throw StateError('مكوّن مخزون غير موجود: ${entry.key}');
        final data = snap.data()!;
        final current = (data['quantity'] as num? ?? 0).toInt();
        if (current < entry.value) throw StateError('المخزون غير كافٍ للصنف: ${data['itemName'] ?? entry.key}');
        tx.update(snap.reference, {'quantity': current-entry.value, 'updatedAt': FieldValue.serverTimestamp()});
      }
      final created = FieldValue.serverTimestamp();
      tx.set(orderRef, {'orderId':orderRef.id,'restaurantId':restaurantId,'items':items,'total':total,'status':'new','cashierId':uid,'paymentMethod':paymentMethod,'createdAt':created});
      // Kitchen ticket deliberately excludes all monetary fields.
      tx.set(kitchenRef, {'orderId':orderRef.id,'restaurantId':restaurantId,'cashierId':uid,'items':items.map((e)=>{'name':e['name'],'quantity':e['quantity']}).toList(),'status':'new','createdAt':created});
      tx.set(cashRef, {'restaurantId':restaurantId,'type':paymentMethod == 'cash' ? 'cash_sale' : 'card_sale','orderId':orderRef.id,'amount':total,'cashierId':uid,'paymentMethod':paymentMethod,'createdAt':created});
    });
  }

  Future<void> cancelOrder(String orderId, String reason) async {
    if (reason.trim().isEmpty) throw StateError('يرجى إدخال سبب الإلغاء.');
    final orderRef = col('orders').doc(orderId);
    final cancelRef = col('cancelled_orders').doc(orderId);
    await db.runTransaction((tx) async {
      final order = await tx.get(orderRef);
      final existingCancellation = await tx.get(cancelRef);
      if (existingCancellation.exists) throw StateError('سجل الإلغاء موجود مسبقاً.');
      if (!order.exists) throw StateError('الفاتورة غير موجودة.');
      final data = order.data()!;
      if (data['status'] == 'cancelled') throw StateError('الفاتورة ملغاة مسبقاً.');
      tx.update(orderRef, {'status':'cancelled','cancelledAt':FieldValue.serverTimestamp()});
      tx.set(cancelRef, {'orderId':orderId,'restaurantId':restaurantId,'cancelledBy':uid,'cancelledAt':FieldValue.serverTimestamp(),'reason':reason.trim(),'total':data['total']});
      final reversalRef = col('cash_drawer').doc('cancel_$orderId');
      final paymentMethod = data['paymentMethod'] == 'card' ? 'card' : 'cash';
      tx.set(reversalRef, {'restaurantId':restaurantId,'type':paymentMethod == 'cash' ? 'cash_reversal' : 'card_reversal','orderId':orderId,'amount':-((data['total'] as num?)?.toDouble() ?? 0),'cashierId':data['cashierId'],'createdBy':uid,'createdAt':FieldValue.serverTimestamp()});
      tx.update(col('kitchen_orders').doc(orderId), {'status':'cancelled'});
    });
  }

  Future<void> markReady(String orderId) async {
    await db.runTransaction((tx) async {
      tx.update(col('kitchen_orders').doc(orderId), {'status':'ready','readyAt':FieldValue.serverTimestamp()});
      
    });
  }

  Future<void> receiveStock(String itemId, int quantity) async {
    if (quantity <= 0) throw ArgumentError('الكمية يجب أن تكون أكبر من صفر.');
    final ref = col('inventory').doc(itemId);
    await db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) throw StateError('الصنف غير موجود.');
      tx.update(ref, {'quantity':FieldValue.increment(quantity),'updatedAt':FieldValue.serverTimestamp()});
      final log = col('inventory_movements').doc();
      tx.set(log, {'restaurantId':restaurantId,'itemId':itemId,'quantity':quantity,'type':'receipt','createdBy':uid,'createdAt':FieldValue.serverTimestamp()});
    });
  }

  Future<void> closeDrawer(double openAmount, double closeAmount, double expectedAmount) async {
    final ref = col('cash_drawer').doc();
    await db.runTransaction((tx) async {
      tx.set(ref, {'restaurantId':restaurantId,'type':'shift_close','openAmount':openAmount,'closeAmount':closeAmount,'expectedAmount':expectedAmount,'shortage':expectedAmount-closeAmount,'cashierId':uid,'createdAt':FieldValue.serverTimestamp()});
    });
  }
}
