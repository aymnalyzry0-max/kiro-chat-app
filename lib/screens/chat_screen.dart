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
                child: const Text(
                  'إلغاء',
                  style: TextStyle(color: _textSecondary),
                ),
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

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _surfaceDark,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'تحويل إلى...',
            style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
          ),
          content: SizedBox(
            width: double.maxFinite,
            height: 300,
            child: chatsSnap.docs.isEmpty
                ? const Center(
                    child: Text(
                      'لا توجد محادثات',
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: chatsSnap.docs.length,
                    itemBuilder: (_, i) {
                      final d = chatsSnap.docs[i].data();
                      final title = (d['title'] ?? 'محادثة').toString();
                      final id = chatsSnap.docs[i].id;
                      final isCur = id == widget.chatId;
                      return ListTile(
                        title: Text(
                          title,
                          style: const TextStyle(color: Colors.white),
                        ),
                        subtitle: Text(
                          isCur ? 'المحادثة الحالية' : 'اضغط للتحويل',
                          style:
                              const TextStyle(color: Colors.grey, fontSize: 11),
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
    final targetRef =
        FirebaseFirestore.instance.collection('chats').doc(selectedId);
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
              side: BorderSide(color: _goldPrimary.withOpacity(0.55)),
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
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                child: const Text(
                  'إلغاء',
                  style: TextStyle(color: _textSecondary),
                ),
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
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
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
                    Text(
                      author,
                      style: const TextStyle(
                        color: _goldLight,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (canDel)
                      IconButton(
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.redAccent,
                        ),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: sel ? _goldLight : Colors.white12,
                    width: sel ? 2 : 1,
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
                    if (sel)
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
                      'خلفية الدردشة',
                      style: TextStyle(
                        color: _goldLight,
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    tile(
                      id: 'obsidian_gold',
                      title: 'الأسود الملكي والذهبي',
                      colors: const [Color(0xFF0A0B0F), Color(0xFF1D170A)],
                    ),
                    tile(
                      id: 'royal_navy',
                      title: 'الكحلي الفاخر',
                      colors: const [Color(0xFF090E1A), Color(0xFF162238)],
                    ),
                    tile(
                      id: 'crimson_velvet',
                      title: 'العنابي المخملي',
                      colors: const [Color(0xFF14070B), Color(0xFF2B1018)],
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: urlC,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        labelText: 'رابط خلفية مخصصة',
                        labelStyle: const TextStyle(color: _goldLight),
                        hintText: 'https://...',
                        filled: true,
                        fillColor: _bgDark,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _goldPrimary,
                        foregroundColor: _bgDark,
                      ),
                      onPressed: () async {
                        await _saveBg(preset: 'custom_url', url: urlC.text.trim());
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      icon: const Icon(Icons.save_rounded),
                      label: const Text(
                        'حفظ',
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

  void _groupSheet(Map<String, dynamic> chatData) {
    final owner = (chatData['ownerId'] ?? '').toString();
    final admins = List<String>.from(chatData['admins'] ?? []);
    final members = List<String>.from(chatData['participants'] ?? []);
    final codeC = TextEditingController();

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
          final liveOwner = (live['ownerId'] ?? owner).toString();
          final liveAdmins =
              List<String>.from(live['admins'] ?? admins).toSet().toList();
          final liveMembers = List<String>.from(live['participants'] ?? members)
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
                        Text(
                          canManage ? 'صلاحية إدارة' : 'عضو',
                          style: const TextStyle(
                            color: _goldPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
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
                              controller: codeC,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                              decoration: InputDecoration(
                                hintText: 'K.ID أو UID لإضافة عضو',
                                filled: true,
                                fillColor: _bgDark,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _goldPrimary,
                              foregroundColor: _bgDark,
                            ),
                            onPressed: () async {
                              final raw = codeC.text.trim();
                              if (raw.isEmpty) return;
                              String target = raw;
                              final norm = _normCode(raw);
                              final found = await FirebaseFirestore.instance
                                  .collection('users')
                                  .where('kiroId', isEqualTo: norm)
                                  .limit(1)
                                  .get();
                              if (found.docs.isNotEmpty) {
                                target = found.docs.first.id;
                              }
                              await _chatDocRef.update({
                                'participants': FieldValue.arrayUnion([target]),
                              });
                              codeC.clear();
                            },
                            child: const Text('إضافة'),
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
                          final m = liveMembers[idx];
                          final isOwner = m == liveOwner;
                          final isAdmin = liveAdmins.contains(m);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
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
                                        m == _currentUid ? 'أنت ($m)' : m,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12.5,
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
                                            ? FieldValue.arrayRemove([m])
                                            : FieldValue.arrayUnion([m]),
                                      });
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.person_remove_alt_1_rounded,
                                      color: Colors.redAccent,
                                      size: 20,
                                    ),
                                    onPressed: () async {
                                      await _chatDocRef.update({
                                        'participants':
                                            FieldValue.arrayRemove([m]),
                                        'admins': FieldValue.arrayRemove([m]),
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

  BoxDecoration _bgDeco() {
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

  Widget _storiesBar({required bool canManage}) {
    return StreamBuilder<QuerySnapshot>>(
      stream: _storiesRef.orderBy('createdAt', descending: true).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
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
                onTap: _addStory,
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
                      Icon(
                        Icons.add_circle_rounded,
                        color: _goldLight,
                        size: 22,
                      ),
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
                          'لا يوجد هستوري - أضف أول حالة.',
                          style: TextStyle(color: _textSecondary, fontSize: 12),
                        ),
                      )
                    : ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: docs.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final doc = docs[i];
                          final d = doc.data();
                          final author = (d['authorName'] ?? 'عضو').toString();
                          final text = (d['text'] ?? 'حالة').toString();
                          return GestureDetector(
                            onTap: () => _viewStory(
                              id: doc.id,
                              data: d,
                              canManage: canManage,
                            ),
                            child: Container(
                              width: 125,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [_surfaceElevated, Color(0xFF231C0E)],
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

  Widget _bubble({
    required String id,
    required Map<String, dynamic> data,
    required bool canModerate,
  }) {
    final key = _messageKeys.putIfAbsent(id, () => GlobalKey());
    final senderId = (data['senderId'] ?? '').toString();
    final senderName = (data['senderName'] ?? 'مستخدم كيرو').toString();
    final text = (data['text'] ?? '').toString();
    final type = (data['type'] ?? 'text').toString();
    final mediaUrl = (data['mediaUrl'] ?? '').toString().trim();
    final timeStr = _time(data['createdAt']);
    final isRead = data['read'] == true;
    final isDelivered = data['delivered'] == true;
    final replyId = (data['replyToId'] ?? '').toString();
    final replyText = (data['replyToText'] ?? '').toString();
    final replySender = (data['replyToSender'] ?? '').toString();
    final hasReply = replyText.isNotEmpty || replySender.isNotEmpty;
    final isMe = senderId == _currentUid;
    final canDel = isMe || canModerate;
    final isForwarded = data['forwarded'] == true;

    return Align(
      key: key,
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
                      title: const Text(
                        'رد على هذه الرسالة',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() {
                          _replyingTo = {
                            'id': id,
                            'text': text,
                            'senderName': senderName,
                            'type': type,
                            'mediaUrl': mediaUrl,
                          };
                        });
                      },
                    ),
                    ListTile(
                      leading:
                          const Icon(Icons.forward_rounded, color: _goldLight),
                      title: const Text(
                        'تحويل الرسالة',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'رسالة أو صورة أو وسيلة',
                        style: TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                      onTap: () async {
                        Navigator.pop(ctx);
                        await _forwardMessage(data: data);
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.content_copy_rounded,
                        color: _goldLight,
                      ),
                      title: const Text(
                        'نسخ الرسالة كاملة',
                        style: TextStyle(color: Colors.white),
                      ),
                      subtitle: const Text(
                        'نص + رابط الوسيلة',
                        style: TextStyle(color: Colors.grey, fontSize: 11),
                      ),
                      onTap: () {
                        final full =
                            mediaUrl.isNotEmpty ? '$text\n$mediaUrl' : text;
                        Clipboard.setData(ClipboardData(text: full));
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('تم النسخ')),
                        );
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.copy_rounded, color: _goldLight),
                      title: const Text(
                        'نسخ النص فقط',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: text));
                        Navigator.pop(ctx);
                      },
                    ),
                    if (canDel)
                      ListTile(
                        leading: const Icon(
                          Icons.delete_forever_rounded,
                          color: Colors.redAccent,
                        ),
                        title: const Text(
                          'حذف الرسالة',
                          style: TextStyle(color: Colors.redAccent),
                        ),
                        onTap: () async {
                          Navigator.pop(ctx);
                          await _deleteMsg(id: id, can: canDel);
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
              if (isForwarded)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.forward_rounded,
                        size: 13,
                        color: isMe ? _bgDark.withOpacity(0.7) : _goldLight,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'محولة من ${data['forwardedFrom'] ?? 'محادثة'}',
                        style: TextStyle(
                          fontSize: 11,
                          color: isMe ? _bgDark.withOpacity(0.7) : _goldLight,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              if (hasReply)
                GestureDetector(
                  onTap: replyId.isNotEmpty ? () => _jumpTo(replyId) : null,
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

  Widget _replyBar() {
    final r = _replyingTo;
    if (r == null) return const SizedBox.shrink();
    final sender = (r['senderName'] ?? 'مستخدم كيرو').toString();
    final preview = (r['text'] ?? '').toString();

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
          const Icon(Icons.reply_rounded, color: _goldLight, size: 18),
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
            icon: const Icon(
              Icons.close_rounded,
              color: _textSecondary,
              size: 18,
            ),
            onPressed: () => setState(() => _replyingTo = null),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _msgController.dispose();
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
        final List<String> admins = List<String>.from(chatData['admins'] ?? []);
        final bool canManage =
            _currentUid == ownerId || admins.contains(_currentUid);

        return Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(
              backgroundColor: _surfaceDark,
              iconTheme: const IconThemeData(color: _goldLight),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.peerName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    widget.peerIdLabel,
                    style: const TextStyle(color: _goldPrimary, fontSize: 12),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.image_rounded, color: _goldLight),
                  tooltip: 'خلفية',
                  onPressed: _bgSheet,
                ),
                if (isGroup)
                  IconButton(
                    icon: const Icon(Icons.group_rounded, color: _goldLight),
                    tooltip: 'إدارة المجموعة',
                    onPressed: () => _groupSheet(chatData),
                  ),
                if (isGroup)
                  IconButton(
                    icon: const Icon(
                      Icons.add_circle_rounded,
                      color: _goldLight,
                    ),
                    tooltip: 'هستوري',
                    onPressed: _addStory,
                  ),
              ],
            ),
            body: Container(
              decoration: _bgDeco(),
              child: Column(
                children: [
                  if (isGroup) _storiesBar(canManage: canManage),
                  Expanded(
                    child: Stack(
                      children: [
                        StreamBuilder<QuerySnapshot>>(
                          stream: _messagesRef
                              .orderBy('createdAt', descending: false)
                              .snapshots(),
                          builder: (context, snap) {
                            final docs = snap.data?.docs ?? [];
                            if (docs.isEmpty) {
                              return const Center(
                                child: Text(
                                  'ابدأ المحادثة الآن...',
                                  style: TextStyle(color: _textSecondary),
                                ),
                              );
                            }
                            return ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.all(14),
                              itemCount: docs.length,
                              itemBuilder: (context, index) {
                                final doc = docs[index];
                                return _bubble(
                                  id: doc.id,
                                  data: doc.data(),
                                  canModerate: canManage,
                                );
                              },
                            );
                          },
                        ),
                        if (_showUp || _showDown)
                          Positioned(
                            left: 14,
                            bottom: 14,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_showUp)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: FloatingActionButton.small(
                                      heroTag: 'up',
                                      backgroundColor: _surfaceElevated,
                                      foregroundColor: _goldLight,
                                      onPressed: _scrollTop,
                                      child: const Icon(
                                        Icons.keyboard_arrow_up_rounded,
                                      ),
                                    ),
                                  ),
                                if (_showDown)
                                  FloatingActionButton.small(
                                    heroTag: 'down',
                                    backgroundColor: _goldPrimary,
                                    foregroundColor: _bgDark,
                                    onPressed: _scrollBottom,
                                    child: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  _replyBar(),
                  Container(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    color: _surfaceDark,
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.attach_file_rounded,
                            color: _goldLight,
                          ),
                          onPressed: _sendMedia,
                        ),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'اكتب رسالتك...',
                              hintStyle:
                                  const TextStyle(color: _textSecondary),
                              filled: true,
                              fillColor: _bgDark,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            onSubmitted: (_) => _sendText(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleAvatar(
                          backgroundColor: _goldPrimary,
                          child: IconButton(
                            icon: const Icon(
                              Icons.send_rounded,
                              color: _bgDark,
                            ),
                            onPressed: _sendText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
