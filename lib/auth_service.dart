import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'main.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.role,
  });

  final String uid;
  final String email;
  final String name;
  final Role role;

  static Role parseRole(String? raw) => switch (raw?.trim().toLowerCase()) {
        'manager' => Role.manager,
        'guard' => Role.guard,
        _ => Role.requester,
      };
}

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<UserProfile> loadProfile(User user) async {
    final doc = await _firestore.collection('users').doc(user.uid).get();
    final data = doc.data() ?? const <String, dynamic>{};
    return UserProfile(
      uid: user.uid,
      email: (data['email'] as String?)?.trim().isNotEmpty == true
          ? (data['email'] as String).trim()
          : (user.email ?? ''),
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : (user.email ?? 'Pengguna'),
      role: UserProfile.parseRole(data['role'] as String?),
    );
  }

  Future<UserProfile> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('Data akun tidak ditemukan setelah login.');
    }
    return loadProfile(user);
  }

  Future<UserProfile> registerRequester({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim();
    final cred = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw StateError('Gagal membuat akun baru.');
    }
    await _firestore.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'email': cleanEmail,
      'name': cleanName,
      'role': 'requester',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return UserProfile(
      uid: user.uid,
      email: cleanEmail,
      name: cleanName,
      role: Role.requester,
    );
  }

  Future<void> signOut() => _auth.signOut();
}