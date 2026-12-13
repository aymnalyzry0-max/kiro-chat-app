import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../widgets/message_bubble.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String peerName;

  const ChatScreen({super.key, required this.chatId, required this.peerName});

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
  String? _replyToId;
  String? _replyToText;
  String? _editingId;

  Future<void> _sendTextMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    if (_editingId != null) {
      // تعديل رسالة
      await _firestore.collection('chats').doc(widget.chatId).collection('messages').doc(_editingId).update({'text': text});
      setState(() { _editingId = null; });
    } else {
      // إرسال رسالة جديدة
      await _firestore.collection('chats').doc(widget.chatId).collection('messages').add({
        'type': 'text',
        'text': text,
        'senderId': _auth.currentUser?.uid ?? 'unknown',
        'timestamp': FieldValue.serverTimestamp(),
        'repliedTo': _replyToId,
        'repliedText': _replyToText,
        'isStarred': false,
      });
    }

    _textController.clear();
    setState(() { _replyToId = null; _replyToText = null; });
    _scrollToBottom();
  }

  Future<void> _sendImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (image == null) return;

    setState(() => _isUploading = true);
    try {
      final ref = FirebaseStorage.instance.ref().child('chats/${widget.chatId}/${DateTime.now().millisecondsSinceEpoch}.jpg');
      await ref.putFile(File(image.path));
      final imageUrl = await ref.getDownloadURL();

      await _firestore.collection('chats').doc(widget.chatId).collection('messages').add({
        'type': 'image',
        'text': '',
        'imageUrl': imageUrl,
        'senderId': _auth.currentUser?.uid ?? 'unknown',
        'timestamp': FieldValue.serverTimestamp(),
        'repliedTo': _replyToId,
        'repliedText': _replyToText,
        'isStarred': false,
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('فشل: $e')));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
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
              Text(widget.peerName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const Text('متصل الآن', style: TextStyle(fontSize: 12, color: Color(0xFFE5B94C))),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_isUploading) const LinearProgressIndicator(color: Color(0xFFE5B94C)),
            
            // شريط الرد (يظهر عند الرد على رسالة)
            if (_replyToText != null)
              Container(
                padding: const EdgeInsets.all(8),
                color: const Color(0xFF1E2230),
                child: Row(
                  children: [
                    const Icon(Icons.reply_rounded, color: Color(0xFFE5B94C)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('الرد على: $_replyToText', style: const TextStyle(color: Colors.white70), maxLines: 1, overflow: TextOverflow.ellipsis)),
                    IconButton(icon: const Icon(Icons.close, color: Colors.white54), onPressed: () => setState(() { _replyToText = null; _replyToId = null; })),
                  ],
                ),
              ),

            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _firestore.collection('chats').doc(widget.chatId).collection('messages').snapshots(),
                builder: (context, snapshot) {
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('لا توجد رسائل بعد.', style: TextStyle(color: Colors.white54)));
                  }

                  final messages = snapshot.data!.docs.toList()
                    ..sort((a, b) {
                      final aTime = (a.data() as Map)['timestamp'] as Timestamp?;
                      final bTime = (b.data() as Map)['timestamp'] as Timestamp?;
                      if (aTime == null && bTime == null) return 0;
                      if (aTime == null) return 1;
                      if (bTime == null) return -1;
                      return aTime.compareTo(bTime);
                    });

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final doc = messages[index];
                      final msgData = doc.data() as Map<String, dynamic>;
                      final isMe = msgData['senderId'] == currentUserId;
                      final type = msgData['type'] ?? 'text';
                      
                      String time = '';
                      if (msgData['timestamp'] != null) {
                        final date = (msgData['timestamp'] as Timestamp).toDate();
                        time = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                      }

                      return MessageBubble(
                        data: msgData,
                        isMe: isMe,
                        time: time,
                        type: type,
                        isStarred: msgData['isStarred'] ?? false,
                        // ربط التفاعلات
                        onReact: (emoji) async {
                          await _firestore.collection('chats').doc(widget.chatId).collection('messages').doc(doc.id).update({'reaction': emoji});
                        },
                        // ربط الرد
                        onReply: () {
                          setState(() {
                            _replyToId = doc.id;
                            _replyToText = msgData['text'];
                          });
                        },
                        // ربط التعديل
                        onEdit: () {
                          setState(() {
                            _editingId = doc.id;
                            _textController.text = msgData['text'];
                          });
                        },
                        // ربط التحويل (في هذا المثال سنقوم فقط بنسخه للرد)
                        onForward: () {
                          setState(() {
                            _textController.text = msgData['text'] ?? '';
                          });
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ الرسالة للتحويل، اختر محادثة أخرى')));
                        },
                        // ربط النجمة
                        onStar: () async {
                          await _firestore.collection('chats').doc(widget.chatId).collection('messages').doc(doc.id).update({'isStarred': !(msgData['isStarred'] ?? false)});
                        },
                      );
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

  Widget _buildInputBar() {
    return SafeArea(
      child: Container(
        color: const Color(0xFF121215),
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
        child: Row(
          children: [
            IconButton(onPressed: _isUploading ? null : _sendImage, icon: const Icon(Icons.attach_file_rounded, color: Color(0xFFE5B94C))),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(color: const Color(0xFF1A1A1F), borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.white12)),
                child: TextField(
                  controller: _textController,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: TextInputType.multiline,
                  textInputAction: TextInputAction.newline,
                  maxLines: null,
                  minLines: 1,
                  decoration: InputDecoration(
                    hintText: _editingId != null ? 'تعديل الرسالة...' : 'اكتب رسالة...',
                    hintStyle: const TextStyle(color: Colors.white54),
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
                icon: Icon(_editingId != null ? Icons.check_rounded : Icons.send_rounded, color: const Color(0xFF141417), size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
