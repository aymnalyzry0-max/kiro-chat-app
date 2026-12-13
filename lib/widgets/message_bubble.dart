import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // لنسخ النص

class MessageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMe;
  final String time;
  final String type;
  
  // الدوال التي سنربطها بـ Firebase لاحقاً
  final Function(String emoji)? onReact;
  final VoidCallback? onReply;
  final VoidCallback? onEdit;
  final VoidCallback? onForward;
  final VoidCallback? onStar;
  final bool isStarred;

  const MessageBubble({
    super.key,
    required this.data,
    required this.isMe,
    required this.time,
    required this.type,
    this.onReact,
    this.onReply,
    this.onEdit,
    this.onForward,
    this.onStar,
    this.isStarred = false,
  });

  @override
  Widget build(BuildContext context) {
    final String? repliedText = data['repliedText'];
    final String? reaction = data['reaction'];

    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: GestureDetector(
        onLongPress: () => _showActionMenu(context), // قائمة الخيارات عند الضغط المطول
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: type == 'image' ? const EdgeInsets.all(4) : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          decoration: BoxDecoration(
            color: isMe ? const Color(0xFF1E2230) : const Color(0xFF17181E),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMe ? 4 : 16),
              bottomRight: Radius.circular(isMe ? 16 : 4),
            ),
            border: Border.all(
              color: isStarred 
                  ? const Color(0xFFE5B94C) // إطار ذهبي إذا كانت مميزة
                  : (isMe ? const Color(0xFFE5B94C).withOpacity(0.45) : Colors.white12),
              width: isStarred ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // النجمة
              if (isStarred)
                const Padding(
                  padding: EdgeInsets.only(bottom: 4),
                  child: Icon(Icons.star_rounded, color: Color(0xFFE5B94C), size: 16),
                ),

              // الرد
              if (repliedText != null)
                Container(
                  padding: const EdgeInsets.all(6),
                  margin: const EdgeInsets.only(bottom: 6),
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(6),
                    border: const Border(right: BorderSide(color: Color(0xFFE5B94C), width: 3)),
                  ),
                  child: Text(repliedText, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                ),

              if (type == 'image' && data['imageUrl'] != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(data['imageUrl'], width: 250, fit: BoxFit.cover),
                ),

              if (type == 'text')
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(data['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.3)),
                ),

              if (reaction != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(10)),
                    child: Text(reaction, style: const TextStyle(fontSize: 14)),
                  ),
                ),

              const SizedBox(height: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('\u2066$time\u2069', textDirection: TextDirection.ltr, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    const Icon(Icons.done_all_rounded, size: 14, color: Color(0xFFE5B94C)),
                  ]
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // القائمة المنبثقة
  void _showActionMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF16161A),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // التفاعلات
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: ['❤️', '👍', '😂', '😮', '😢'].map((emoji) {
                  return IconButton(
                    onPressed: () {
                      Navigator.pop(context);
                      if (onReact != null) onReact!(emoji);
                    },
                    icon: Text(emoji, style: const TextStyle(fontSize: 28)),
                  );
                }).toList(),
              ),
              const Divider(color: Colors.white24),
              
              // الشبكة: رد، نسخ، تعديل، تحويل، نجمة
              Wrap(
                spacing: 20,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  _menuItem(Icons.reply_rounded, 'رد', () { Navigator.pop(context); onReply?.call(); }),
                  if (type == 'text') 
                    _menuItem(Icons.copy_rounded, 'نسخ', () { 
                      Navigator.pop(context); 
                      Clipboard.setData(ClipboardData(text: data['text'] ?? ''));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                    }),
                  if (isMe && type == 'text') 
                    _menuItem(Icons.edit_rounded, 'تعديل', () { Navigator.pop(context); onEdit?.call(); }),
                  _menuItem(Icons.forward_rounded, 'تحويل', () { Navigator.pop(context); onForward?.call(); }),
                  _menuItem(isStarred ? Icons.star_rounded : Icons.star_border_rounded, 'تمييز', () { Navigator.pop(context); onStar?.call(); }),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _menuItem(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        children: [
          Icon(icon, color: const Color(0xFFE5B94C), size: 28),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}
