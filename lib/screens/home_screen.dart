import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'chat_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;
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
      final numeric =
          uid.hashCode.abs().toString().padLeft(6, '0').substring(0, 6);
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
  }

  Future<void> _syncCurrentUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'uid': user.uid,
      'kiroId': _kiroId,
      'name': user.displayName?.trim().isNotEmpty == true
          ? user.displayName!.trim()
          : 'مستخدم كيرو',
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
          'تم نسخ معرف كيرو: $_kiroId',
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
              'إضافة صديق بـ K.ID أو الكود',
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
                    hintText: '784029 أو KR-784029 أو أي كود',
                    hintStyle: const TextStyle(color: _textSecondary),
                    filled: true,
                    fillColor: _bgDark,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          BorderSide(color: _goldPrimary.withOpacity(0.3)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'أدخل رقم K.ID أو الكود بأي صيغة لإضافته وبدء المراسلة.',
                  style: TextStyle(color: _textSecondary, fontSize: 12),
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
                            final fetchedName =
                                (data['name'] ?? '').toString().trim();
                            if (fetchedName.isNotEmpty) {
                              peerName = fetchedName;
                            }
                            peerKey = doc.id;
                            if (!participants.contains(doc.id)) {
                              participants.add(doc.id);
                            }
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
                            'createdAt': FieldValue.serverTimestamp(),
                          });

                          await FirebaseFirestore.instance
                              .collection('chats')
                              .doc(chatId)
                              .set({
                            'title': peerName,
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
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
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
                child: const Text('إلغاء',
                    style: TextStyle(color: _textSecondary)),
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
                          await FirebaseFirestore.instance
                              .collection('chats')
                              .add({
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
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Text('إنشاء'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openChat({
    required String chatId,
    required String peerName,
    required String peerIdLabel,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: chatId,
          peerName: peerName,
          peerIdLabel: peerIdLabel,
        ),
      ),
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
                title: const Text('إضافة صديق',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _openAddFriendDialog();
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.group_add_outlined, color: _goldPrimary),
                title: const Text('إنشاء مجموعة',
                    style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _openCreateGroupDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.copy_rounded, color: _goldPrimary),
                title: const Text('نسخ معرف كيرو',
                    style: TextStyle(color: Colors.white)),
                subtitle: Text(_kiroId,
                    style: const TextStyle(color: _textSecondary)),
                onTap: () {
                  Navigator.pop(context);
                  _copyKiroId();
                },
              ),
              const Divider(color: Colors.white12),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('تسجيل الخروج',
                    style: TextStyle(color: Colors.redAccent)),
                onTap: () async {
                  Navigator.pop(context);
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
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopHeader(),
                const SizedBox(height: 14),
                _buildSearchBar(),
                const SizedBox(height: 14),
                _buildQuickActions(),
                const SizedBox(height: 20),
                ..._buildSelectedTabSections(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  List<Widget> _buildSelectedTabSections() {
    switch (_selectedIndex) {
      case 1:
        return [_buildChatsList(groupsOnly: false)];
      case 2:
        return [_buildChatsList(groupsOnly: true)];
      case 3:
        return [_buildFriendsList()];
      case 0:
      default:
        return [
          _buildFriendsList(),
          const SizedBox(height: 20),
          _buildChatsList(groupsOnly: false),
        ];
    }
  }

  Widget _buildTopHeader() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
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
            ShaderMask(
              shaderCallback: (bounds) => const LinearGradient(
                colors: [_goldLight, _goldPrimary, Color(0xFFB88628)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ).createShader(bounds),
              child: const Text(
                'KIRO',
                style: TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                  color: Colors.white,
                ),
              ),
            ),
            Row(
              children: [
                IconButton(
                  onPressed: _openAddFriendDialog,
                  icon: const Icon(Icons.person_add_alt_1_outlined,
                      color: _goldLight),
                ),
                IconButton(
                  onPressed: _showMoreMenu,
                  icon: const Icon(Icons.more_horiz,
                      color: _goldLight, size: 28),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: _copyKiroId,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _goldPrimary.withOpacity(0.35)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'معرف كيرو: $_kiroId',
                  style: const TextStyle(
                    color: _goldLight,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.copy_rounded, size: 15, color: _goldPrimary),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: _cardDark,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _goldPrimary.withOpacity(0.55), width: 1.2),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (val) => setState(() => _searchQuery = val.trim()),
        style: const TextStyle(color: Colors.white, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'بحث في الأصدقاء والمحادثات...',
          hintStyle: const TextStyle(color: _textSecondary, fontSize: 13.5),
          prefixIcon: const Icon(Icons.search_rounded, color: _goldPrimary),
          suffixIcon: IconButton(
            icon: const Icon(Icons.copy_rounded, color: _goldPrimary),
            onPressed: _copyKiroId,
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }

  Widget _buildQuickActions() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _goldLight,
              side: BorderSide(color: _goldPrimary.withOpacity(0.5)),
              backgroundColor: _cardDark,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _openAddFriendDialog,
            icon: const Icon(Icons.person_add_alt_1, size: 18),
            label: const Text('إضافة صديق', style: TextStyle(fontSize: 13)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _goldLight,
              side: BorderSide(color: _goldPrimary.withOpacity(0.5)),
              backgroundColor: _cardDark,
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: _openCreateGroupDialog,
            icon: const Icon(Icons.group_add_outlined, size: 18),
            label: const Text('إنشاء مجموعة', style: TextStyle(fontSize: 13)),
          ),
        ),
      ],
    );
  }

  Widget _buildFriendsList() {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'الأصدقاء (اضغط للمراسلة)',
          style: TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .collection('friends')
              .orderBy('createdAt', descending: true)
              .snapshots(),
          builder: (context, snapshot) {
            final docs = (snapshot.data?.docs ?? []).where((doc) {
              if (_searchQuery.isEmpty) return true;
              final d = doc.data();
              return (d['name'] ?? '').toString().contains(_searchQuery) ||
                  (d['kiroId'] ?? '')
                      .toString()
                      .toLowerCase()
                      .contains(_searchQuery.toLowerCase());
            }).toList();

            if (docs.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _cardDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                ),
                child: const Text(
                  'لا يوجد أصدقاء بعد. أضف صديقاً لبدء المراسلة.',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                ),
              );
            }

            return SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: docs.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, index) {
                  final d = docs[index].data();
                  final name = (d['name'] ?? 'صديق').toString();
                  final kiroId = (d['kiroId'] ?? '#KR-000000').toString();
                  final chatId = (d['chatId'] ??
                          _buildDirectChatId(uid, '${name}_$index'))
                      .toString();

                  return GestureDetector(
                    onTap: () => _openChat(
                      chatId: chatId,
                      peerName: name,
                      peerIdLabel: kiroId,
                    ),
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: _cardDark,
                          child: Text(
                            name.isNotEmpty ? name[0] : 'ص',
                            style: const TextStyle(
                              color: _goldLight,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          name,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildChatsList({required bool groupsOnly}) {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          groupsOnly ? 'المجموعات' : 'المحادثات والمجموعات',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>>(
          stream: FirebaseFirestore.instance
              .collection('chats')
              .where('participants', arrayContains: currentUid)
              .snapshots(),
          builder: (context, snapshot) {
            final docs = (snapshot.data?.docs ?? []).where((doc) {
              final d = doc.data();
              if (groupsOnly && d['isGroup'] != true) return false;
              if (_searchQuery.isEmpty) return true;
              return (d['title'] ?? '').toString().contains(_searchQuery);
            }).toList();

            if (docs.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _cardDark,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _cardBorder),
                ),
                child: Text(
                  groupsOnly
                      ? 'لا توجد مجموعات بعد. اضغط على "إنشاء مجموعة" للبدء.'
                      : 'لا توجد محادثات أو مجموعات بعد.',
                  style: const TextStyle(color: _textSecondary, fontSize: 13),
                ),
              );
            }

            return Column(
              children: docs.map((doc) {
                final data = doc.data();
                final title = (data['title'] ?? 'محادثة').toString();
                final isGroup = data['isGroup'] == true;
                final lastMessage = (data['lastMessage'] ?? '').toString();

                return GestureDetector(
                  onTap: () => _openChat(
                    chatId: doc.id,
                    peerName: title,
                    peerIdLabel: isGroup ? 'مجموعة' : 'دردشة مباشرة',
                  ),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isGroup
                              ? Icons.groups_rounded
                              : Icons.chat_bubble_outline_rounded,
                          color: _goldPrimary,
                          size: 26,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (lastMessage.isNotEmpty)
                                Text(
                                  lastMessage,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: _textSecondary,
                                    fontSize: 12.5,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildBottomNavBar() {
    final items = [
      {'icon': Icons.home_rounded, 'label': 'الرئيسية'},
      {'icon': Icons.chat_bubble_outline_rounded, 'label': 'الدردشات'},
      {'icon': Icons.groups_outlined, 'label': 'المجموعات'},
      {'icon': Icons.person_outline_rounded, 'label': 'الأصدقاء'},
      {'icon': Icons.more_horiz_rounded, 'label': 'المزيد'},
    ];

    return Container(
      decoration: BoxDecoration(
        color: _bgDark,
        border: Border(
          top: BorderSide(color: _goldPrimary.withOpacity(0.28), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              final bool isSelected = _selectedIndex == index;
              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (index == 4) {
                      _showMoreMenu();
                    } else {
                      setState(() => _selectedIndex = index);
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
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
                        color: isSelected
                            ? _goldLight
                            : _goldPrimary.withOpacity(0.25),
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
                            fontSize: 11,
                            fontWeight:
                                isSelected ? FontWeight.w800 : FontWeight.w500,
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
