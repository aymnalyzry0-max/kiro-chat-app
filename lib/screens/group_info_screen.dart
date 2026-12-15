import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/group_service.dart';
import '../widgets/group_member_tile.dart';

class GroupInfoScreen extends StatefulWidget {
  final String chatId;
  const GroupInfoScreen({super.key, required this.chatId});

  @override
  State<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends State<GroupInfoScreen> {
  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _gold = Color(0xFFE5B84B);

  Future<void> _rename(String currentTitle) async {
    final ctrl = TextEditingController(text: currentTitle);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _cardDark,
          title: const Text('تغيير اسم المجموعة', style: TextStyle(color: _gold)),
          content: TextField(
            controller: ctrl,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(hintText: 'الاسم الجديد'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _bgDark),
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (newTitle != null && newTitle.isNotEmpty) {
      await GroupService.rename(widget.chatId, newTitle);
    }
  }

  Future<void> _addMember() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _cardDark,
          title: const Text('إضافة عضو', style: TextStyle(color: _gold)),
          content: TextField(
            controller: ctrl,
            textDirection: TextDirection.ltr,
            style: const TextStyle(color: Colors.white),
            decoration: const InputDecoration(hintText: 'مثال: KR-784029 أو 784029'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _bgDark),
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('إضافة'),
            ),
          ],
        ),
      ),
    );

    if (code == null || code.isEmpty) return;

    final uid = await GroupService.findUserByKiroCode(code);
    if (uid == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لم يتم العثور على المستخدم')));
      }
      return;
    }

    await GroupService.addMember(widget.chatId, uid);
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          title: const Text('إعدادات المجموعة'),
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: GroupService.roomStream(widget.chatId),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: _gold));
            }

            final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
            final title = (data['title'] ?? 'مجموعة').toString();
            final ownerId = data['ownerId'] as String?;
            final admins = List<String>.from(data['admins'] ?? []);
            final participants = List<String>.from(data['participants'] ?? []);
            final canManage = GroupService.isAdmin(data, myUid);

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _cardDark,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(radius: 28, backgroundColor: _gold, child: Icon(Icons.groups, color: _bgDark, size: 30)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                            Text('${participants.length} عضو', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ),
                      ),
                      if (canManage)
                        IconButton(
                          icon: const Icon(Icons.edit, color: _gold),
                          onPressed: () => _rename(title),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (canManage)
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: _gold, foregroundColor: _bgDark),
                    onPressed: _addMember,
                    icon: const Icon(Icons.person_add),
                    label: const Text('إضافة عضو بـ Kiro ID'),
                  ),
                const SizedBox(height: 16),
                const Text('الأعضاء', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                ...participants.map((uid) {
                  final isOwner = uid == ownerId;
                  final isAdminMember = admins.contains(uid) || isOwner;
                  final isMe = uid == myUid;

                  return FutureBuilder<String>(
                    future: GroupService.getUserName(uid),
                    builder: (context, snap) {
                      final name = snap.data ?? '...';
                      return GroupMemberTile(
                        name: name,
                        role: isOwner ? 'المالك' : (isAdminMember ? 'مشرف' : 'عضو'),
                        isAdmin: isAdminMember,
                        isOwner: isOwner,
                        isMe: isMe,
                        onToggleAdmin: () {
                          if (isAdminMember) {
                            GroupService.demote(widget.chatId, uid);
                          } else {
                            GroupService.promote(widget.chatId, uid);
                          }
                        },
                        onRemove: () => GroupService.removeMember(widget.chatId, uid),
                      );
                    },
                  );
                }),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.redAccent,
                    side: const BorderSide(color: Colors.redAccent),
                  ),
                  onPressed: () async {
                    await GroupService.leave(
                      widget.chatId,
                      myUid: myUid ?? '',
                      participants: participants,
                      ownerId: ownerId,
                    );
                    if (mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.exit_to_app),
                  label: const Text('مغادرة المجموعة'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
