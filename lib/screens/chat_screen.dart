import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// =====================================================================
// هذا الجزء هو "الحل السحري" الذي يجعل الكود يعمل على إصدارات Flutter القديمة والجديدة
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

  Future<void> _deleteMsg({required String id, required bool can}) async {
    if (!can) return;
    await _messagesRef.doc(id).delete();
    if (_replyingTo?['id'] == id) setState(() => _replyingTo = null);
    final rem = await _messagesRef.orderBy('createdAt', descending: true).limit(1).get();
    if (rem.docs.isEmpty) {
      await _chatDocRef.set({
        'lastMessage': '',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } else {
      final l = rem.docs.first.data() as Map<String, dynamic>;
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

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _surfaceDark,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text(
            'تحويل إلى...',
            style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: chatsSnap.docs.isEmpty
                ? const Center(
                    child: Text('لا توجد محادثات', style: TextStyle(color: Colors.grey)),
                  )
                : ListView.builder(
                    itemCount: chatsSnap.docs.length,
                    itemBuilder: (_, i) {
                      final d = chatsSnap.docs[i].data() as Map<String, dynamic>;
                      final title = (d['title'] ?? 'محادثة').toString();
                      final id = chatsSnap.docs[i].id;
                      final isCur = id == widget.chatId;
                      return ListTile(
                        title: Text(title, style: const TextStyle(color: Colors.white)),
                        subtitle: Text(
                          isCur ? 'المحادثة الحالية' : 'اضغط للتحويل',
                          style: const TextStyle(color: Colors.grey, fontSize: 11),
                        ),
                        leading: Icon(
                          isCur ? Icons.chat_rounded : Icons.send_rounded,
                          color: _goldLight,
                        ),
                        onTap: () {
                          selectedId = id;
                          selectedTitle = title;
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء', style: TextStyle(color: Colors.grey)),
            ),
          ],
        ),
      ),
    );

    if (selectedId == null) return;
    final targetRef = FirebaseFirestore.instance.collection('chats').doc(selectedId);
    final now = FieldValue.serverTimestamp();
    final fText = (data['text'] ?? '').toString();
    final fType = (data['type'] ?? 'text').toString();
    final fMedia = (data['mediaUrl'] ?? '').toString();
    final fCap = (data['mediaCaption'] ?? '').toString();

    await targetRef.collection('messages').add({
      'text': fText,
      'type': fType,
      'mediaUrl': fMedia,
      'mediaCaption': fCap,
      'senderId': _currentUid,
      'senderName': _currentSenderName,
      'delivered': true,
      'read': false,
      'createdAt': now,
      'forwarded': true,
      'forwardedFrom': widget.peerName,
      'replyToId': '',
      'replyToText': '',
      'replyToSender': '',
      'replyToType': '',
      'replyToMediaUrl': '',
    });

    await targetRef.set({
      'lastMessage': fText.isNotEmpty ? fText : 'وسيلة محولة',
      'lastMessageType': fType,
      'lastSenderId': _currentUid,
      'updatedAt': now,
    }, SetOptions(merge: true));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _surfaceElevated,
          content: Text(
            'تم التحويل إلى $selectedTitle',
            style: const TextStyle(color: _goldLight),
          ),
        ),
      );
    }
  }

  Future<void> _addStory() async {
    final tC = TextEditingController();
    final iC = TextEditingController();
    bool posting = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _surfaceDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: _goldPrimary.withValues(alpha: 0.55)),
            ),
            title: const Text(
              'نشر هستوري',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tC,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'نص الهستوري',
                    labelStyle: const TextStyle(color: _goldLight),
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: iC,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  decoration: InputDecoration(
                    labelText: 'رابط صورة (اختياري)',
                    labelStyle: const TextStyle(color: _goldLight),
                    hintText: 'https://...',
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
                onPressed: posting
                    ? null
                    : () async {
                        final t = tC.text.trim();
                        final im = iC.text.trim();
                        if (t.isEmpty && im.isEmpty) return;
                        setD(() => posting = true);
                        try {
                          await _storiesRef.add({
                            'text': t,
                            'imageUrl': im,
                            'authorId': _currentUid,
                            'authorName': _currentSenderName,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (_) {
                          setD(() => posting = false);
                        }
                      },
                child: posting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark),
                      )
                    : const Text('نشر'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _viewStory({
    required String id,
    required Map<String, dynamic> data,
    required bool canManage,
  }) {
    final author = (data['authorName'] ?? 'عضو').toString();
    final authorId = (data['authorId'] ?? '').toString();
    final text = (data['text'] ?? '').toString();
    final img = (data['imageUrl'] ?? '').toString().trim();
    final canDel = canManage || authorId == _currentUid;

    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Dialog(
          backgroundColor: _surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: _goldPrimary.withValues(alpha: 0.6)),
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
                    Text(
                      author,
                      style: const TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
                    ),
                    if (canDel)
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                        onPressed: () async {
                          await _storiesRef.doc(id).delete();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (img.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.network(
                      img,
                      height: 210,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        height: 120,
                        alignment: Alignment.center,
                        color: _bgDark,
                        child: const Text(
                          'تعذر تحميل الصورة',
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
                      style: const TextStyle(color: Colors.white, fontSize: 15),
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
              tooltip: 'الخلفية',
            ),
            IconButton(
              icon: const Icon(Icons.auto_stories_rounded, color: _goldLight),
              onPressed: _addStory,
              tooltip: 'إضافة هستوري',
            ),
          ],
        ),
        body: Stack(
          children: [
            Column(
              children: [
                // شريط الهستوري (Stories)
                SizedBox(
                  height: 90,
                  child: StreamBuilder<QuerySnapshot>(
                    stream: _storiesRef.orderBy('createdAt', descending: true).snapshots(),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const SizedBox.shrink();
                      }
                      return ListView.builder(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                        itemCount: snapshot.data!.docs.length,
                        itemBuilder: (context, index) {
                          final doc = snapshot.data!.docs[index];
                          final data = doc.data() as Map<String, dynamic>;
                          final author = (data['authorName'] ?? 'عضو').toString();
                          return GestureDetector(
                            onTap: () => _viewStory(
                              id: doc.id,
                              data: data,
                              canManage: true, 
                            ),
                            child: Container(
                              margin: const EdgeInsets.only(left: 8),
                              width: 60,
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 24,
                                    backgroundColor: _goldPrimary,
                                    child: CircleAvatar(
                                      radius: 22,
                                      backgroundColor: _surfaceElevated,
                                      child: Text(
                                        author.substring(0, 1).toUpperCase(),
                                        style: const TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(color: Colors.white, fontSize: 10),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                
                // قائمة الرسائل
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
                                      if ((data['replyToId'] ?? '').toString().isNotEmpty)
                                        Container(
                                          margin: const EdgeInsets.only(bottom: 6),
                                          padding: const EdgeInsets.all(6),
                                          decoration: BoxDecoration(
                                            color: _bgDark,
                                            borderRadius: BorderRadius.circular(8),
                                            border: const Border(
                                              right: BorderSide(color: _goldPrimary, width: 3),
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                (data['replyToSender'] ?? '').toString(),
                                                style: const TextStyle(color: _goldLight, fontSize: 10, fontWeight: FontWeight.bold),
                                              ),
                                              Text(
                                                (data['replyToText'] ?? '').toString(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(color: _textSecondary, fontSize: 11),
                                              ),
                                            ],
                                          ),
                                        ),
                                      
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
                
                // شريط الكتابة (Reply Preview)
                if (_replyingTo != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: _surfaceElevated,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'الرد على ${_replyingTo!['senderName'] ?? 'مستخدم'}',
                                style: const TextStyle(color: _goldLight, fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                (_replyingTo!['text'] ?? '').toString(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: _textSecondary, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.redAccent, size: 20),
                          onPressed: () => setState(() => _replyingTo = null),
                        ),
                      ],
                    ),
                  ),
                
                // حقل الإدخال
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    color: _surfaceDark,
                    border: Border(top: BorderSide(color: _border
