enum AppRole { cashier, kitchen, inventory, supervisor, manager }
class AppUser {
  final String uid, name, phone, restaurantId;
  final AppRole role;
  const AppUser({required this.uid, required this.name, required this.phone, required this.role, required this.restaurantId});
  factory AppUser.fromMap(String uid, Map<String, dynamic> data) => AppUser(
    uid: uid, name: data['name'] as String? ?? '', phone: data['phone'] as String? ?? '',
    restaurantId: data['restaurantId'] as String? ?? '',
    role: AppRole.values.firstWhere((r) => r.name == data['role'], orElse: () => AppRole.cashier),
  );
}
