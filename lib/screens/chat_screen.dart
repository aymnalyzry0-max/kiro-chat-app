import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// =====================================================================
// هذا الامتداد يجعل الدالة withValues تعمل على الإصدارات القديمة (مثل 3.24)
// =====================================================================
extension ColorWithValuesExt on Color {
  Color withValues({double? alpha, double? red, double? green, double? blue}) {
    final r = red == null ? this.red : (255 * red).round();
    final g = green == null ? this.green : (255 * green).round();
    final b = blue == null ? this.blue : (255 * blue).round();
    return Color.fromRGBO(r, g, b, alpha ?? opacity);
  }
}
// =====================================================================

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
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isSending = false;
  bool _showUp = false;
  bool _showDown = false;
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

  String get _currentUid => FirebaseAuth.instance.currentUser?.uid ?? 'guest_user';

  String get _currentSenderName {
    final d = FirebaseAuth.instance.currentUser?.displayName?.trim();
    if (d != null && d.isNotEmpty) return d;
    return 'مستخدم كيرو';
  }

  DocumentReference get _chatDocRef =>
      FirebaseFirestore.instance.collection('chats').doc(widget.chatId);

  CollectionReference get _messagesRef =>
      _chatDocRef.collection('messages');

  CollectionReference get _storiesRef =>
      _chatDocRef.collection('stories');

  @override
  void initState() {
    super.initState();
    _loadBg();
    _markRead();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final p = _scrollController.position;
    final up = p.pixels > 240;
    final down = (p.maxScrollExtent - p.pixels) > 220;
    if (up != _showUp || down != _showDown) {
      setState(() {
        _showUp = up;
        _showDown = down;
      });
    }
  }

  void _scrollTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent + 180,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _jumpTo(String id) {
    final ctx = _messageKeys[id]?.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        alignment: 0.3,
      );
    }
  }

  Future<void> _markRead() async {
    try {
      final snap = await _messagesRef.get();
      final batch = FirebaseFirestore.instance.batch();
      bool has = false;
      for (final doc in snap.docs) {
        final d = doc.data() as Map<String, dynamic>;
        if ((d['senderId'] ?? '').toString() != _currentUid && d['read'] != true) {
          batch.update(doc.reference, {
            'delivered': true,
            'read': true,
            'readAt': FieldValue.serverTimestamp(),
          });
          has = true;
        }
      }
      if (has) await batch.commit();
    } catch (_) {}
  }

  String _time(dynamic t) {
    if (t is Timestamp) {
      final dt = t.toDate().toLocal();
      return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _loadBg() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    try {
      final snap = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final data = snap.data();
      if (data != null && mounted) {
        setState(() {
          final u = (data['chatBackgroundUrl'] ?? '').toString().trim();
          _userBgUrl = u.isNotEmpty ? u : null;
          final p = (data['chatBackgroundPreset'] ?? '').toString().trim();
          if (p.isNotEmpty) _userBgPreset = p;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveBg({required String preset, String? url}) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final clean = (url ?? '').trim();
    setState(() {
      _userBgPreset = preset;
      _userBgUrl = clean.isNotEmpty ? clean : null;
    });
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'chatBackgroundPreset': preset,
      'chatBackgroundUrl': clean,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Map<String, dynamic> _replyPayload() {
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
      'replyToSender': (r['replyToSender'] ?? r['senderName'] ?? 'مستخدم كيرو').toString(),
      'replyToType': (r['type'] ?? 'text').toString(),
      'replyToMediaUrl': (r['mediaUrl'] ?? '').toString(),
    };
  }

  Future<void> _sendText() async {
    final text = _msgController.text.trim();
    if (text.isEmpty || _isSending) return;
    setState(() => _isSending = true);
    final reply = _replyPayload();
    _msgController.clear();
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
        ...reply,
      });
      await _chatDocRef.set({
        'title': widget.peerName,
        'lastMessage': text,
        'lastMessageType': 'text',
        'lastSenderId': _currentUid,
        'updatedAt': now,
      }, SetOptions(merge: true));
      _scrollBottom();
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendMedia() async {
    final urlC = TextEditingController();
    final capC = TextEditingController();
    String type = 'image';
    bool uploading = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _goldPrimary.withValues(alpha: 0.5)),
            ),
            title: const Text(
              'مشاركة صورة أو وسيلة',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'image',
                      label: Text('صورة'),
                      icon: Icon(Icons.image_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: 'media',
                      label: Text('وسيلة'),
                      icon: Icon(Icons.link_rounded, size: 18),
                    ),
                  ],
                  selected: {type},
                  onSelectionChanged: (v) => setD(() => type = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: urlC,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'رابط URL',
                    labelStyle: const TextStyle(color: _goldLight),
                    hintText: 'https://...',
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: capC,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'تعليق (اختياري)',
                    labelStyle: const TextStyle(color: _goldLight),
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء', style: TextStyle(color: _textSecondary)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _goldPrimary,
                  foregroundColor: _bgDark,
                ),
                onPressed: uploading
                    ? null
                    : () async {
                        final url = urlC.text.trim();
                        final cap = capC.text.trim();
                        if (url.isEmpty) return;
                        setD(() => uploading = true);
                        try {
                          final now = FieldValue.serverTimestamp();
                          final preview = cap.isNotEmpty
                              ? cap
                              : (type == 'image' ? 'صورة مشاركة' : 'وسيلة مشاركة');
                          await _messagesRef.add({
                            'text': preview,
                            'type': type,
                            'mediaUrl': url,
                            'mediaCaption': cap,
                            'senderId': _currentUid,
                            'senderName': _currentSenderName,
                            'delivered': true,
                            'read': false,
                            'createdAt': now,
                            ..._replyPayload(),
                          });
                          await _chatDocRef.set({
                            'title': widget.peerName,
                            'lastMessage': preview,
                            'lastMessageType': type,
                            'lastSenderId': _currentUid,
                            'updatedAt': now,
                          }, SetOptions(merge: true));
                          if (mounted) setState(() => _replyingTo = null);
                          _scrollBottom();
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          setD(() => uploading = false);
                        }
                      },
                child: uploading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark),
                      )
                    : const Text('إرسال'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _bgSheet() {
    final urlC = TextEditingController(text: _userBgUrl ?? '');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _surfaceDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          Widget tile({
            required String id,
            required String title,
            required List<Color> colors,
          }) {
            final sel = _userBgPreset == id && urlC.text.trim().isEmpty;
            return GestureDetector(
              onTap: () async {
                urlC.clear();
                setS(() {});
                await _saveBg(preset: id, url: '');
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: sel ? _goldLight : _borderGold,
                    width: sel ? 1.8 : 1,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    if (sel) const Icon(Icons.check_circle_rounded, color: _goldLight, size: 20),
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
                18,
                18,
                MediaQuery.of(ctx).viewInsets.bottom + 18,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'خلفية المحادثة',
                    style: TextStyle(color: _goldLight, fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  tile(
                    id: 'obsidian_gold',
                    title: 'سبج وذهبي',
                    colors: const [_bgDark, _surfaceElevated],
                  ),
                  tile(
                    id: 'royal_navy',
                    title: 'كحلي ملكي',
                    colors: const [Color(0xFF0A1224), Color(0xFF1A2B4C)],
                  ),
                  tile(
                    id: 'crimson_night',
                    title: 'عنابي ليلي',
                    colors: const [Color(0xFF1A090D), Color(0xFF3A121C)],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: urlC,
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white, fontSize: 13),
                    decoration: InputDecoration(
                      labelText: 'رابط خلفية مخصصة (اختياري)',
                      labelStyle: const TextStyle(color: _goldLight),
                      hintText: 'https://...',
                      filled: true,
                      fillColor: _bgDark,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _goldPrimary,
                      foregroundColor: _bgDark,
                    ),
                    onPressed: () async {
                      final u = urlC.text.trim();
                      await _saveBg(
                        preset: u.isNotEmpty ? 'custom_url' : _userBgPreset,
                        url: u,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('حفظ الخلفية'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: _surfaceDark,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.peerName,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              if (widget.peerIdLabel.isNotEmpty)
                Text(
                  widget.peerIdLabel,
                  style: const TextStyle(color: _textSecondary, fontSize: 12),
                ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.brush_rounded, color: _goldLight),
              onPressed: _bgSheet,
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _messagesRef.orderBy('createdAt', descending: false).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: _goldPrimary));
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'ابدأ المحادثة الآن...',
                        style: TextStyle(color: _textSecondary),
                      ),
                    );
                  }

                  final docs = snapshot.data!.docs;

                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final isMe = (data['senderId'] ?? '') == _currentUid;
                      final text = (data['text'] ?? '').toString();
                      final time = _time(data['createdAt']);
                      
                      _messageKeys[doc.id] = GlobalKey();

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
                          children: [
                            Container(
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.75,
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isMe ? _surfaceElevated : _surfaceDark,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(16),
                                  topRight: const Radius.circular(16),
                                  bottomLeft: isMe ? const Radius.circular(16) : Radius.zero,
                                  bottomRight: isMe ? Radius.zero : const Radius.circular(16),
                                ),
                                border: Border.all(
                                  color: isMe ? _goldPrimary.withValues(alpha: 0.5) : _borderGold,
                                  width: 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    text,
                                    style: const TextStyle(color: Colors.white, fontSize: 14),
                                  ),
                                  const SizedBox(height: 4),
                                  Align(
                                    alignment: Alignment.bottomLeft,
                                    child: Text(
                                      time,
                                      style: const TextStyle(color: _textSecondary, fontSize: 10),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            
            // حقل الإدخال
            Container(
              padding: const EdgeInsets.all(10),
              decoration: const BoxDecoration(
                color: _surfaceDark,
                border: Border(top: BorderSide(color: _borderGold)),
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.attach_file_rounded, color: _goldLight),
                    onPressed: _sendMedia,
                  ),
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'اكتب رسالة...',
                        hintStyle: const TextStyle(color: _textSecondary),
                        filled: true,
                        fillColor: _bgDark,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: _goldPrimary,
                    child: IconButton(
                      icon: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark),
                            )
                          : const Icon(Icons.send_rounded, color: _bgDark),
                      onPressed: _isSending ? null : _sendText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
