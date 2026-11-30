import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthService {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;
  final Random _random = Random.secure();

  User? get currentUser => _auth.currentUser;

  String _generateTenDigitCode() {
    final buffer = StringBuffer('K-');
    for (int i = 0; i < 10; i++) {
      buffer.write(_random.nextInt(10));
    }
    return buffer.toString();
  }

  Future<KiroUser> signUpAnonymouslyWithName(String rawName) async {
    final cleanName = rawName.trim();
    if (cleanName.isEmpty) {
      throw Exception('يرجى إدخال الاسم أولاً.');
    }

    final UserCredential credential = await _auth.signInAnonymously();
    final String uid = credential.user!.uid;

    final DocumentReference> userDocRef =
        _firestore.collection('users').doc(uid);
    final DocumentSnapshot> existingDoc =
        await userDocRef.get();
    if (existingDoc.exists && existingDoc.data() != null) {
      return KiroUser.fromMap(existingDoc.data()!, fallbackUid: uid);
    }

    for (int attempt = 0; attempt < 15; attempt++) {
      final String candidateCode = _generateTenDigitCode();
      final DocumentReference> codeDocRef =
          _firestore.collection('kiro_codes').doc(candidateCode);

      try {
        final KiroUser? createdUser =
            await _firestore.runTransaction<KiroUser?>((tx) async {
          final DocumentSnapshot> codeSnap =
              await tx.get(codeDocRef);
          if (codeSnap.exists) {
            return null;
          }

          final KiroUser user = KiroUser(
            uid: uid,
            name: cleanName,
            kiroCode: candidateCode,
          );

          tx.set(codeDocRef, {
            'uid': uid,
            'kiroCode': candidateCode,
            'createdAt': FieldValue.serverTimestamp(),
          });

          tx.set(userDocRef, {
            ...user.toMap(),
            'createdAt': FieldValue.serverTimestamp(),
          });

          return user;
        });

        if (createdUser != null) {
          return createdUser;
        }
      } catch (_) {}
    }

    throw Exception('تعذّر توليد رقم كيرو فريد حالياً، حاول مرة أخرى.');
  }

  Future<KiroUser?> getCurrentUserProfile() async {
    final User? user = _auth.currentUser;
    if (user == null) return null;

    final DocumentSnapshot> snap =
        await _firestore.collection('users').doc(user.uid).get();
    if (!snap.exists || snap.data() == null) return null;

    return KiroUser.fromMap(snap.data()!, fallbackUid: user.uid);
  }

  Stream<KiroUser?> watchCurrentUserProfile() {
    final User? user = _auth.currentUser;
    if (user == null) return Stream.value(null);

    return _firestore
        .collection('users')
        .doc(user.uid)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return KiroUser.fromMap(snap.data()!, fallbackUid: user.uid);
    });
  }

  Future<void> updateUserName(String rawName) async {
    final User? user = _auth.currentUser;
    final String cleanName = rawName.trim();
    if (user == null) throw Exception('المستخدم غير مسجّل الدخول.');
    if (cleanName.isEmpty) throw Exception('الاسم لا يمكن أن يكون فارغاً.');

    await _firestore.collection('users').doc(user.uid).update({
      'name': cleanName,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<KiroUser?> findUserByExactCode(String rawCode) async {
    final String cleanCode = rawCode.trim().toUpperCase();
    if (cleanCode.isEmpty) return null;

    final QuerySnapshot> query = await _firestore
        .collection('users')
        .where('kiroCode', isEqualTo: cleanCode)
        .limit(1)
        .get();

    if (query.docs.isEmpty) return null;
    final QueryDocumentSnapshot> doc = query.docs.first;
    return KiroUser.fromMap(doc.data(), fallbackUid: doc.id);
  }

  Future<void> addFriend(KiroUser friend) async {
    final User? me = _auth.currentUser;
    if (me == null) throw Exception('المستخدم غير مسجّل الدخول.');
    if (friend.uid == me.uid) {
      throw Exception('لا يمكنك إضافة رقمك الشخصي كصديق.');
    }

    await _firestore
        .collection('users')
        .doc(me.uid)
        .collection('friends')
        .doc(friend.uid)
        .set({
      'uid': friend.uid,
      'name': friend.name,
      'kiroCode': friend.kiroCode,
      'addedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Stream<List<KiroUser>> watchFriends() {
    final User? me = _auth.currentUser;
    if (me == null) return Stream.value(const []);

    return _firestore
        .collection('users')
        .doc(me.uid)
        .collection('friends')
        .orderBy('addedAt', descending: true)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => KiroUser.fromMap(d.data(), fallbackUid: d.id))
          .toList();
    });
  }
}
