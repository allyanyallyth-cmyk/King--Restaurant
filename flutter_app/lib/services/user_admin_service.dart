import 'package:cloud_functions/cloud_functions.dart';
import '../models/app_user.dart';

class UserAdminService {
  UserAdminService._();
  static final instance = UserAdminService._();
  final FirebaseFunctions _functions = FirebaseFunctions.instanceFor(region: 'us-central1');

  Future<void> createUser({
    required String username, required String name, required String phone,
    required String password, required AppRole role,
  }) async {
    if (role == AppRole.manager) throw ArgumentError('الدور غير متاح للإنشاء من شاشة الإدارة.');
    await _functions.httpsCallable('createStaffUser').call({
      'username': username.trim().toLowerCase(), 'name': name.trim(),
      'phone': phone.trim(), 'password': password, 'role': role.name,
    });
  }

  Future<void> setPassword({required String uid, required String password}) async {
    await _functions.httpsCallable('setStaffPassword').call({'uid': uid, 'password': password});
  }
}
