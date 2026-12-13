import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String peerName;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.peerName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final ImagePicker _picker = ImagePicker();

  bool _isUploading = false;

  // إرسال رسالة نصية
  Future<void> _sendTextMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();

    await _firestore
        .collection('chats')
        .doc(widget.chatId)
        .collection('messages')
        .add({
      'type': 'text',
      'text': text,
      'senderId': _auth.currentUser?.uid ?? 'unknown',
      'timestamp': FieldValue.serverTimestamp(),
    });

    _scrollToBottom();
  }

  // إرسال صورة
  Future<void> _sendImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );

    if (image == null) return;

    setState(() => _isUploading = true);

    try {
      final file = File(image.path);
      final ref = FirebaseStorage.instance
          .ref()
          .child('chats/${widget.chatId}/${DateTime.now().millisecondsSinceEpoch}.jpg');

      await ref.putFile(file);
      final imageUrl = await ref.getDownloadURL();

      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'type': 'image',
        'text': '',
        'imageUrl': imageUrl,
        'senderId': _auth.currentUser?.uid ?? 'unknown',
        'timestamp': FieldValue.serverTimestamp(),
      });

      _scrollToBottom();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('فشل رفع الصورة: $e')),
      );
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUserId = _auth.currentUser?.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E10),
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.peerName,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Text('متصل الآن',
                  style: TextStyle(fontSize: 12, color: Color(0xFFE5B94C))),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_isUploading)
              const LinearProgressIndicator(color: Color(0xFFE5B94C)),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore
                    .collection('chats')
                    .doc(widget.chatId)
                    .collection('messages')
                    .snapshots(), // التحديث هنا: بدون ترتيب معقد لمنع التعليق
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: Color(0xFFE5B94C)));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(
                      child: Text('لا توجد رسائل بعد.',
                          style: TextStyle(color: Colors.white54)),
                    );
                  }

                  // ترتيب الرسائل يدوياً بالكود لضمان عدم التعليق
                  final messages = snapshot.data!.docs.toList()
                    ..sort((a, b) {
                      final aTime = (a.data() as Map)['timestamp'] as Timestamp?;
                      final bTime = (b.data() as Map)['timestamp'] as Timestamp?;
                      if (aTime == null && bTime == null) return 0;
                      if (aTime == null) return 1;
                      if (bTime == null) return -1;
                      return aTime.compareTo(bTime);
                    });

                  // النزول لأسفل الشاشة عند وصول رسالة جديدة
                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final msgData = messages[index].data() as Map<String, dynamic>;
                      final isMe = msgData['senderId'] == currentUserId;
                      final type = msgData['type'] ?? 'text';
                      
                      String time = '';
                      if (msgData['timestamp'] != null) {
                        final date = (msgData['timestamp'] as Timestamp).toDate();
                        time = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                      }

                      return _buildMessageBubble(msgData, isMe, time, type);
                    },
                  );
                },
              ),
            ),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> data, bool isMe, String time, String type) {
    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        decoration: BoxDecoration(
          color: isMe ? const Color(0xFF1E2230) : const Color(0xFF17181E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isMe ? const Color(0xFFE5B94C).withValues(alpha: 0.45) : Colors.white12,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (type == 'image' && data['imageUrl'] != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  data['imageUrl'],
                  width: 200,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox(
                      width: 200, height: 150,
                      child: Center(child: CircularProgressIndicator(color: Color(0xFFE5B94C))),
                    );
                  },
                ),
              ),
            if (type == 'text')
              Text(data['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 15)),
            const SizedBox(height: 4),
            Text(
              '\u2066$time\u2069',
              textDirection: TextDirection.ltr,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return SafeArea(
      child: Container(
        color: const Color(0xFF121215),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
        child: Row(
          children: [
            IconButton(
              onPressed: _isUploading ? null : _sendImage,
              icon: const Icon(Icons.attach_file_rounded, color: Color(0xFFE5B94C)),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1A1A1F),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white12),
                ),
                child: TextField(
                  controller: _textController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLines: null,
                  minLines: 1,
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالة...',
                    hintStyle: TextStyle(color: Colors.white54),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            CircleAvatar(
              radius: 22,
              backgroundColor: const Color(0xFFE5B94C),
              child: IconButton(
                onPressed: _sendTextMessage,
                icon: const Icon(Icons.send_rounded, color: Color(0xFF141417), size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
