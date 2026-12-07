import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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

  Future<void> _openAddStoryDialog() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final TextEditingController storyController = TextEditingController();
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
              'إضافة قصة',
              style: TextStyle(color: _goldLight, fontWeight: FontWeight.bold),
            ),
            content: TextField(
              controller: storyController,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'اكتب نص قصتك أو حالتك الآن...',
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
                        final content = storyController.text.trim();
                        if (content.isEmpty) return;

                        setDialogState(() => isSaving = true);
                        try {
                          await FirebaseFirestore.instance
                              .collection('stories')
                              .add({
                            'authorId': user.uid,
                            'authorKiroId': _kiroId,
                            'text': content,
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          setDialogState(() => isSaving = false);
                          if (ctx.mounted) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                backgroundColor: _bgDark,
                                content: Text(
                                  'تعذر نشر القصة: $e',
                                  style: const TextStyle(color: Colors.redAccent),
                                ),
                              ),
                            );
                          }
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
                    : const Text('نشر'),
              ),
            ],
          ),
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
                leading: const Icon(Icons.person_outline, color: _goldPrimary),
                title: const Text('الملف الشخصي', style: TextStyle(color: Colors.white)),
                subtitle: Text('معرفك: $_kiroId', style: const TextStyle(color: _textSecondary)),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.settings_outlined, color: _goldPrimary),
                title: const Text('الإعدادات والخصوصية', style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(context),
              ),
              const Divider(color: Colors.white12),
              ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.redAccent)),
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
                const SizedBox(height: 16),
                _buildSearchBar(),
                const SizedBox(height: 22),

                // قسم إضافة قصة + الهستوري فوق صورة الهستوري
                _buildAddStoryBar(),
                const SizedBox(height: 14),
                _buildHistoryAboveStoryImageSection(),
                const SizedBox(height: 22),

                // قسم نشط الآن (حقيقي من Firestore)
                const Text(
                  'نشط الآن',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                _buildRealUsersSection(),
                const SizedBox(height: 22),

                // قسم مجموعاتك (حقيقي من Firestore)
                const Text(
                  'مجموعاتك',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 10),
                _buildRealGroupsSection(),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildBottomNavBar(),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(colors: [_goldLight, _goldPrimary]),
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
                  onPressed: () {},
                  icon: const Icon(Icons.notifications_none_rounded, color: _goldLight),
                ),
                IconButton(
                  onPressed: _showMoreMenu,
                  icon: const Icon(Icons.more_horiz, color: _goldLight, size: 28),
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
          hintText: 'بحث في كيرو، الأصدقاء، المجموعات...',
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

  Widget _buildAddStoryBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'الهستوري والقصص',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        InkWell(
          onTap: _openAddStoryDialog,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_goldLight, _goldPrimary]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_circle_outline, size: 17, color: _bgDark),
                SizedBox(width: 5),
                Text(
                  'إضافة قصة',
                  style: TextStyle(
                    color: _bgDark,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryAboveStoryImageSection() {
    return StreamBuilder<QuerySnapshot>>(
      stream: FirebaseFirestore.instance
          .collection('stories')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final latestStory = docs.isNotEmpty ? docs.first.data() : null;

        return Container(
          decoration: BoxDecoration(
            color: _cardDark,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _goldPrimary.withOpacity(0.35)),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // الهستوري يظهر في الأعلى فوق صورة الهستوري
              const Row(
                children: [
                  Icon(Icons.history_rounded, color: _goldPrimary, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'الهستوري',
                    style: TextStyle(
                      color: _goldLight,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                latestStory != null
                    ? (latestStory['text'] ?? '').toString()
                    : 'لا توجد قصص في الهستوري بعد. اضغط على "إضافة قصة" لبدء أول قصة.',
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
              ),
              if (latestStory != null) ...[
                const SizedBox(height: 4),
                Text(
                  'بواسطة: ${(latestStory['authorKiroId'] ?? _kiroId).toString()}',
                  style: const TextStyle(color: _textSecondary, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 12),

              // صورة الهستوري أسفل نص الهستوري مباشرة
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 120,
                  width: double.infinity,
                  color: _bgDark,
                  child: Image.asset(
                    'assets/bg.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                      child: Icon(
                        Icons.auto_stories_outlined,
                        color: _goldPrimary,
                        size: 36,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRealUsersSection() {
    return StreamBuilder<QuerySnapshot>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, snapshot) {
        final docs = (snapshot.data?.docs ?? []).where((doc) {
          if (_searchQuery.isEmpty) return true;
          final data = doc.data();
          final name = (data['name'] ?? '').toString();
          final kiroId = (data['kiroId'] ?? '').toString();
          return name.contains(_searchQuery) ||
              kiroId.toLowerCase().contains(_searchQuery.toLowerCase());
        }).toList();

        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cardBorder),
            ),
            child: const Text(
              'لا يوجد مستخدمون نشطون ظاهرون حالياً.',
              style: TextStyle(color: _textSecondary, fontSize: 13),
            ),
          );
        }

        return SizedBox(
          height: 88,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final data = docs[index].data();
              final name = (data['name'] ?? 'مستخدم').toString();
              return Column(
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: _cardDark,
                        child: Text(
                          name.isNotEmpty ? name[0] : 'م',
                          style: const TextStyle(
                            color: _goldLight,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 1,
                        left: 1,
                        child: Container(
                          width: 13,
                          height: 13,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            shape: BoxShape.circle,
                            border: Border.all(color: _bgDark, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildRealGroupsSection() {
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<QuerySnapshot>>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('participants', arrayContains: currentUid)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _cardDark,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _cardBorder),
            ),
            child: const Text(
              'لا توجد مجموعات أو محادثات بعد.',
              style: TextStyle(color: _textSecondary, fontSize: 13),
            ),
          );
        }

        return Column(
          children: docs.map((doc) {
            final data = doc.data();
            final title = (data['title'] ?? 'محادثة').toString();
            final lastMessage = (data['lastMessage'] ?? '').toString();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _cardBorder),
              ),
              child: Row(
                children: [
                  const Icon(Icons.groups_rounded, color: _goldPrimary, size: 26),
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
            );
          }).toList(),
        );
      },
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
      decoration: const BoxDecoration(
        color: _cardDark,
        border: Border(top: BorderSide(color: _cardBorder)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: List.generate(items.length, (index) {
          final isSelected = _selectedIndex == index;
          return GestureDetector(
            onTap: () {
              if (index == 4) {
                _showMoreMenu();
              } else {
                setState(() => _selectedIndex = index);
              }
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  items[index]['icon'] as IconData,
                  color: isSelected ? _goldLight : _textSecondary,
                  size: 25,
                ),
                const SizedBox(height: 4),
                Text(
                  items[index]['label'] as String,
                  style: TextStyle(
                    color: isSelected ? _goldLight : _textSecondary,
                    fontSize: 11.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}
