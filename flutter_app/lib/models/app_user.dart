enum AppRole { cashier, kitchen, inventory, supervisor, manager }
class AppUser {
  final String uid, name, phone, restaurantId;
  final AppRole role;
  const AppUser({required this.uid, required this.name, required this.phone, required this.role, required this.restaurantId});
  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    final roleName = data['role'];
    final role = AppRole.values.where((r) => r.name == roleName);
    if (role.isEmpty) throw StateError('دور المستخدم غير صالح: $roleName');
    return AppUser(uid:uid,name:data['name'] as String? ?? '',phone:data['phone'] as String? ?? '',restaurantId:data['restaurantId'] as String? ?? '',role:role.first);
  }
}
