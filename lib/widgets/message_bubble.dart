import 'package:flutter/material.dart';

class MessageBubble extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isMe;
  final String time;
  final String type;

  const MessageBubble({
    super.key,
    required this.data,
    required this.isMe,
    required this.time,
    required this.type,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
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
            color: isMe ? const Color(0xFFE5B94C).withOpacity(0.45) : Colors.white12,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (type == 'image' && data['imageUrl'] != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  data['imageUrl'],
                  width: 250,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return const SizedBox(
                      width: 250, height: 150,
                      child: Center(child: CircularProgressIndicator(color: Color(0xFFE5B94C))),
                    );
                  },
                ),
              ),
            if (type == 'text')
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(data['text'] ?? '', style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.3)),
              ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '\u2066$time\u2069',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white54, fontSize: 11),
                ),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.done_all_rounded, size: 14, color: Color(0xFFE5B94C)),
                ]
              ],
            ),
          ],
        ),
      ),
    );
  }
}
