import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';

class AuthService {
  AuthService._();
  static final instance = AuthService._();
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;
  Stream<User?> get authState => _auth.authStateChanges();

  Future<AppUser> loadProfile(String uid) async {
    final doc = await _db.collection('users').doc(uid).get();
    if (!doc.exists || doc.data() == null) throw StateError('حساب المستخدم غير مسجل في users.');
    final profile = AppUser.fromMap(uid, doc.data()!);
    if (profile.restaurantId.isEmpty) throw StateError('حساب المستخدم غير مرتبط بمطعم.');
    return profile;
  }

  Future<void> signIn(String email, String password) async {
    await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
  }
  Future<void> signOut() => _auth.signOut();
}
