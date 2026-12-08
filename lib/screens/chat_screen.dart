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

  String get _currentUid =>
      FirebaseAuth.instance.currentUser?.uid ?? 'guest_user';

  String get _currentSenderName {
    final d = FirebaseAuth.instance.currentUser?.displayName?.trim();
    if (d != null && d.isNotEmpty) return d;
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
    _loadBg();
    _markRead();
    _scrollController.addListener(_onScroll);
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
        final d = doc.data();
        if ((d['senderId'] ?? '').toString() != _currentUid &&
            d['read'] != true) {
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
      final snap =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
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

  String _normCode(String input) {
    final c = input.trim().toUpperCase();
    if (c.isEmpty) return '';
    final part = c.replaceFirst(RegExp(r'^#?KR-?'), '');
    if (part.isEmpty) return c;
    return '#KR-$part';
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
      'replyToSender': (r['senderName'] ?? 'مستخدم كيرو').toString(),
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
              side: BorderSide(color: _goldPrimary.withOpacity(0.5)),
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
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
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
                              : (type == 'image'
                                  ? 'صورة مشاركة'
                                  : 'وسيلة مشاركة');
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
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Text('إرسال'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteMsg({required String id, required bool can}) async {
    if (!can) return;
    await _messagesRef.doc(id).delete();
    if (_replyingTo?['id'] == id) setState(() => _replyingTo = null);
    final rem =
        await _messagesRef.orderBy('createdAt', descending: true).limit(1).get();
    if (rem.docs.isEmpty) {
      await _chatDocRef.set({
        'lastMessage': '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      final l = rem.docs.first.data();
      await _chatDocRef.set({
        'lastMessage': (l['text'] ?? '').toString(),
        'lastMessageType': (l['type'] ?? 'text').toString(),
        'lastSenderId': (l['senderId'] ?? '').toString(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<void> _forwardMessage({required Map<String, dynamic> data}) async {
    final chatsSnap = await FirebaseFirestore.instance
        .collection('chats')
        .where('participants', arrayContains: _currentUid)
        .get();
    if (!mounted) return;
    String? selectedId;
    String selectedTitle = '';
