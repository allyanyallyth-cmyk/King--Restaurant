import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RestaurantService {
  RestaurantService(this.restaurantId);
  final String restaurantId;
  final db = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  CollectionReference<Map<String,dynamic>> col(String name) => db.collection(name);

  Stream<QuerySnapshot<Map<String,dynamic>>> menu() => col('menu').where('restaurantId', isEqualTo: restaurantId).where('active', isEqualTo: true).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> newOrders() => col('orders').where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: 'new').orderBy('createdAt').snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> readyOrders() => col('orders').where('restaurantId', isEqualTo: restaurantId).where('status', isEqualTo: 'ready').orderBy('createdAt', descending: true).snapshots();
  Stream<QuerySnapshot<Map<String,dynamic>>> inventory() => col('inventory').where('restaurantId', isEqualTo: restaurantId).snapshots();

  Future<void> placeOrder(List<Map<String,dynamic>> cart) async {
    if (cart.isEmpty) throw StateError('الطلب فارغ.');
    final orderRef = col('orders').doc();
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
      for (var i=0;i<refs.length;i++) { docs[refs[i].id] = await tx.get(refs[i]); }
      for (final entry in required.entries) {
        final snap = docs[entry.key]!;
        if (!snap.exists) throw StateError('مكوّن مخزون غير موجود: ${entry.key}');
        final data = snap.data()!;
        final current = (data['quantity'] as num? ?? 0).toInt();
        if (current < entry.value) throw StateError('المخزون غير كافٍ للصنف: ${data['itemName'] ?? entry.key}');
        tx.update(snap.reference, {'quantity': current-entry.value, 'updatedAt': FieldValue.serverTimestamp()});
      }
      tx.set(orderRef, {'orderId':orderRef.id,'restaurantId':restaurantId,'items':items,'total':total,'status':'new','cashierId':uid,'createdAt':FieldValue.serverTimestamp()});
      tx.set(cashRef, {'restaurantId':restaurantId,'type':'sale','orderId':orderRef.id,'amount':total,'cashierId':uid,'createdAt':FieldValue.serverTimestamp()});
    });
  }

  Future<void> cancelOrder(String orderId, String reason) async {
    final orderRef = col('orders').doc(orderId);
    final cancelRef = col('cancelled_orders').doc(orderId);
    await db.runTransaction((tx) async {
      final order = await tx.get(orderRef);
      if (!order.exists) throw StateError('الفاتورة غير موجودة.');
      final data = order.data()!;
      if (data['status'] == 'cancelled') throw StateError('الفاتورة ملغاة مسبقاً.');
      tx.update(orderRef, {'status':'cancelled','cancelledAt':FieldValue.serverTimestamp()});
      tx.create(cancelRef, {'orderId':orderId,'restaurantId':restaurantId,'cancelledBy':uid,'cancelledAt':FieldValue.serverTimestamp(),'reason':reason.trim(),'total':data['total']});
    });
  }

  Future<void> markReady(String orderId) => col('orders').doc(orderId).update({'status':'ready','readyAt':FieldValue.serverTimestamp()});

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
      tx.create(ref, {'restaurantId':restaurantId,'type':'shift_close','openAmount':openAmount,'closeAmount':closeAmount,'expectedAmount':expectedAmount,'shortage':expectedAmount-closeAmount,'cashierId':uid,'createdAt':FieldValue.serverTimestamp()});
    });
  }
}
