import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../widgets/message_bubble.dart';
import '../services/storage_service.dart';
import 'chat_wallpaper_screen.dart';
import 'group_info_screen.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String peerName;
  final String peerIdLabel;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.peerName,
    required this.peerIdLabel,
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
  String? _replyToId;
  String? _replyToText;
  String? _editingId;

  Color _backgroundColor = const Color(0xFF0E0E10);
  String? _backgroundImage;

  @override
  void initState() {
    super.initState();
    _loadBackground();
    _initReadStatus();
  }

  // ✅ عند فتح المحادثة: صفّر عداد الرسائل غير المقروءة
  Future<void> _initReadStatus() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _firestore.collection('chats').doc(widget.chatId).set({
      'unread_$uid': 0,
    }, SetOptions(merge: true));
  }

  // ✅ استخرج uid الطرف الآخر من chatId
  String _peerUid() {
    final myUid = _auth.currentUser?.uid ?? '';
    final parts = widget.chatId.split('_');
    for (final p in parts) {
      if (p != myUid) return p;
    }
    return '';
  }

  Future<void> _loadBackground() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt('wallpaper_${widget.chatId}') ?? 0;
    final imgPath = prefs.getString('wallpaper_img_${widget.chatId}');

    final colors = [
      const Color(0xFF0E0E10),
      const Color(0xFF1E2A38),
      const Color(0xFF1E2A24),
      const Color(0xFF2A1E2A),
    ];

    if (mounted) {
      setState(() {
        _backgroundColor = colors[index == -1 ? 0 : index];
        _backgroundImage = imgPath;
      });
    }
  }

  Future<void> _sendTextMessage() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    if (_editingId != null) {
      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .doc(_editingId)
          .update({'text': text});
      setState(() => _editingId = null);
    } else {
      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'type': 'text',
        'text': text,
        'senderId': _auth.currentUser?.uid ?? 'unknown',
        'timestamp': FieldValue.serverTimestamp(),
        'repliedTo': _replyToId,
        'repliedText': _replyToText,
        'isStarred': false,
      });

      final peerUid = _peerUid();
      await _firestore.collection('chats').doc(widget.chatId).update({
        'lastMessage': text,
        'updatedAt': FieldValue.serverTimestamp(),
        if (peerUid.isNotEmpty) 'unread_$peerUid': FieldValue.increment(1),
      });
    }

    _textController.clear();
    setState(() {
      _replyToId = null;
      _replyToText = null;
    });
    _scrollToBottom();
  }

  Future<void> _sendImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (image == null) return;

    setState(() => _isUploading = true);
    try {
      final file = File(image.path);
      final url = await StorageService.uploadImage(file);
      if (url == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('فشل رفع الصورة: تحقق من إعدادات Supabase أو الاتصال')),
          );
        }
        return;
      }

      await _firestore
          .collection('chats')
          .doc(widget.chatId)
          .collection('messages')
          .add({
        'type': 'image',
        'text': '',
        'imageUrl': url,
        'senderId': _auth.currentUser?.uid ?? 'unknown',
        'timestamp': FieldValue.serverTimestamp(),
        'repliedTo': _replyToId,
        'repliedText': _replyToText,
        'isStarred': false,
      });

      final peerUid = _peerUid();
      await _firestore.collection('chats').doc(widget.chatId).update({
        'lastMessage': '📷 صورة',
        'updatedAt': FieldValue.serverTimestamp(),
        if (peerUid.isNotEmpty) 'unread_$peerUid': FieldValue.increment(1),
      });

      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل إرسال الصورة: $e')),
        );
      }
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
        backgroundColor: _backgroundColor,
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.peerName,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                widget.peerIdLabel,
                style: const TextStyle(fontSize: 12, color: Color(0xFFE5B84B)),
              ),
            ],
          ),
          actions: [
            StreamBuilder<DocumentSnapshot>(
              stream: _firestore.collection('chats').doc(widget.chatId).snapshots(),
              builder: (context, snap) {
                final isGroup = (snap.data?.data() as Map?)?['isGroup'] == true;
                if (!isGroup) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.group_rounded, color: Color(0xFFE5B84B)),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => GroupInfoScreen(chatId: widget.chatId),
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.wallpaper_rounded, color: Color(0xFFE5B84B)),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatWallpaperScreen(chatId: widget.chatId),
                  ),
                );
                _loadBackground();
              },
            ),
          ],
        ),
        body: Container(
          decoration: _backgroundImage != null
              ? BoxDecoration(
                  image: DecorationImage(
                    image: FileImage(File(_backgroundImage!)),
                    fit: BoxFit.cover,
                    opacity: 0.4,
                  ),
                )
              : null,
          child: Column(
            children: [
              if (_isUploading)
                const LinearProgressIndicator(color: Color(0xFFE5B84B)),
              if (_replyToText != null)
                Container(
                  padding: const EdgeInsets.all(8),
                  color: const Color(0xFF1E2230),
                  child: Row(
                    children: [
                      const Icon(Icons.reply_rounded, color: Color(0xFFE5B84B)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'الرد على: $_replyToText',
                          style: const TextStyle(color: Colors.white70),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white54),
                        onPressed: () => setState(() {
                          _replyToText = null;
                          _replyToId = null;
                        }),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: _firestore
                      .collection('chats')
                      .doc(widget.chatId)
                      .collection('messages')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(
                        child: Text('لا توجد رسائل بعد.',
                            style: TextStyle(color: Colors.white54)),
                      );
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

                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _scrollToBottom());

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
                          time =
                              '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
                        }

                        return MessageBubble(
                          data: msgData,
                          isMe: isMe,
                          time: time,
                          type: type,
                          isStarred: msgData['isStarred'] ?? false,
                          onReact: (emoji) async {
                            await _firestore
                                .collection('chats')
                                .doc(widget.chatId)
                                .collection('messages')
                                .doc(doc.id)
                                .update({'reaction': emoji});
                          },
                          onReply: () {
                            setState(() {
                              _replyToId = doc.id;
                              _replyToText = msgData['text'];
                            });
                          },
                          onEdit: () {
                            setState(() {
                              _editingId = doc.id;
                              _textController.text = msgData['text'];
                            });
                          },
                          onForward: () {
                            setState(() {
                              _textController.text = msgData['text'] ?? '';
                            });
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم النسخ للتحويل')),
                            );
                          },
                          onStar: () async {
                            await _firestore
                                .collection('chats')
                                .doc(widget.chatId)
                                .collection('messages')
                                .doc(doc.id)
                                .update({
                              'isStarred': !(msgData['isStarred'] ?? false),
                            });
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
              icon: const Icon(Icons.attach_file_rounded, color: Color(0xFFE5B84B)),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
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
              backgroundColor: const Color(0xFFE5B84B),
              child: IconButton(
                onPressed: _sendTextMessage,
                icon: Icon(
                  _editingId != null ? Icons.check_rounded : Icons.send_rounded,
                  color: const Color(0xFF141417),
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
