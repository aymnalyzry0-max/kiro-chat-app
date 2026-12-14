import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/message_model.dart';

class ChatService {
  ChatService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  String buildChatId(String uidA, String uidB) {
    final List<String> pair = [uidA, uidB]..sort();
    return '${pair[0]}_${pair[1]}';
  }

  Stream<List<ChatMessage>> watchMessages(String uidA, String uidB) {
    final String chatId = buildChatId(uidA, uidB);
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('sentAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(ChatMessage.fromDoc).toList());
  }

  Future<void> sendMessage({
    required String senderId,
    required String receiverId,
    required String text,
  }) async {
    final String cleanText = text.trim();
    if (cleanText.isEmpty) return;

    final String chatId = buildChatId(senderId, receiverId);
    final DocumentReference> chatDocRef =
        _firestore.collection('chats').doc(chatId);
    final CollectionReference> messagesRef =
        chatDocRef.collection('messages');

    await chatDocRef.set({
      'participants': [senderId, receiverId],
      'lastMessage': cleanText,
      'lastSenderId': senderId,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await messagesRef.add({
      'senderId': senderId,
      'text': cleanText,
      'sentAt': FieldValue.serverTimestamp(),
    });
  }
}
