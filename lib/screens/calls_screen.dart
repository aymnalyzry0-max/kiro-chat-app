import 'package:flutter/material.dart';

class CallsScreen extends StatelessWidget {
  const CallsScreen({super.key});

  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);
  static const Color kCard = Color(0xFF1A1A1A);

  @override
  Widget build(BuildContext context) {
    final calls = [
      {'name': 'أحمد', 'type': 'مكالمة صوتية', 'time': 'اليوم 2:30 م', 'missed': false},
      {'name': 'سارة', 'type': 'مكالمة فيديو', 'time': 'اليوم 11:00 ص', 'missed': true},
      {'name': 'محمد', 'type': 'مكالمة صوتية', 'time': 'أمس 9:15 م', 'missed': false},
    ];

    return Scaffold(
      backgroundColor: kBlack,
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('المكالمات', style: TextStyle(color: kGold, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        itemCount: calls.length,
        itemBuilder: (_, i) {
          final c = calls[i];
          final missed = c['missed'] as bool;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: CircleAvatar(radius: 26, backgroundColor: kGold, child: Text((c['name'] as String)[0], style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20))),
              title: Text(c['name'] as String, style: TextStyle(color: missed ? Colors.red : Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text('${c['type']} • ${c['time']}', style: const TextStyle(color: Colors.white54)),
              trailing: Icon(c['type'] == 'مكالمة فيديو' ? Icons.videocam : Icons.call, color: kGold),
              onTap: () {},
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(backgroundColor: kGold, onPressed: () {}, child: const Icon(Icons.call, color: Colors.black)),
    );
  }
}
