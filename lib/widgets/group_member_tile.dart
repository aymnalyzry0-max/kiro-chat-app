import 'package:flutter/material.dart';

class GroupMemberTile extends StatelessWidget {
  final String name;
  final String role; // المالك / مشرف / عضو
  final bool isAdmin;
  final bool isOwner;
  final bool isMe;
  final VoidCallback? onToggleAdmin;
  final VoidCallback? onRemove;

  const GroupMemberTile({
    super.key,
    required this.name,
    required this.role,
    required this.isAdmin,
    required this.isOwner,
    required this.isMe,
    this.onToggleAdmin,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final canManage = !isOwner && !isMe;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF151821),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE5B84B),
          child: Text(
            name.isNotEmpty ? name[0] : '?',
            style: const TextStyle(color: Color(0xFF0B0C10)),
          ),
        ),
        title: Text(
          isMe ? '$name (أنت)' : name,
          style: const TextStyle(color: Colors.white),
        ),
        subtitle: Text(
          role,
          style: TextStyle(
            color: isAdmin ? const Color(0xFFE5B84B) : Colors.white54,
            fontSize: 12,
          ),
        ),
        trailing: canManage
            ? PopupMenuButton<String>(
                onSelected: (val) {
                  if (val == 'admin') onToggleAdmin?.call();
                  if (val == 'remove') onRemove?.call();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'admin',
                    child: Text(
                      isAdmin ? 'تنزيل من الإشراف' : 'ترقية لمشرف',
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'remove',
                    child: Text('إزالة من المجموعة', style: TextStyle(color: Colors.redAccent)),
                  ),
                ],
              )
            : null,
      ),
    );
  }
}
