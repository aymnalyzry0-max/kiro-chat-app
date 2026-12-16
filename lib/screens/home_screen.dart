import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_screen.dart';
import 'settings_screen.dart';
import 'friend_profile_screen.dart';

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

  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _cardBorder = Color(0xFF262B38);
  static const Color _goldPrimary = Color(0xFFE5B84B);
  static const Color _goldLight = Color(0xFFFFDF85);
  static const Color _textSecondary = Color(0xFF9AA3B2);

  String get _kiroId {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid.length >= 6) {
      final numeric = uid.hashCode.abs().toString().padLeft(6, '0').substring(0, 6);
      return '#KR-$numeric';
    }
    return '#KR-000000';
  }

  String _buildDirectChatId(String uidA, String uidB) {
    final sorted = [uidA, uidB]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }

  String _normalizeKiroCode(String input) {
    final cleaned = input.trim().toUpperCase();
    if (cleaned.isEmpty) return '';
    final digitsOrCode = cleaned.replaceFirst(RegExp(r'^#?KR-?'), '');
    if (digitsOrCode.isEmpty) return cleaned;
    return '#KR-$digitsOrCode';
  }

  @override
  void initState() {
    super.initState();
    _syncCurrentUserProfile();
    _setOnlineStatus(true);
  }

  @override
  void dispose() {
    _setOnlineStatus(false);
    _searchController.dispose();
    super.dispose();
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
        : (user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : 'مستخدم كيرو');

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'kiroId': _kiroId,
      'name': finalName,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  void _copyKiroId() {
    Clipboard.setData(ClipboardData(text: _kiroId));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: _cardDark,
        behavior: SnackBarBehavior.floating,
        content: Text('تم نسخ Kiro ID: $_kiroId', style: const TextStyle(color: _goldLight, fontWeight: FontWeight.bold)),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: _goldPrimary.withOpacity(0.4))),
            title: const Text('إضافة صديق بـ Kiro ID', style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeController,
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'مثال: 784029 أو KR-784029',
                    hintStyle: const TextStyle(color: _textSecondary),
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: _goldPrimary.withOpacity(0.3))),
                  ),
                ),
                const SizedBox(height: 8),
                const Text('أدخل رقم Kiro ID لإضافة صديقك.', style: TextStyle(color: _textSecondary, fontSize: 12)),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء', style: TextStyle(color: _textSecondary))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: _goldPrimary, foregroundColor: _bgDark),
                onPressed: isSaving
                    ? null
                    : () async {
                        final rawInput = codeController.text.trim();
                        if (rawInput.isEmpty) return;
                        final formattedCode = _normalizeKiroCode(rawInput);
                        setDialogState(() => isSaving = true);
                        try {
                          final query = await FirebaseFirestore.instance
                              .collection('users')
                              .where('kiroId', isEqualTo: formattedCode)
                              .limit(1)
                              .get();

                          String peerName = 'صديق $formattedCode';
                          String peerKey = formattedCode
                              .replaceAll('#', '')
                              .replaceAll('-', '')
                              .replaceAll(RegExp(r'[^A-Za-z0-9_]'), '_')
                              .toLowerCase();
                          if (peerKey.isEmpty) peerKey = 'peer';
                          final participants = <String>[user.uid];

                          if (query.docs.isNotEmpty) {
                            final doc = query.docs.first;
                            final data = doc.data();
                            final fetchedName = (data['name'] ?? '').toString().trim();
                            if (fetchedName.isNotEmpty) peerName = fetchedName;
                            peerKey = doc.id;
                            if (!participants.contains(doc.id)) participants.add(doc.id);
                          }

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

                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          setDialogState(() => isSaving = false);
                        }
                      },
                child: isSaving
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _bgDark))
                    : const Text('إضافة'),
              ),
            ],
          ),
        ),
      ),
    );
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

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardDark,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.person_add_alt_1, color: _goldPrimary),
                title: const Text('إضافة صديق', style: TextStyle(color: Colors.white)),
                onTap: () { Navigator.pop(context); _openAddFriendDialog(); },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: _goldPrimary),
                title: const Text('نسخ Kiro ID', style: TextStyle(color: Colors.white)),
                subtitle: Text(_kiroId, style: const TextStyle(color: _textSecondary)),
                onTap: () { Navigator.pop(context); _copyKiroId(); },
              ),
              ListTile(
                leading: const Icon(Icons.settings, color: _goldPrimary),
                title: const Text('الإعدادات', style: TextStyle(color: Colors.white)),
                onTap: () { Navigator.pop(context); _openSettings(); },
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
              if (!_isSearching) _buildStoryBar(),
              Expanded(child: _buildChatsList()),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  // ─────── Top bar (Avatar + KIRO + بحث + مزيد) ───────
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
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 3, color: Colors.white),
            ),
          ),
          const Spacer(),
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

  // ─────── Search mode (عند الضغط على 🔍) ───────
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
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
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

  // ─────── Story Bar (شريط القصص) ───────
  Widget _buildStoryBar() {
    return SizedBox(
      height: 90,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          // قصتي
          GestureDetector(
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('القصص قريباً 🎬')),
              );
            },
            child: Padding(
              padding: const EdgeInsets.only(left: 12),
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
                        child: const CircleAvatar(
                          radius: 26,
                          backgroundColor: _cardDark,
                          child: Icon(Icons.person, color: _goldLight, size: 26),
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(color: _goldPrimary, shape: BoxShape.circle),
                          child: const Icon(Icons.add, size: 12, color: _bgDark),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('قصتي', style: TextStyle(color: Colors.white, fontSize: 11)),
                ],
              ),
            ),
          ),
          // (قصص الأصدقاء لاحقاً)
        ],
      ),
    );
  }

  // ─────── Chats List ───────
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
          if (_searchQuery.isEmpty) return true;
          return (data['title'] ?? '').toString().contains(_searchQuery);
        }).toList();

        if (docs.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'لا توجد محادثات بعد.\nاضغط ⋮ → إضافة صديق لبدء المحادثة.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _textSecondary, fontSize: 14),
              ),
            ),
          );
        }

        // ترتيب تنازلي (الأحدث أولاً)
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

            String timeStr = '';
            if (lastTime != null) {
              final date = lastTime.toDate();
              timeStr = '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
            }

            if (isGroup) {
              final title = (data['title'] ?? 'مجموعة').toString();
              return _chatTile(
                onTap: () => _openChat(chatId: doc.id, peerName: title, peerIdLabel: 'مجموعة'),
                title: title,
                subtitle: lastMessage.isEmpty ? 'لا توجد رسائل' : lastMessage,
                time: timeStr,
                isGroup: true,
                avatarBase64: null,
              );
            }

            // فردية → اقرأ من users
            final participants = List<String>.from(data['participants'] ?? []);
            final peerUid = participants.firstWhere(
              (id) => id != currentUid,
              orElse: () => '',
            );

            if (peerUid.isEmpty) return const SizedBox.shrink();

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance.collection('users').doc(peerUid).get(),
              builder: (context, snap) {
                final peerData = snap.data?.data() as Map<String, dynamic>? ?? {};
                final peerName = (peerData['name'] ?? 'محادثة').toString();
                final peerAvatar = peerData['avatarBase64']?.toString();
                final peerBio = (peerData['bio'] ?? '').toString();
                final isOnline = peerData['isOnline'] == true;

                String subtitle = lastMessage.isEmpty ? (peerBio.isNotEmpty ? peerBio : 'اضغط للمحادثة') : lastMessage;
                Color subtitleColor = _textSecondary;
                if (isOnline && lastMessage.isEmpty) {
                  subtitle = 'متصل الآن';
                  subtitleColor = Colors.greenAccent;
                }

                return _chatTile(
                  onTap: () => _openChat(chatId: doc.id, peerName: peerName, peerIdLabel: 'دردشة مباشرة'),
                  onAvatarTap: () => _openFriendProfile(peerUid),
                  title: peerName,
                  subtitle: subtitle,
                  subtitleColor: subtitleColor,
                  time: timeStr,
                  isGroup: false,
                  avatarBase64: peerAvatar,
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
    required String title,
    required String subtitle,
    required String time,
    required bool isGroup,
    String? avatarBase64,
    Color subtitleColor = _textSecondary,
    VoidCallback? onAvatarTap,
  }) {
    return GestureDetector(
      onTap: onTap,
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
            GestureDetector(
              onTap: onAvatarTap,
              child: CircleAvatar(
                radius: 26,
                backgroundColor: _goldPrimary,
                backgroundImage: avatarBase64 != null
                    ? MemoryImage(base64Decode(avatarBase64))
                    : null,
                child: avatarBase64 == null
                    ? Icon(isGroup ? Icons.groups_rounded : Icons.person, color: _bgDark, size: 26)
                    : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitleColor, fontSize: 12.5),
                  ),
                ],
              ),
            ),
            if (time.isNotEmpty)
              Text(time, style: const TextStyle(color: _textSecondary, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  void _openFriendProfile(String friendUid) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FriendProfileScreen(friendUid: friendUid)),
    );
  }

  // ─────── Bottom Navigation ───────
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
                          ? const LinearGradient(colors: [_goldLight, _goldPrimary], begin: Alignment.topCenter, end: Alignment.bottomCenter)
                          : null,
                      color: isSelected ? null : _cardDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: isSelected ? _goldLight : _goldPrimary.withOpacity(0.25)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(items[index]['icon'] as IconData, size: 22, color: isSelected ? _bgDark : _goldLight),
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
