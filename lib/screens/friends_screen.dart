import 'package:flutter/material.dart';

class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key});

  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);
  static const Color kCard = Color(0xFF1A1A1A);

  @override
  Widget build(BuildContext context) {
    final friends = [
      {'name': 'أحمد', 'status': 'متصل الآن', 'online': true},
      {'name': 'سارة', 'status': 'آخر ظهور 10 دقائق', 'online': false},
      {'name': 'محمد', 'status': 'متصل الآن', 'online': true},
      {'name': 'نورة', 'status': 'آخر ظهور ساعة', 'online': false},
    ];

    return Scaffold(
      backgroundColor: kBlack,
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('الأصدقاء', style: TextStyle(color: kGold, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        itemCount: friends.length,
        itemBuilder: (_, i) {
          final f = friends[i];
          final online = f['online'] as bool;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: Stack(
                children: [
                  CircleAvatar(radius: 26, backgroundColor: kGold, child: Text((f['name'] as String)[0], style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20))),
                  if (online) Positioned(bottom: 0, right: 0, child: Container(width: 12, height: 12, decoration: BoxDecoration(color: Colors.green, shape: BoxShape.circle, border: Border.all(color: kCard, width: 2)))),
                ],
              ),
              title: Text(f['name'] as String, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text(f['status'] as String, style: TextStyle(color: online ? Colors.green : Colors.white54)),
              trailing: IconButton(icon: const Icon(Icons.chat, color: kGold), onPressed: () {}),
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(backgroundColor: kGold, onPressed: () {}, child: const Icon(Icons.person_add, color: Colors.black)),
    );
  }
}
