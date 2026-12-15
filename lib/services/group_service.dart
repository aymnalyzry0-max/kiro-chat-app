import 'package:cloud_firestore/cloud_firestore.dart';

class GroupService {
  static final _firestore = FirebaseFirestore.instance;

  static String normalizeKiroCode(String input) {
    final cleaned = input.trim().toUpperCase();
    if (cleaned.isEmpty) return '';
    final digits = cleaned.replaceFirst(RegExp(r'^#?KR-?'), '');
    return digits.isEmpty ? cleaned : '#KR-$digits';
  }

  static Stream<DocumentSnapshot> roomStream(String chatId) =>
      _firestore.collection('chats').doc(chatId).snapshots();

  static Future<void> rename(String chatId, String newTitle) async {
    await _firestore.collection('chats').doc(chatId).update({'title': newTitle});
  }

  static Future<String?> findUserByKiroCode(String code) async {
    final formatted = normalizeKiroCode(code);
    final q = await _firestore
        .collection('users')
        .where('kiroId', isEqualTo: formatted)
        .limit(1)
        .get();
    return q.docs.isEmpty ? null : q.docs.first.id;
  }

  static Future<void> addMember(String chatId, String uid) async {
    await _firestore.collection('chats').doc(chatId).update({
      'participants': FieldValue.arrayUnion([uid]),
    });
  }

  static Future<void> removeMember(String chatId, String uid) async {
    await _firestore.collection('chats').doc(chatId).update({
      'participants': FieldValue.arrayRemove([uid]),
      'admins': FieldValue.arrayRemove([uid]),
    });
  }

  static Future<void> promote(String chatId, String uid) async {
    await _firestore.collection('chats').doc(chatId).update({
      'admins': FieldValue.arrayUnion([uid]),
    });
  }

  static Future<void> demote(String chatId, String uid) async {
    await _firestore.collection('chats').doc(chatId).update({
      'admins': FieldValue.arrayRemove([uid]),
    });
  }

  static Future<void> leave(
    String chatId, {
    required String myUid,
    required List<String> participants,
    required String? ownerId,
  }) async {
    final remaining = participants.where((e) => e != myUid).toList();
    if (remaining.isEmpty) {
      await _firestore.collection('chats').doc(chatId).delete();
      return;
    }

    final update = <String, dynamic>{
      'participants': FieldValue.arrayRemove([myUid]),
      'admins': FieldValue.arrayRemove([myUid]),
    };
    if (ownerId == myUid) update['ownerId'] = remaining.first;

    await _firestore.collection('chats').doc(chatId).update(update);
  }

  static Future<String> getUserName(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    return (doc.data()?['name'] ?? 'مستخدم').toString();
  }

  static bool isAdmin(Map<String, dynamic> data, String? uid) {
    if (uid == null) return false;
    if (data['ownerId'] == uid) return true;
    final admins = List<String>.from(data['admins'] ?? []);
    return admins.contains(uid);
  }
}
