import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isSending = false;
  bool _showScrollUp = false;
  bool _showScrollDown = false;

  String? _userBgUrl;
  String _userBgPreset = 'obsidian_gold';

  Map<String, dynamic>? _replyingTo;
  final Map<String, GlobalKey> _messageKeys = {};

  static const Color _bgDark = Color(0xFF0A0B0F);
  static const Color _surfaceDark = Color(0xFF141720);
  static const Color _surfaceElevated = Color(0xFF1C202C);
  static const Color _borderGold = Color(0xFF4A3B18);
  static const Color _goldPrimary = Color(0xFFE5B84B);
  static const Color _goldLight = Color(0xFFFFE28A);
  static const Color _textSecondary = Color(0xFF9CA5B4);

  String get _currentUid =>
      FirebaseAuth.instance.currentUser?.uid ?? 'guest_user';

  String get _currentSenderName {
    final display = FirebaseAuth.instance.currentUser?.displayName?.trim();
    if (display != null && display.isNotEmpty) return display;
    return 'مستخدم كيرو';
  }

  DocumentReference> get _chatDocRef =>
      FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

  CollectionReference> get _messagesRef =>
      _chatDocRef.collection('messages');

  CollectionReference> get _storiesRef =>
      _chatDocRef.collection('stories');

  @override
  void initState() {
    super.initState();
    _loadUserBackgroundPreferences();
    _markIncomingMessagesAsRead();
    _scrollController.addListener(_onScrollChanged);
  }

  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final showUp = pos.pixels > 240;
    final showDown = (pos.maxScrollExtent - pos.pixels) > 220;
    if (showUp != _showScrollUp || showDown != _showScrollDown) {
      setState(() {
        _showScrollUp = showUp;
        _showScrollDown = showDown;
      });
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 180,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _jumpToMessage(String messageId) {
    final key = _messageKeys[messageId];
    final ctx = key?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeInOutCubic,
        alignment: 0.3,
      );
    }
  }

  Future<void> _markIncomingMessagesAsRead() async {
    try {
      final snap = await _messagesRef.get();
      final batch = FirebaseFirestore.instance.batch();
      bool hasUpdates = false;
      for (final doc in snap.docs) {
        final d = doc.data();
        if ((d['senderId'] ?? '').toString() != _currentUid &&
            d['read'] != true) {
          batch.update(doc.reference, {
            'delivered': true,
            'read': true,
            'readAt': FieldValue.serverTimestamp(),
          });
          hasUpdates = true;
        }
      }
      if (hasUpdates) {
        await batch.commit();
      }
    } catch (_) {}
  }

  String _formatMessageTime(dynamic timestamp) {
    if (timestamp is Timestamp) {
      final dt = timestamp.toDate().toLocal();
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _loadUserBackgroundPreferences() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final snap =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final data = snap.data();
      if (data != null && mounted) {
        setState(() {
          final bgUrl = (data['chatBackgroundUrl'] ?? '').toString().trim();
          _userBgUrl = bgUrl.isNotEmpty ? bgUrl : null;
          final preset = (data['chatBackgroundPreset'] ?? '').toString().trim();
          if (preset.isNotEmpty) {
            _userBgPreset = preset;
          }
        });
      }
    } catch (_) {}
  }

  Future<void> _saveUserBackground({
    required String preset,
    String? customUrl,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final cleanedUrl = (customUrl ?? '').trim();
    setState(() {
      _userBgPreset = preset;
      _userBgUrl = cleanedUrl.isNotEmpty ? cleanedUrl : null;
    });

    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'chatBackgroundPreset': preset,
      'chatBackgroundUrl': cleanedUrl,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  String _normalizeKiroCode(String input) {
    final cleaned = input.trim().toUpperCase();
    if (cleaned.isEmpty) return '';
    final codePart = cleaned.replaceFirst(RegExp(r'^#?KR-?'), '');
    if (codePart.isEmpty) return cleaned;
    return '#KR-$codePart';
  }

  Map<String, dynamic> _buildReplyPayload() {
    final r = _replyingTo;
    if (r == null) {
      return {
        'replyToId': '',
        'replyToText': '',
        'replyToSender': '',
        'replyToType': '',
        'replyToMediaUrl': '',
      };
    }
    return {
      'replyToId': (r['id'] ?? '').toString(),
      'replyToText': (r['text'] ?? '').toString(),
      'replyToSender': (r['senderName'] ?? 'مستخدم كيرو').toString(),
      'replyToType': (r['type'] ?? 'text').toString(),
      'replyToMediaUrl': (r['mediaUrl'] ?? '').toString(),
    };
  }

  Future<void> _sendTextMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    final replyPayload = _buildReplyPayload();
    _messageController.clear();
    setState(() => _replyingTo = null);

    try {
      final now = FieldValue.serverTimestamp();
      await _messagesRef.add({
        'text': text,
        'type': 'text',
        'mediaUrl': '',
        'mediaCaption': '',
        'senderId': _currentUid,
        'senderName': _currentSenderName,
        'delivered': true,
        'read': false,
        'createdAt': now,
        ...replyPayload,
      });

      await _chatDocRef.set({
        'title': widget.peerName,
        'lastMessage': text,
        'lastMessageType': 'text',
        'lastSenderId': _currentUid,
        'updatedAt': now,
      }, SetOptions(merge: true));

      _scrollToBottom();
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _openSendMediaDialog() async {
    final urlController = TextEditingController();
    final captionController = TextEditingController();
    String mediaType = 'image';
    bool isUploading = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _goldPrimary.withOpacity(0.5)),
            ),
            title: const Row(
              children: [
                Icon(Icons.perm_media_rounded, color: _goldLight),
                SizedBox(width: 8),
                Text(
                  'مشاركة صورة أو وسيلة',
                  style:
                      TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SegmentedButton<String>(
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return _goldPrimary;
                        }
                        return _bgDark;
                      }),
                      foregroundColor: WidgetStateProperty.resolveWith((states) {
                        if (states.contains(WidgetState.selected)) {
                          return _bgDark;
                        }
                        return Colors.white;
                      }),
                    ),
                    segments: const [
                      ButtonSegment(
                        value: 'image',
                        label: Text('صورة'),
                        icon: Icon(Icons.image_rounded, size: 18),
                      ),
                      ButtonSegment(
                        value: 'media',
                        label: Text('وسيلة/رابط'),
                        icon: Icon(Icons.link_rounded, size: 18),
                      ),
                    ],
                    selected: {mediaType},
                    onSelectionChanged: (val) {
                      setDialogState(() => mediaType = val.first);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: urlController,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: mediaType == 'image'
                          ? 'رابط الصورة (URL)'
                          : 'رابط الوسيلة أو الملف (URL)',
                      labelStyle: const TextStyle(color: _goldLight),
                      hintText: 'https://...',
                      hintStyle: const TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _bgDark,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: _goldPrimary.withOpacity(0.35)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: captionController,
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                    decoration: InputDecoration(
                      labelText: 'تعليق أو وصف (اختياري)',
                      labelStyle: const TextStyle(color: _goldLight),
                      hintText: 'اكتب تعليقاً مع الوسيلة...',
                      hintStyle: const TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _bgDark,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: _goldPrimary.withOpacity(0.35)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء',
                    style: TextStyle(color: _textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _goldPrimary,
                  foregroundColor: _bgDark,
                ),
                onPressed: isUploading
                    ? null
                    : () async {
                        final url = urlController.text.trim();
                        final caption = captionController.text.trim();
                        if (url.isEmpty) return;

                        setDialogState(() => isUploading = true);
                        try {
                          final now = FieldValue.serverTimestamp();
                          final previewText = caption.isNotEmpty
                              ? caption
                              : (mediaType == 'image'
                                  ? '📷 صورة مشاركة'
                                  : '📎 وسيلة مشاركة');
                          final replyPayload = _buildReplyPayload();

                          await _messagesRef.add({
                            'text': previewText,
                            'type': mediaType,
                            'mediaUrl': url,
                            'mediaCaption': caption,
                            'senderId': _currentUid,
                            'senderName': _currentSenderName,
                            'delivered': true,
                            'read': false,
                            'createdAt': now,
                            ...replyPayload,
                          });

                          await _chatDocRef.set({
                            'title': widget.peerName,
                            'lastMessage': previewText,
                            'lastMessageType': mediaType,
                            'lastSenderId': _currentUid,
                            'updatedAt': now,
                          }, SetOptions(merge: true));

                          if (mounted) setState(() => _replyingTo = null);
                          _scrollToBottom();
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          setDialogState(() => isUploading = false);
                        }
                      },
                child: isUploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Text('إرسال الوسيلة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteMessage({
    required String messageId,
    required bool canDelete,
  }) async {
    if (!canDelete) return;

    await _messagesRef.doc(messageId).delete();
    if (_replyingTo?['id'] == messageId) {
      setState(() => _replyingTo = null);
    }

    final remainingSnap =
        await _messagesRef.orderBy('createdAt', descending: true).limit(1).get();

    if (remainingSnap.docs.isEmpty) {
      await _chatDocRef.set({
        'lastMessage': '',
        'lastMessageType': 'text',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      final latest = remainingSnap.docs.first.data();
      await _chatDocRef.set({
        'lastMessage': (latest['text'] ?? '').toString(),
        'lastMessageType': (latest['type'] ?? 'text').toString(),
        'lastSenderId': (latest['senderId'] ?? '').toString(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: _surfaceElevated,
          content: Text(
            'تم حذف الرسالة وتحديث آخر رسالة تلقائياً',
            style: TextStyle(color: _goldLight),
          ),
        ),
      );
    }
  }

  Future<void> _openAddGroupStoryDialog() async {
    final textController = TextEditingController();
    final imageController = TextEditingController();
    bool isPosting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _goldPrimary.withOpacity(0.55)),
            ),
            title: const Text(
              'نشر هستوري في المجموعة',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: textController,
                    maxLines: 3,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'نص الهستوري',
                      labelStyle: const TextStyle(color: _goldLight),
                      hintText: 'اكتب حالة أو إعلان أو مشاركة للمجموعة...',
                      hintStyle: const TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _bgDark,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: _goldPrimary.withOpacity(0.35)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: imageController,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'رابط صورة للهستوري (اختياري)',
                      labelStyle: const TextStyle(color: _goldLight),
                      hintText: 'https://...',
                      hintStyle: const TextStyle(color: _textSecondary),
                      filled: true,
                      fillColor: _bgDark,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: _goldPrimary.withOpacity(0.35)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء',
                    style: TextStyle(color: _textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _goldPrimary,
                  foregroundColor: _bgDark,
                ),
                onPressed: isPosting
                    ? null
                    : () async {
                        final text = textController.text.trim();
                        final img = imageController.text.trim();
                        if (text.isEmpty && img.isEmpty) return;

                        setDialogState(() => isPosting = true);
                        try {
                          await _storiesRef.add({
                            'text': text,
                            'imageUrl': img,
                            'authorId': _currentUid,
                            'authorName': _currentSenderName,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          setDialogState(() => isPosting = false);
                        }
                      },
                child: isPosting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Text('نشر الهستوري'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openStoryViewer({
    required String storyId,
    required Map<String, dynamic> storyData,
    required bool canManageStories,
  }) {
    final authorName = (storyData['authorName'] ?? 'عضو').toString();
    final authorId = (storyData['authorId'] ?? '').toString();
    final text = (storyData['text'] ?? '').toString();
    final imageUrl = (storyData['imageUrl'] ?? '').toString().trim();
    final canDelete = canManageStories || authorId == _currentUid;

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: _surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: _goldPrimary.withOpacity(0.6)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 16,
                          backgroundColor: _bgDark,
                          child: Icon(Icons.auto_awesome_rounded,
                              color: _goldLight, size: 16),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          authorName,
                          style: const TextStyle(
                            color: _goldLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                    if (canDelete)
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: Colors.redAccent),
                        onPressed: () async {
                          await _storiesRef.doc(storyId).delete();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (imageUrl.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      imageUrl,
                      height: 210,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 120,
                        alignment: Alignment.center,
                        color: _bgDark,
                        child: const Text(
                          'تعذر تحميل صورة الهستوري',
                          style: TextStyle(color: _textSecondary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (text.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _bgDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _borderGold),
                    ),
                    child: Text(
                      text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _goldPrimary,
                    foregroundColor: _bgDark,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إغلاق'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openUserBackgroundSheet() {
    final customUrlController = TextEditingController(text: _userBgUrl ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Widget presetTile({
            required String id,
            required String title,
            required List<Color> gradientColors,
          }) {
            final selected = _userBgPreset == id &&
                (customUrlController.text.trim().isEmpty);
            return GestureDetector(
              onTap: () async {
                customUrlController.clear();
                setSheetState(() {});
                await _saveUserBackground(preset: id, customUrl: '');
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: gradientColors),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? _goldLight : Colors.white12,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_circle_rounded, color: _goldLight),
                  ],
                ),
              ),
            );
          }

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 22,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'تخصيص خلفية المستخدم للدردشة',
                      style: TextStyle(
                        color: _goldLight,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    presetTile(
                      id: 'obsidian_gold',
                      title: 'الأسود الملكي والذهبي',
                      gradientColors: const [
                        Color(0xFF0A0B0F),
                        Color(0xFF1D170A),
                      ],
                    ),
                    presetTile(
                      id: 'royal_navy',
                      title: 'الكحلي الفاخر العميق',
                      gradientColors: const [
                        Color(0xFF090E1A),
                        Color(0xFF162238),
                      ],
                    ),
                    presetTile(
                      id: 'crimson_velvet',
                      title: 'العنابي المخملي الداكن',
                      gradientColors: const [
                        Color(0xFF14070B),
                        Color(0xFF2B1018),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: customUrlController,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'رابط خلفية مخصصة (صورة URL)',
                        labelStyle: const TextStyle(color: _goldLight),
                        hintText: 'https://...',
                        hintStyle: const TextStyle(color: _textSecondary),
                        filled: true,
                        fillColor: _bgDark,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide:
                              BorderSide(color: _goldPrimary.withOpacity(0.4)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _goldPrimary,
                        foregroundColor: _bgDark,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        await _saveUserBackground(
                          preset: 'custom_url',
                          customUrl: customUrlController.text.trim(),
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: const Text(
                        'حفظ خلفية المستخدم',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  void _openGroupManagementSheet(Map<String, dynamic> chatData) {
    final ownerId = (chatData['ownerId'] ?? '').toString();
    final List<String> admins = List<String>.from(chatData['admins'] ?? []);
    final List<String> participants =
        List<String>.from(chatData['participants'] ?? []);

    final newMemberCodeController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StreamBuilder<DocumentSnapshot>>(
        stream: _chatDocRef.snapshots(),
        builder: (ctx, snap) {
          final live = snap.data?.data() ?? chatData;
          final liveOwner = (live['ownerId'] ?? ownerId).toString();
          final liveAdmins =
              List<String>.from(live['admins'] ?? admins).toSet().toList();
          final liveMembers =
              List<String>.from(live['participants'] ?? participants)
                  .toSet()
                  .toList();
          final canManage =
              _currentUid == liveOwner || liveAdmins.contains(_currentUid);

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                16,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.75,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'إدارة المجموعة (${liveMembers.length})',
                          style: const TextStyle(
                            color: _goldLight,
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: _bgDark,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderGold),
                          ),
                          child: Text(
                            canManage ? 'صلاحية إدارة' : 'عضو',
                            style: const TextStyle(
                              color: _goldPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (canManage) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: newMemberCodeController,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13),
                              decoration: InputDecoration(
                                hintText: 'أدخل K.ID أو UID لإضافة عضو',
                                hintStyle: const TextStyle(
                                    color: _textSecondary, fontSize: 12.5),
                                filled: true,
                                fillColor: _bgDark,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide(
                                      color: _goldPrimary.withOpacity(0.4)),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _goldPrimary,
                              foregroundColor: _bgDark,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 13),
                            ),
                            onPressed: () async {
                              final raw = newMemberCodeController.text.trim();
                              if (raw.isEmpty) return;

                              String targetUid = raw;
                              final normalized = _normalizeKiroCode(raw);
                              final found = await FirebaseFirestore.instance
                                  .collection('users')
                                  .where('kiroId', isEqualTo: normalized)
                                  .limit(1)
                                  .get();
                              if (found.docs.isNotEmpty) {
                                targetUid = found.docs.first.id;
                              }

                              await _chatDocRef.update({
                                'participants':
                                    FieldValue.arrayUnion([targetUid]),
                              });
                              newMemberCodeController.clear();
                            },
                            child: const Text('إضافة',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: liveMembers.length,
                        itemBuilder: (_, idx) {
                          final memberId = liveMembers[idx];
                          final isOwner = memberId == liveOwner;
                          final isAdmin = liveAdmins.contains(memberId);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: _bgDark,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isOwner || isAdmin
                                    ? _goldPrimary.withOpacity(0.45)
                                    : Colors.white10,
                              ),
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: _surfaceElevated,
                                  child: Icon(
                                    isOwner
                                        ? Icons.workspace_premium_rounded
                                        : isAdmin
                                            ? Icons.shield_rounded
                                            : Icons.person_rounded,
                                    color: _goldLight,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        memberId == _currentUid
                                            ? 'أنت ($memberId)'
                                            : memberId,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        isOwner
                                            ? 'مالك المجموعة'
                                            : isAdmin
                                                ? 'مشرف'
                                                : 'عضو',
                                        style: TextStyle(
                                          color: isOwner || isAdmin
                                              ? _goldPrimary
                                              : _textSecondary,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (canManage && !isOwner) ...[
                                  IconButton(
                                    tooltip: isAdmin
                                        ? 'إزالة الإشراف'
                                        : 'تعيين مشرف',
                                    icon: Icon(
                                      isAdmin
                                          ? Icons.remove_moderator_outlined
                                          : Icons.add_moderator_outlined,
                                      color: _goldLight,
                                      size: 20,
                                    ),
                                    onPressed: () async {
                                      await _chatDocRef.update({
                                        'admins': isAdmin
                                            ? FieldValue.arrayRemove([memberId])
                                            : FieldValue.arrayUnion([memberId]),
                                      });
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'إزالة من المجموعة',
                                    icon: const Icon(
                                      Icons.person_remove_alt_1_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
                                    onPressed: () async {
                                      await _chatDocRef.update({
                                        'participants': FieldValue.arrayRemove(
                                            [memberId]),
                                        'admins':
                                            FieldValue.arrayRemove([memberId]),
                                      });
                                    },
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  BoxDecoration _buildChatBackgroundDecoration() {
    if (_userBgUrl != null && _userBgUrl!.isNotEmpty) {
      return BoxDecoration(
        color: _bgDark,
        image: DecorationImage(
          image: NetworkImage(_userBgUrl!),
          fit: BoxFit.cover,
          colorFilter: ColorFilter.mode(
            Colors.black.withOpacity(0.68),
            BlendMode.darken,
          ),
        ),
      );
    }

    switch (_userBgPreset) {
      case 'royal_navy':
        return const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF090E1A), Color(0xFF131D31), Color(0xFF090E1A)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        );
      case 'crimson_velvet':
        return const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF14070B), Color(0xFF260E16), Color(0xFF12060A)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        );
      case 'obsidian_gold':
      default:
        return const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0A0B0F), Color(0xFF16120A), Color(0xFF0A0B0F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        );
    }
  }

  Widget _buildGroupStoriesBar({required bool canManageStories}) {
    return StreamBuilder<QuerySnapshot>>(
      stream: _storiesRef.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        return Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: _surfaceDark.withOpacity(0.92),
            border: Border(
              bottom: BorderSide(color: _goldPrimary.withOpacity(0.25)),
            ),
          ),
          child: Row(
            children: [
              GestureDetector(
                onTap: _openAddGroupStoryDialog,
                child: Container(
                  width: 62,
                  decoration: BoxDecoration(
                    color: _bgDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _goldPrimary.withOpacity(0.6)),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_circle_rounded,
                          color: _goldLight, size: 22),
                      SizedBox(height: 2),
                      Text(
                        'هستوري',
                        style: TextStyle(
                          color: _goldLight,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: docs.isEmpty
                    ? const Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          'لا يوجد هستوري للمجموعة حالياً — أضف أول حالة الآن.',
                          style: TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: docs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, index) {
                          final doc = docs[index];
                          final d = doc.data();
                          final author = (d['authorName'] ?? 'عضو').toString();
                          final text = (d['text'] ?? 'حالة').toString();

                          return GestureDetector(
                            onTap: () => _openStoryViewer(
                              storyId: doc.id,
                              storyData: d,
                              canManageStories: canManageStories,
                            ),
                            child: Container(
                              width: 125,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    _surfaceElevated,
                                    const Color(0xFF231C0E),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: _goldPrimary.withOpacity(0.55),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: _goldLight,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    text,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMessageBubble({
    required String messageId,
    required Map<String, dynamic> data,
    required bool canModerateGroup,
  }) {
    final msgKey = _messageKeys.putIfAbsent(messageId, () => GlobalKey());
    final senderId = (data['senderId'] ?? '').toString();
    final senderName = (data['senderName'] ?? 'مستخدم كيرو').toString();
    final text = (data['text'] ?? '').toString();
    final type = (data['type'] ?? 'text').toString();
    final mediaUrl = (data['mediaUrl'] ?? '').toString().trim();
    final timeStr = _formatMessageTime(data['createdAt']);
    final isDelivered = data['delivered'] == true;
    final isRead = data['read'] == true;

    final replyId = (data['replyToId'] ?? '').toString();
    final replyText = (data['replyToText'] ?? '').toString();
    final replySender = (data['replyToSender'] ?? '').toString();
    final hasReply = replyText.isNotEmpty || replySender.isNotEmpty;

    final isMe = senderId == _currentUid;
    final canDelete = isMe || canModerateGroup;

    return Align(
      key: msgKey,
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: () {
          showModalBottomSheet(
            context: context,
            backgroundColor: _surfaceDark,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            builder: (ctx) => Directionality(
              textDirection: TextDirection.rtl,
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      leading:
                          const Icon(Icons.reply_rounded, color: _goldLight),
                      title: const Text('رد على هذه الرسالة / الوسيلة',
                          style: TextStyle(color: Colors.white)),
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() {
                          _replyingTo = {
                            'id': messageId,
                            'text': text,
                            'senderName': senderName,
                            'type': type,
                            'mediaUrl': mediaUrl,
                          };
                        });
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.copy_rounded, color: _goldLight),
                      title: const Text('نسخ نص الرسالة',
                          style: TextStyle(color: Colors.white)),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: text));
                        Navigator.pop(ctx);
                      },
                    ),
                    if (canDelete)
                      ListTile(
                        leading: const Icon(Icons.delete_forever_rounded,
                            color: Colors.redAccent),
                        title: const Text('حذف الرسالة',
                            style: TextStyle(color: Colors.redAccent)),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _deleteMessage(
                            messageId: messageId,
                            canDelete: canDelete,
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          );
        },
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            gradient: isMe
                ? const LinearGradient(
                    colors: [Color(0xFFE5B84B), Color(0xFFC8962E)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  )
                : null,
            color: isMe ? null : _surfaceDark.withOpacity(0.94),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMe ? 18 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 18),
            ),
            border: Border.all(
              color: isMe ? _goldLight : _goldPrimary.withOpacity(0.3),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    senderName,
                    style: const TextStyle(
                      color: _goldLight,
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              if (hasReply)
                GestureDetector(
                  onTap:
                      replyId.isNotEmpty ? () => _jumpToMessage(replyId) : null,
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isMe ? _bgDark.withOpacity(0.22) : _bgDark,
                      borderRadius: BorderRadius.circular(10),
                      border: Border(
                        right: BorderSide(
                          color: isMe ? _bgDark : _goldLight,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          replySender.isNotEmpty ? replySender : 'رسالة سابقة',
                          style: TextStyle(
                            color: isMe ? _bgDark : _goldLight,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          replyText,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isMe
                                ? _bgDark.withOpacity(0.88)
                                : _textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (type == 'image' && mediaUrl.isNotEmpty) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    mediaUrl,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: 195,
                    errorBuilder: (_, __, ___) => Container(
                      padding: const EdgeInsets.all(10),
                      color: _bgDark,
                      child: Text(
                        'رابط صورة: $mediaUrl',
                        style: const TextStyle(
                          color: _textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ] else if (type == 'media' && mediaUrl.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: isMe ? _bgDark.withOpacity(0.2) : _bgDark,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.attachment_rounded,
                        size: 18,
                        color: isMe ? _bgDark : _goldLight,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          mediaUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: isMe ? _bgDark : _goldLight,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (text.isNotEmpty)
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    color: isMe ? _bgDark : Colors.white,
                    fontWeight: isMe ? FontWeight.w600 : FontWeight.normal,
                  ),
                ),
              const SizedBox(height: 5),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    timeStr,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isMe ? _bgDark.withOpacity(0.78) : _textSecondary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    Icon(
                      isRead
                          ? Icons.done_all_rounded
                          : (isDelivered
                              ? Icons.done_all_rounded
                              : Icons.done_rounded),
                      size: 15,
                      color: isRead ? const Color(0xFF0A0B0F) : Colors.black54,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReplyPreviewBar() {
    final r = _replyingTo;
    if (r == null) return const SizedBox.shrink();

    final sender = (r['senderName'] ?? 'مستخدم كيرو').toString();
    final preview = (r['text'] ?? '').toString();
    final type = (r['type'] ?? 'text').toString();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _surfaceElevated,
        border: Border(
          top: BorderSide(color: _goldPrimary.withOpacity(0.35)),
          right: const BorderSide(color: _goldLight, width: 3.5),
        ),
      ),
      child: Row(
        children: [
          Icon(
            type == 'image' ? Icons.image_rounded : Icons.reply_rounded,
            color: _goldLight,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'الرد على $sender',
                  style: const TextStyle(
                    color: _goldLight,
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  preview,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon:
                const Icon(Icons.close_rounded, color: _textSecondary, size: 18),
            onPressed: () => setState(() => _replyingTo = null),
          ),
        ],
      ),
    );
  }

  Widget _buildScrollNavigationButtons() {
    if (!_showScrollUp && !_showScrollDown) return const SizedBox.shrink();

    return Positioned(
      left: 14,
      bottom: 14,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_showScrollUp)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FloatingActionButton.small(
                heroTag: 'scroll_up_btn',
                backgroundColor: _surfaceElevated,
                foregroundColor: _goldLight,
                shape: CircleBorder(
                  side: BorderSide(color: _goldPrimary.withOpacity(0.6)),
                ),
                onPressed: _scrollToTop,
                child: const Icon(Icons.keyboard_arrow_up_rounded, size: 22),
              ),
            ),
          if (_showScrollDown)
            FloatingActionButton.small(
              heroTag: 'scroll_down_btn',
              backgroundColor: _goldPrimary,
              foregroundColor: _bgDark,
              onPressed: _scrollToBottom,
              child: const Icon(Icons.keyboard_arrow_down_rounded, size: 22),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollChanged);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>>(
      stream: _chatDocRef.snapshots(),
      builder: (context, chatSnap) {
        final chatData = chatSnap.data?.data() ?? {};
        final bool isGroup = chatData['isGroup'] == true ||
            widget.peerIdLabel.contains('مجموعة');
        final String ownerId = (chatData['ownerId'] ?? '').toString();
        final List<String> admins =
            List<String>.from(chatData['admins'] ?? []);
        final bool canManageGroup =
            _currentUid == ownerId || admins.contains(_currentUid);

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: _bgDark,
            appBar: AppBar(
              backgroundColor: _surfaceDark,
              elevation: 0,
              iconTheme: const IconThemeData(color: _goldLight),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (chatData['title'] ?? widget.peerName).toString(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    isGroup
                        ? 'مجموعة كيرو • ${List.from(chatData['participants'] ?? []).length} عضو'
                        : widget.peerIdLabel,
                    style: const TextStyle(
                      color: _goldPrimary,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'خلفية المستخدم',
                  icon: const Icon(Icons.wallpaper_rounded, color: _goldLight),
                  onPressed: _openUserBackgroundSheet,
                ),
                if (isGroup)
                  IconButton(
                    tooltip: 'إدارة المجموعة والمشرفين',
                    icon: const Icon(Icons.admin_panel_settings_rounded,
                        color: _goldLight),
                    onPressed: () => _openGroupManagementSheet(chatData),
                  ),
              ],
            ),
            body: Container(
              decoration: _buildChatBackgroundDecoration(),
              child: Column(
                children: [
                  if (isGroup)
                    _buildGroupStoriesBar(canManageStories: canManageGroup),
                  Expanded(
                    child: Stack(
                      children: [
                        StreamBuilder<QuerySnapshot>(
                          stream: _messagesRef
                              .orderBy('createdAt', descending: false)
                              .snapshots(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                !snapshot.hasData) {
                              return const Center(
                                child: CircularProgressIndicator(
                                    color: _goldPrimary),
                              );
                            }

                            final docs = snapshot.data?.docs ?? [];
                            if (docs.isEmpty) {
                              return Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: _surfaceDark.withOpacity(0.88),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(color: _borderGold),
                                  ),
                                  child: const Text(
                                    'ابدأ المحادثة الآن أو شارك صورة أو وسيلة.',
                                    style: TextStyle(
                                        color: _textSecondary, fontSize: 13),
                                  ),
                                ),
                              );
                            }

                            return ListView.builder(
                              controller: _scrollController,
                              padding:
                                  const EdgeInsets.fromLTRB(14, 14, 14, 24),
                              itemCount: docs.length,
                              itemBuilder: (_, index) {
                                final doc = docs[index];
                                return _buildMessageBubble(
                                  messageId: doc.id,
                                  data: doc.data(),
                                  canModerateGroup: canManageGroup,
                                );
                              },
                            );
                          },
                        ),
                        _buildScrollNavigationButtons(),
                      ],
                    ),
                  ),
                  _buildReplyPreviewBar(),
                  _buildComposerBar(),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildComposerBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
      decoration: BoxDecoration(
        color: _surfaceDark.withOpacity(0.96),
        border: Border(
          top: BorderSide(color: _goldPrimary.withOpacity(0.3)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            IconButton(
              tooltip: 'إرسال صورة أو وسيلة',
              icon: const Icon(Icons.add_photo_alternate_rounded,
                  color: _goldLight),
              onPressed: _openSendMediaDialog,
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: _bgDark,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: _goldPrimary.withOpacity(0.4)),
                ),
                child: TextField(
                  controller: _messageController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendTextMessage(),
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                  decoration: const InputDecoration(
                    hintText: 'اكتب رسالتك الفاخرة...',
                    hintStyle: TextStyle(color: _textSecondary, fontSize: 13.5),
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: _isSending ? null : _sendTextMessage,
              child: Container(
                width: 46,
                height: 46,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [_goldLight, _goldPrimary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: _isSending
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Icon(Icons.send_rounded, color: _bgDark, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
