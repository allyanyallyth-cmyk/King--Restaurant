import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService._();
  static final instance = AuthService._();
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  Stream<User?> get authState => _auth.authStateChanges();

  String _emailForLogin(String value) {
    final login = value.trim().toLowerCase();
    if (login.contains('@')) return login;
    if (!RegExp(r'^[a-z0-9._-]{3,24}$').hasMatch(login)) {
      throw const FormatException('اسم المستخدم من 3 إلى 24 حرفاً إنجليزياً أو رقماً.');
    }
    return '$login@users.kingrestaurant.app';
  }

  Future<AppUser> loadProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists || doc.data() == null) throw StateError('حساب المستخدم غير مسجل في users.');
    final profile = AppUser.fromMap(uid, doc.data()!);
    if (profile.restaurantId.isEmpty) throw StateError('حساب المستخدم غير مرتبط بمطعم.');
    return profile;
  }

  Future<void> signIn(String usernameOrEmail, String password, AppRole selectedRole) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: _emailForLogin(usernameOrEmail), password: password,
    );
    try {
      final profile = await loadProfile(credential.user!.uid);
      if (profile.role != selectedRole) {
        await _auth.signOut();
        throw StateError('نوع الحساب لا يطابق الصلاحية المسجلة. اختر القسم الصحيح.');
      }
    } catch (_) {
      if (_auth.currentUser != null) await _auth.signOut();
      rethrow;
    }
  }

  Future<void> signOut() => _auth.signOut();
}
