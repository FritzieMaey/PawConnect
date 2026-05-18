import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart' as app_user;

DateTime _parseDateTime(dynamic value) {
  if (value is Timestamp) return value.toDate();
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return DateTime.now();
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String password,
  }) async {
    try {
      if (name.isEmpty || email.isEmpty || password.isEmpty) {
        return {'success': false, 'message': 'All fields are required'};
      }
      if (password.length < 8) {
        return {'success': false, 'message': 'Password must be at least 8 characters'};
      }

      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = app_user.User(
        id: cred.user!.uid,
        email: email,
        name: name,
        createdAt: DateTime.now(),
      );

      try {
        await _firestore.collection('users').doc(cred.user!.uid).set(user.toMap());
      } catch (_) {
        await cred.user!.delete();
        rethrow;
      }

      return {'success': true, 'message': 'Account created successfully', 'user': user};
    } on FirebaseAuthException catch (e) {
      String msg = 'Registration failed';
      if (e.code == 'email-already-in-use') { msg = 'Email already registered'; }
      else if (e.code == 'weak-password') { msg = 'Password is too weak'; }
      else if (e.code == 'invalid-email') { msg = 'Invalid email'; }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': 'Registration failed: $e'};
    }
  }

  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      if (email.isEmpty || password.isEmpty) {
        return {'success': false, 'message': 'Email and password required'};
      }

      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final doc = await _firestore.collection('users').doc(cred.user!.uid).get();
      final userData = doc.data();
      final user = app_user.User(
        id: cred.user!.uid,
        email: email,
        name: userData?['name'] ?? '',
        phone: userData?['phone'],
        address: userData?['address'],
        createdAt: userData?['createdAt'] != null
            ? _parseDateTime(userData!['createdAt']!)
            : DateTime.now(),
      );

      return {'success': true, 'message': 'Login successful', 'user': user};
    } on FirebaseAuthException catch (e) {
      String msg = 'Login failed';
      if (e.code == 'user-not-found') { msg = 'No account found with this email'; }
      else if (e.code == 'wrong-password') { msg = 'Invalid email or password'; }
      else if (e.code == 'invalid-credential') { msg = 'Invalid email or password'; }
      else if (e.code == 'invalid-email') { msg = 'Invalid email'; }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': 'Login failed: $e'};
    }
  }

  Future<app_user.User?> getUserData(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (!doc.exists) return null;
      final data = doc.data()!;
      return app_user.User(
        id: doc.id,
        email: data['email'] ?? '',
        name: data['name'] ?? '',
        phone: data['phone'],
        address: data['address'],
        createdAt: data['createdAt'] != null
            ? _parseDateTime(data['createdAt']!)
            : DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<app_user.User?> getCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    return getUserData(user.uid);
  }

  Future<Map<String, dynamic>> updateUser({
    required String userId,
    required String name,
    String? phone,
    String? address,
  }) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'name': name,
        'phone': phone,
        'address': address,
        'updatedAt': DateTime.now(),
      });
      return {'success': true, 'message': 'Profile updated successfully'};
    } catch (e) {
      return {'success': false, 'message': 'Update failed: $e'};
    }
  }

  Future<Map<String, dynamic>> deleteAccount(String userId) async {
    try {
      await _auth.currentUser?.delete();
      await _firestore.collection('users').doc(userId).delete();
      return {'success': true, 'message': 'Account deleted successfully'};
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return {'success': false, 'message': 'Please log out and log back in before deleting your account'};
      }
      return {'success': false, 'message': 'Delete failed: ${e.message}'};
    } catch (e) {
      return {'success': false, 'message': 'Delete failed: $e'};
    }
  }

  Future<void> logout() async {
    await _auth.signOut();
  }

  Future<bool> isLoggedIn() async {
    return _auth.currentUser != null;
  }

  Future<Map<String, dynamic>?> getUserDataByEmail(String email) async {
    try {
      final query = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      if (query.docs.isEmpty) return null;
      return query.docs.first.data();
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      return {'success': true, 'message': 'Password reset email sent. Check your inbox.'};
    } on FirebaseAuthException catch (e) {
      String msg = 'Reset failed';
      if (e.code == 'user-not-found') { msg = 'No account found with this email'; }
      else if (e.code == 'invalid-email') { msg = 'Invalid email'; }
      return {'success': false, 'message': msg};
    } catch (e) {
      return {'success': false, 'message': 'Reset failed: $e'};
    }
  }
}
