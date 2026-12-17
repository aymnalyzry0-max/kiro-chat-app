import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chat_screen.dart';
import 'settings_screen.dart';
import 'friend_profile_screen.dart';
import '../services/status_service.dart';
import 'status_composer_screen.dart';
import 'status_viewer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _lowDataMode = false;

  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _cardBorder = Color(0xFF262B38);
  static const Color _goldPrimary = Color(0xFFE5B84B);
  static const Color _goldLight = Color(0xFFFFDF85);
  static const Color _textSecondary = Color(0xFF9AA3B2);

  String get _kiroId {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return '7770000000';
    final digitsOnly = uid.codeUnits.join();
    final suffix = digitsOnly.length >= 7
        ? digitsOnly.substring(digitsOnly.length - 7)
        : digitsOnly.padLeft(7, '0');
    return '777$suffix';
  }

  String _buildDirectChatId(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  String _normalizeKiroCode(String input) {
    final cleaned = input.trim().toUpperCase();
    if (cleaned.isEmpty) return '';
    final digits = cleaned
        .replaceFirst(RegExp(r'^#?KR[.\-]?'), '')
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.length != 10) return '';
    if (!digits.startsWith('777')) return '';
    return digits;
  }

  @override
  void initState() {
    super.initState();
    _loadLowDataMode();
    _syncCurrentUserProfile();
    _setOnlineStatus(true);
  }

  @override
  void dispose() {
    _setOnlineStatus(false);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLowDataMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _lowDataMode = prefs.getBool('low_data_mode') ?? false);
    }
  }

  Future<void> _toggleLowDataMode() async {
    final next = !_lowDataMode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('low_data_mode', next);
    if (mounted) {
      setState(() => _lowDataMode = next);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: _cardDark,
          behavior: SnackBarBehavior.floating,
          content: Text(
            next
                ? 'تم تفعيل وضع توفير البيانات القصوى (إيقاف تحميل الصور تلقائياً)'
                : 'تم إيقاف وضع توفير البيانات والعودة للتحميل الكامل',
            style: const TextStyle(color: _goldLight, fontSize: 12.5),
          ),
        ),
      );
    }
  }

  Future<void> _setOnlineStatus(bool online) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    await FirebaseFirestore.instance.collection('users').doc(uid).set({
      'isOnline': online,
      'lastSeen': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _syncCurrentUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final firestoreName = (doc.data()?['name'] ?? '').toString().trim();

    final finalName = firestoreName.isNotEmpty
        ? firestoreName
        : (user.displayName?.trim() ?? '');

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'kiroId': _kiroId,
      if (finalName.isNotEmpty) 'name': finalName,
      'isOnline': true,
      'lastSeen': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _copyKiroId() {
    Clipboard.setData(ClipboardData(text: _kiroId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _cardDark,
        behavior: SnackBarBehavior.floating,
        content: Text(
          'تم نسخ Kiro ID: $_kiroId',
          style: const TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  Future<void> _openAddFriendDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final codeController = TextEditingController();
    bool isSaving = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _cardDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: _goldPrimary.withOpacity(0.4)),
            ),
            title: const Text(
              'إضافة صديق بـ Kiro ID',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeController,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'مثال: 7771234567',
                    hintStyle: const TextStyle(color: _textSecondary),
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _goldPrimary.withOpacity(0.3)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'أدخل Kiro ID الصحيح (10 أرقام تبدأ بـ 777).',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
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
                onPressed: isSaving
                    ? null
                    : () async {
                        final rawInput = codeController.text.trim();
                        if (rawInput.isEmpty) return;
                        final formattedCode = _normalizeKiroCode(rawInput);
                        if (formattedCode.isEmpty) {
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Kiro ID غير صالح (يجب أن يكون 10 أرقام تبدأ بـ 777)'),
                                backgroundColor: Colors.redAccent,
                              ),
                            );
                          }
                          return;
                        }

                        setDialogState(() => isSaving = true);
                        try {
                          final query = await FirebaseFirestore.instance
                              .collection('users')
                              .where('kiroId', isEqualTo: formattedCode)
                              .limit(1)
                              .get();

                          if (query.docs.isEmpty) {
                            setDialogState(() => isSaving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text('لا يوجد مستخدم بـ Kiro ID: $formattedCode'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                            return;
                          }

                          final doc = query.docs.first;
                          final data = doc.data();
                          final peerName = (data['name'] ?? 'مستخدم').toString().trim();
                          final peerKey = doc.id;

                          if (peerKey == user.uid) {
                            setDialogState(() => isSaving = false);
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                const SnackBar(
                                  content: Text('لا يمكنك إضافة نفسك!'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                            return;
                          }

                          final participants = <String>[user.uid, peerKey];
                          final chatId = _buildDirectChatId(user.uid, peerKey);

                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(user.uid)
                              .collection('friends')
                              .add({
                            'name': peerName,
                            'kiroId': formattedCode,
                            'chatId': chatId,
                            'uid': peerKey,
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                          await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
                            'isGroup': false,
                            'participants': FieldValue.arrayUnion(participants),
                            'updatedAt': FieldValue.serverTimestamp(),
                          }, SetOptions(merge: true));

                          if (ctx.mounted) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('تمت إضافة $peerName بنجاح ✅')),
                            );
                          }
                        } catch (e) {
                          setDialogState(() => isSaving = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(content: Text('فشل: $e'), backgroundColor: Colors.redAccent),
                            );
                          }
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark),
                      )
                    : const Text('إضافة'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openCreateGroupDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final titleController = TextEditingController();
    bool isSaving = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: _cardDark,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: _goldPrimary.withOpacity(0.4)),
            ),
            title: const Text(
              'إنشاء مجموعة',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: TextField(
              controller: titleController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'اسم المجموعة',
                hintStyle: const TextStyle(color: _textSecondary),
                filled: true,
                fillColor: _bgDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _goldPrimary.withOpacity(0.3)),
                ),
              ),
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
                onPressed: isSaving
                    ? null
                    : () async {
                        final title = titleController.text.trim();
                        if (title.isEmpty) return;
                        setDialogState(() => isSaving = true);
                        try {
                          await FirebaseFirestore.instance.collection('chats').add({
                            'title': title,
                            'isGroup': true,
                            'ownerId': user.uid,
                            'participants': [user.uid],
                            'lastMessage': '',
                            'updatedAt': FieldValue.serverTimestamp(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          setDialogState(() => isSaving = false);
                        }
                      },
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark),
                      )
                    : const Text('إنشاء'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteChat(String chatId, bool isGroup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _cardDark,
          title: Text(
            isGroup ? 'حذف المجموعة' : 'حذف المحادثة',
            style: const TextStyle(color: _goldPrimary),
          ),
          content: Text(
            isGroup
                ? 'هل تريد حذف المجموعة وكل رسائلها؟ (لا يمكن استرجاعها)'
                : 'هل تريد حذف المحادثة وكل رسائلها؟ (لا يمكن استرجاعها)',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حذف'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    try {
      final messagesSnap = await FirebaseFirestore.instance
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .get();
      final batch = FirebaseFirestore.instance.batch();
      for (final msg in messagesSnap.docs) {
        batch.delete(msg.reference);
      }
      batch.delete(FirebaseFirestore.instance.collection('chats').doc(chatId));
      await batch.commit();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isGroup ? 'تم حذف المجموعة' : 'تم حذف المحادثة')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('فشل الحذف: $e')));
      }
    }
  }

  Future<void> _removeFriend(String friendDocId, String peerName) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _cardDark,
          title: const Text('إزالة الصديق', style: TextStyle(color: _goldPrimary)),
          content: Text(
            'هل تريد إزالة "$peerName" من قائمة الأصدقاء؟',
            style: const TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('إزالة'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('friends')
        .doc(friendDocId)
        .delete();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تمت إزالة $peerName')));
    }
  }

  void _openChat({required String chatId, required String peerName, required String peerIdLabel}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(chatId: chatId, peerName: peerName, peerIdLabel: peerIdLabel),
      ),
    );
  }

  void _openSettings() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SettingsScreen()),
    ).then((_) => _syncCurrentUserProfile());
  }

  void _openFriendProfile(String friendUid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FriendProfileScreen(friendUid: friendUid)),
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardDark,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.person_add_alt_1, color: _goldPrimary),
                title: const Text('إضافة صديق', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _openAddFriendDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.group_add_outlined, color: _goldPrimary),
                title: const Text('إنشاء مجموعة', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _openCreateGroupDialog();
                },
              ),
              ListTile(
                leading: Icon(
                  _lowDataMode ? Icons.data_saver_on_rounded : Icons.data_saver_off_rounded,
                  color: _lowDataMode ? Colors.greenAccent : _goldPrimary,
                ),
                title: Text(
                  _lowDataMode ? 'إيقاف وضع توفير البيانات' : 'تفعيل وضع توفير البيانات',
                  style: const TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _toggleLowDataMode();
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: _goldPrimary),
                title: const Text('نسخ Kiro ID', style: TextStyle(color: Colors.white)),
                subtitle: Text(_kiroId, style: const TextStyle(color: _textSecondary)),
                onTap: () {
                  Navigator.pop(context);
                  _copyKiroId();
                },
              ),
              ListTile(
                leading: const Icon(Icons.settings, color: _goldPrimary),
                title: const Text('الإعدادات', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _openSettings();
                },
              ),
              const Divider(color: Colors.white12),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.redAccent)),
                onTap: () async {
                  Navigator.pop(context);
                  await _setOnlineStatus(false);
                  await FirebaseAuth.instance.signOut();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        body: SafeArea(
          child: Column(
            children: [
              _isSearching ? _buildSearchMode() : _buildTopBar(),
              if (_lowDataMode) _buildLowDataBanner(),
              if (!_isSearching) _buildStoryBar(),
              Expanded(child: _selectedIndex == 3 ? _buildFriendsList() : _buildChatsList()),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  Widget _buildLowDataBanner() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.greenAccent.withOpacity(0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.data_saver_on_rounded, color: Colors.greenAccent, size: 16),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'وضع توفير البيانات مفعّل: الصور مخفية لتقليل الاستهلاك',
              style: TextStyle(color: Colors.white70, fontSize: 11.5),
            ),
          ),
          GestureDetector(
            onTap: _toggleLowDataMode,
            child: const Text(
              'إيقاف',
              style: TextStyle(color: Colors.greenAccent, fontSize: 11.5, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          GestureDetector(
            onTap: _openSettings,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(colors: [_goldLight, _goldPrimary]),
              ),
              child: const CircleAvatar(
                radius: 20,
                backgroundColor: _cardDark,
                child: Icon(Icons.person, color: _goldLight),
              ),
            ),
          ),
          const SizedBox(width: 10),
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [_goldLight, _goldPrimary, Color(0xFFB88628)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(bounds),
            child: const Text(
              'KIRO',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
                color: Colors.white,
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: 'وضع توفير البيانات',
            icon: Icon(
              _lowDataMode ? Icons.data_saver_on_rounded : Icons.data_saver_off_rounded,
              color: _lowDataMode ? Colors.greenAccent : _goldLight,
            ),
            onPressed: _toggleLowDataMode,
          ),
          IconButton(
            icon: const Icon(Icons.search_rounded, color: _goldLight),
            onPressed: () => setState(() => _isSearching = true),
          ),
          IconButton(
            icon: const Icon(Icons.more_vert, color: _goldLight),
            onPressed: _showMoreMenu,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchMode() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: _goldLight),
            onPressed: () {
              setState(() {
                _isSearching = false;
                _searchController.clear();
                _searchQuery = '';
              });
            },
          ),
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'بحث...',
                hintStyle: const TextStyle(color: _textSecondary),
                filled: true,
                fillColor: _cardDark,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: _goldLight),
            onPressed: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
          ),
        ],
      ),
    );
  }

  Widget _buildStoryBar() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    return SizedBox(
      height: 90,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('friends')
            .snapshots(),
        builder: (context, friendsSnap) {
          final friendUids = (friendsSnap.data?.docs ?? [])
              .map((d) => (d.data() as Map)['uid']?.toString() ?? '')
              .where((s) => s.isNotEmpty)
              .toList();

          return StreamBuilder<QuerySnapshot>(
            stream: StatusService.getFriendsStories(friendUids),
            builder: (context, statusSnap) {
              final storiesByUser = <String, List<QueryDocumentSnapshot>>{};
              for (final doc in statusSnap.data?.docs ?? []) {
                final d = doc.data() as Map<String, dynamic>;
                final userId = (d['userId'] ?? '').toString();
                storiesByUser.putIfAbsent(userId, () => []).add(doc);
              }

              return ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  _myStoryTile(uid),
                  ...storiesByUser.entries.map((entry) {
                    final docs = entry.value;
                    final first = docs.first.data() as Map<String, dynamic>;
                    final userName = (first['userName'] ?? 'صديق').toString();
                    final imageUrl = first['imageUrl']?.toString();
                    final showImage = !_lowDataMode && imageUrl != null && imageUrl.isNotEmpty;

                    return Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => StatusViewerScreen(
                                statusDoc: docs.first,
                                allStories: docs,
                              ),
                            ),
                          );
                        },
                        child: Column(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(colors: [_goldLight, _goldPrimary]),
                              ),
                              child: CircleAvatar(
                                radius: 26,
                                backgroundColor: _cardDark,
                                backgroundImage: showImage ? NetworkImage(imageUrl) : null,
                                child: !showImage
                                    ? const Icon(Icons.person, color: _goldLight, size: 26)
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              width: 60,
                              child: Text(
                                userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _myStoryTile(String uid) {
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: StreamBuilder<QuerySnapshot>(
        stream: StatusService.getMyStories(),
        builder: (context, snap) {
          final myStories = snap.data?.docs ?? [];
          final hasStories = myStories.isNotEmpty;
          final firstData = hasStories ? myStories.first.data() as Map<String, dynamic> : null;
          final imageUrl = firstData?['imageUrl']?.toString();
          final showImage = !_lowDataMode && imageUrl != null && imageUrl.isNotEmpty;

          return GestureDetector(
            onTap: () {
              if (hasStories) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => StatusViewerScreen(
                      statusDoc: myStories.first,
                      allStories: myStories,
                    ),
                  ),
                );
              } else {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const StatusComposerScreen(),
                  ),
                );
              }
            },
            onLongPress: hasStories
                ? () async {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => Directionality(
                        textDirection: TextDirection.rtl,
                        child: AlertDialog(
                          backgroundColor: _cardDark,
                          title: const Text('حذف قصصي', style: TextStyle(color: _goldPrimary)),
                          content: const Text(
                            'هل تريد حذف كل قصصك؟',
                            style: TextStyle(color: Colors.white70),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('إلغاء'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('حذف'),
                            ),
                          ],
                        ),
                      ),
                    );
                    if (confirmed == true) {
                      for (final s in myStories) {
                        await StatusService.deleteStory(s.id);
                      }
                    }
                  }
                : null,
            child: Column(
              children: [
                Stack(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(colors: [_goldLight, _goldPrimary]),
                      ),
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: _cardDark,
                        backgroundImage: showImage ? NetworkImage(imageUrl) : null,
                        child: !showImage
                            ? const Icon(Icons.person, color: _goldLight, size: 26)
                            : null,
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(color: _goldPrimary, shape: BoxShape.circle),
                        child: Icon(
                          hasStories ? Icons.edit : Icons.add,
                          size: 12,
                          color: _bgDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('قصتي', style: TextStyle(color: Colors.white, fontSize: 11)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildChatsList() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator(color: _goldPrimary));
        }

        final docs = snapshot.data!.docs.where((doc) {
          final data = doc.data() as Map<String, dynamic>? ?? {};
          final isGroup = data['isGroup'] == true;
          if (_selectedIndex == 1 && isGroup) return false;
          if (_selectedIndex == 2 && !isGroup) return false;
          if (_searchQuery.isEmpty) return true;
          return (data['title'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _selectedIndex == 2
                    ? 'لا توجد مجموعات بعد.\nاضغط ⋮ → إنشاء مجموعة لبدء مجموعة جديدة.'
                    : 'لا توجد محادثات بعد.\nاضغط ⋮ → إضافة صديق لبدء المحادثة.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textSecondary, fontSize: 14),
              ),
            ),
          );
        }

        docs.sort((a, b) {
          final aTime = (a.data() as Map)['updatedAt'] as Timestamp?;
          final bTime = (b.data() as Map)['updatedAt'] as Timestamp?;
          if (aTime == null && bTime == null) return 0;
          if (aTime == null) return 1;
          if (bTime == null) return -1;
          return bTime.compareTo(aTime);
        });

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data() as Map<String, dynamic>? ?? {};
            final isGroup = data['isGroup'] == true;
            final lastMessage = (data['lastMessage'] ?? '').toString();
            final lastTime = data['updatedAt'] as Timestamp?;
            final unreadCount = (data['unread_$currentUid'] ?? 0) as int;

            String timeStr = '';
            if (lastTime != null) {
              final date = lastTime.toDate();
              timeStr =
                  '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
            }

            if (isGroup) {
              final title = (data['title'] ?? 'مجموعة').toString();
              return _chatTile(
                onTap: () => _openChat(chatId: doc.id, peerName: title, peerIdLabel: 'مجموعة'),
                onLongPress: () => _deleteChat(doc.id, true),
                title: title,
                subtitle: lastMessage.isEmpty ? 'لا توجد رسائل' : lastMessage,
                time: timeStr,
                isGroup: true,
                avatarBase64: null,
                unreadCount: unreadCount,
              );
            }

            final participants = List<String>.from(data['participants'] ?? []);
            final peerUid = participants.firstWhere(
              (id) => id != currentUid,
              orElse: () => '',
            );
            if (peerUid.isEmpty) return const SizedBox.shrink();

            return StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(peerUid).snapshots(),
              builder: (context, snap) {
                final peerData = snap.data?.data() as Map<String, dynamic>? ?? {};
                final peerName = (peerData['name'] ?? 'محادثة').toString();
                final peerAvatar = peerData['avatarBase64']?.toString();
                final isOnline = peerData['isOnline'] == true;
                final lastSeen = peerData['lastSeen'] as Timestamp?;

                if (_searchQuery.isNotEmpty &&
                    !peerName.toLowerCase().contains(_searchQuery.toLowerCase())) {
                  return const SizedBox.shrink();
                }

                String status = 'غير متصل';
                if (isOnline) {
                  status = 'متصل الآن';
                } else if (lastSeen != null) {
                  final diff = DateTime.now().difference(lastSeen.toDate());
                  if (diff.inMinutes < 1) {
                    status = 'آخر ظهور: الآن';
                  } else if (diff.inMinutes < 60) {
                    status = 'آخر ظهور: قبل ${diff.inMinutes} د';
                  } else if (diff.inHours < 24) {
                    status = 'آخر ظهور: قبل ${diff.inHours} س';
                  } else {
                    status = 'آخر ظهور: قبل ${diff.inDays} ي';
                  }
                }

                final subtitle = lastMessage.isEmpty ? status : lastMessage;
                final subtitleColor = isOnline ? Colors.greenAccent : _textSecondary;

                return _chatTile(
                  onTap: () => _openChat(
                    chatId: doc.id,
                    peerName: peerName,
                    peerIdLabel: 'دردشة مباشرة',
                  ),
                  onLongPress: () => _deleteChat(doc.id, false),
                  onAvatarTap: () => _openFriendProfile(peerUid),
                  title: peerName,
                  subtitle: subtitle,
                  subtitleColor: subtitleColor,
                  time: timeStr,
                  isGroup: false,
                  avatarBase64: peerAvatar,
                  unreadCount: unreadCount,
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _chatTile({
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    required String title,
    required String subtitle,
    required String time,
    required bool isGroup,
    String? avatarBase64,
    Color subtitleColor = _textSecondary,
    VoidCallback? onAvatarTap,
    int unreadCount = 0,
  }) {
    final showAvatar = !_lowDataMode && avatarBase64 != null && avatarBase64.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardDark,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: unreadCount > 0 ? _goldPrimary : _cardBorder,
            width: unreadCount > 0 ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            GestureDetector(
              onTap: onAvatarTap,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: _goldPrimary,
                backgroundImage: showAvatar ? MemoryImage(base64Decode(avatarBase64)) : null,
                child: !showAvatar
                    ? Icon(
                        isGroup ? Icons.groups_rounded : Icons.person,
                        color: _bgDark,
                        size: 26,
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: unreadCount > 0 ? FontWeight.w900 : FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (time.isNotEmpty)
                        Text(
                          time,
                          style: TextStyle(
                            color: unreadCount > 0 ? _goldPrimary : _textSecondary,
                            fontSize: 11,
                            fontWeight: unreadCount > 0 ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: unreadCount > 0 ? Colors.white : subtitleColor,
                            fontSize: 12.5,
                            fontWeight: unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                      if (unreadCount > 0)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: _goldPrimary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            unreadCount > 99 ? '99+' : '$unreadCount',
                            style: const TextStyle(
                              color: _bgDark,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFriendsList() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('friends')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = (snapshot.data?.docs ?? []).where((doc) {
          if (_searchQuery.isEmpty) return true;
          final d = doc.data() as Map<String, dynamic>? ?? {};
          return (d['name'] ?? '').toString().contains(_searchQuery) ||
              (d['kiroId'] ?? '')
                  .toString()
                  .toLowerCase()
                  .contains(_searchQuery.toLowerCase());
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا يوجد أصدقاء بعد.\nاضغط ⋮ → إضافة صديق.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textSecondary, fontSize: 14),
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final doc = docs[index];
            final d = doc.data() as Map<String, dynamic>? ?? {};
            final friendUid = (d['uid'] ?? '').toString();
            final fallbackName = (d['name'] ?? 'صديق').toString();
            final kiroId = (d['kiroId'] ?? '7770000000').toString();

            if (friendUid.isEmpty) {
              return _friendTile(
                name: fallbackName,
                bio: kiroId,
                onTap: () {},
                onLongPress: () => _removeFriend(doc.id, fallbackName),
              );
            }

            return StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance.collection('users').doc(friendUid).snapshots(),
              builder: (context, snap) {
                final fresh = snap.data?.data() as Map<String, dynamic>? ?? {};
                final name = (fresh['name'] ?? fallbackName).toString();
                final bio = (fresh['bio'] ?? '').toString();
                final avatar = fresh['avatarBase64']?.toString();
                final isOnline = fresh['isOnline'] == true;

                return _friendTile(
                  name: name,
                  bio: isOnline ? 'متصل الآن' : bio,
                  bioColor: isOnline ? Colors.greenAccent : _textSecondary,
                  avatarBase64: avatar,
                  onTap: () => _openFriendProfile(friendUid),
                  onLongPress: () => _removeFriend(doc.id, name),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _friendTile({
    required String name,
    required String bio,
    Color bioColor = _textSecondary,
    String? avatarBase64,
    required VoidCallback onTap,
    required VoidCallback onLongPress,
  }) {
    final showAvatar = !_lowDataMode && avatarBase64 != null && avatarBase64.isNotEmpty;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _cardDark,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _cardBorder),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: _goldPrimary,
              backgroundImage: showAvatar ? MemoryImage(base64Decode(avatarBase64)) : null,
              child: !showAvatar
                  ? Text(
                      name.isNotEmpty ? name[0] : 'ص',
                      style: const TextStyle(
                        color: _bgDark,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    bio,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: bioColor, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_left, color: _textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNavBar() {
    final items = [
      {'icon': Icons.home_rounded, 'label': 'الرئيسية'},
      {'icon': Icons.chat_bubble_outline_rounded, 'label': 'الدردشات'},
      {'icon': Icons.groups_outlined, 'label': 'المجموعات'},
      {'icon': Icons.person_outline_rounded, 'label': 'الأصدقاء'},
      {'icon': Icons.settings_outlined, 'label': 'الإعدادات'},
    ];
    return Container(
      decoration: BoxDecoration(
        color: _bgDark,
        border: Border(top: BorderSide(color: _goldPrimary.withOpacity(0.28), width: 1)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: List.generate(items.length, (index) {
              final bool isSelected = _selectedIndex == index;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (index == 4) {
                      _openSettings();
                    } else {
                      setState(() => _selectedIndex = index);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(
                      gradient: isSelected
                          ? const LinearGradient(
                              colors: [_goldLight, _goldPrimary],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            )
                          : null,
                      color: isSelected ? null : _cardDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected ? _goldLight : _goldPrimary.withOpacity(0.25),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          items[index]['icon'] as IconData,
                          size: 22,
                          color: isSelected ? _bgDark : _goldLight,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          items[index]['label'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                            color: isSelected ? _bgDark : Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
