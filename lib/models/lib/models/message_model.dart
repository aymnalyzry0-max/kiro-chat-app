import 'package:cloud_firestore/cloud_firestore.dart';

class ChatMessage {
  final String id;
  final String senderId;
  final String text;
  final DateTime? sentAt;

  const ChatMessage({
    required this.id,
    required this.senderId,
    required this.text,
    this.sentAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'senderId': senderId,
      'text': text,
      'sentAt': FieldValue.serverTimestamp(),
    };
  }

  factory ChatMessage.fromDoc(DocumentSnapshot> doc) {
    final data = doc.data() ?? <String, dynamic>{};
    final Timestamp? ts = data['sentAt'] as Timestamp?;
    return ChatMessage(
      id: doc.id,
      senderId: (data['senderId'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      sentAt: ts?.toDate(),
    );
  }
}
