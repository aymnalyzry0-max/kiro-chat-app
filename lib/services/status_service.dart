import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'storage_service.dart';

class StatusService {
  static final _firestore = FirebaseFirestore.instance;

  static Future<bool> postStory({
    required File imageFile,
    String caption = '',
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final url = await StorageService.uploadStory(imageFile);
    if (url == null) return false;

    await _firestore.collection('status').add({
      'userId': user.uid,
      'userName': user.displayName ?? 'مستخدم كيرو',
      'imageUrl': url,
      'caption': caption,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(
        DateTime.now().add(const Duration(hours: 24)),
      ),
      'viewers': [],
    });

    return true;
  }

  static Stream<QuerySnapshot> getFriendsStories(List<String> friendUids) {
    if (friendUids.isEmpty) return const Stream.empty();
    return _firestore
        .collection('status')
        .where('userId', whereIn: friendUids.take(30).toList())
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .orderBy('expiresAt', descending: true)
        .snapshots();
  }

  static Stream<QuerySnapshot> getMyStories() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const Stream.empty();
    return _firestore
        .collection('status')
        .where('userId', isEqualTo: uid)
        .where('expiresAt', isGreaterThan: Timestamp.now())
        .orderBy('expiresAt', descending: true)
        .snapshots();
  }

  static Future<void> markViewed(String statusId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await _firestore.collection('status').doc(statusId).update({
      'viewers': FieldValue.arrayUnion([uid]),
    });
  }

  static Future<void> deleteStory(String statusId) async {
    await _firestore.collection('status').doc(statusId).delete();
  }
}
