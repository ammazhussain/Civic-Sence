import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';
import '../models/user.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  AppUser? _currentUser;
  bool _isLoading = false;

  AppUser? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _auth.currentUser != null;
  String? get uid => _auth.currentUser?.uid;

  AuthService() {
    _auth.authStateChanges().listen((user) {
      if (user != null) {
        _loadUserData(user.uid);
      } else {
        _currentUser = null;
        notifyListeners();
      }
    });
  }

  Future<void> _loadUserData(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists) {
      _currentUser = AppUser.fromFirestore(doc);
      notifyListeners();
    }
  }

  Future<Map<String, dynamic>?> _getAdminConfig(String email) async {
    final snap = await _firestore
        .collection('admins')
        .where('email', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();
    if (snap.docs.isNotEmpty) return snap.docs.first.data();
    return null;
  }

  Future<void> signUp({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      await cred.user!.sendEmailVerification();
      final user = AppUser(
        uid: cred.user!.uid,
        name: name,
        email: email,
        role: role,
        createdAt: DateTime.now(),
      );
      await _firestore.collection('users').doc(cred.user!.uid).set(user.toFirestore());
      await _auth.signOut();
      _currentUser = null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    _isLoading = true;
    notifyListeners();
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      if (!cred.user!.emailVerified) {
        await _auth.signOut();
        throw Exception('email-not-verified');
      }
      await _loadUserData(cred.user!.uid);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> resendVerificationEmail({required String email, required String password}) async {
    final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
    if (!cred.user!.emailVerified) {
      await cred.user!.sendEmailVerification();
    }
    await _auth.signOut();
  }

  Future<void> signInAsAdmin({required String email, required String password}) async {
    _isLoading = true;
    notifyListeners();
    try {
      final adminConfig = await _getAdminConfig(email);
      if (adminConfig == null) throw Exception('This email is not authorized as an admin.');

      final isSuperAdmin = (adminConfig['role'] == 'superadmin') || (adminConfig['ucId'] == 'superadmin');
      final role = isSuperAdmin ? UserRole.superadmin : UserRole.admin;

      final cred = await _auth.signInWithEmailAndPassword(email: email, password: password);
      final userDoc = await _firestore.collection('users').doc(cred.user!.uid).get();
      if (!userDoc.exists) {
        final user = AppUser(
          uid: cred.user!.uid,
          name: adminConfig['name'] ?? (isSuperAdmin ? 'Super Admin' : 'Admin'),
          email: email,
          role: role,
          ucId: isSuperAdmin ? '' : (adminConfig['ucId'] ?? ''),
          ucName: isSuperAdmin ? '' : (adminConfig['ucName'] ?? ''),
          createdAt: DateTime.now(),
        );
        await _firestore.collection('users').doc(cred.user!.uid).set(user.toFirestore());
        _currentUser = user;
      } else {
        // Make sure role is up to date if admin config changed
        final existing = AppUser.fromFirestore(userDoc);
        if (existing.role != role) {
          await _firestore.collection('users').doc(cred.user!.uid).update({'role': role.name});
          _currentUser = AppUser(
            uid: existing.uid,
            name: existing.name,
            email: existing.email,
            role: role,
            photoUrl: existing.photoUrl,
            ucId: existing.ucId,
            ucName: existing.ucName,
            createdAt: existing.createdAt,
          );
        } else {
          _currentUser = existing;
        }
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle({required UserRole role}) async {
    _isLoading = true;
    notifyListeners();
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return;
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final cred = await _auth.signInWithCredential(credential);
      final doc = await _firestore.collection('users').doc(cred.user!.uid).get();
      if (!doc.exists) {
        final user = AppUser(
          uid: cred.user!.uid,
          name: cred.user!.displayName ?? '',
          email: cred.user!.email ?? '',
          role: role,
          photoUrl: cred.user!.photoURL,
          createdAt: DateTime.now(),
        );
        await _firestore.collection('users').doc(cred.user!.uid).set(user.toFirestore());
        _currentUser = user;
      } else {
        _currentUser = AppUser.fromFirestore(doc);
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> updateName(String name) async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore.collection('users').doc(uid).update({'name': name});
      await _loadUserData(uid);
    }
  }

  Future<void> updatePhotoUrl(String? photoBase64) async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore.collection('users').doc(uid).update({'photoUrl': photoBase64});
      await _loadUserData(uid);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    await _googleSignIn.signOut();
    _currentUser = null;
    notifyListeners();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> deleteAccount() async {
    final uid = _auth.currentUser?.uid;
    if (uid != null) {
      await _firestore.collection('users').doc(uid).delete();
      await _auth.currentUser?.delete();
      _currentUser = null;
      notifyListeners();
    }
  }
}
