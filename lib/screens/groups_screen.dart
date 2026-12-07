import 'package:flutter/material.dart';

class GroupsScreen extends StatelessWidget {
  const GroupsScreen({super.key});

  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);
  static const Color kCard = Color(0xFF1A1A1A);

  @override
  Widget build(BuildContext context) {
    final groups = [
      {'name': 'قروب العائلة', 'members': '12 عضو', 'msg': 'أمي: بكرة العزومة', 'time': '3:20 م'},
      {'name': 'شغل - كيرو', 'members': '8 أعضاء', 'msg': 'أحمد: خلصنا التصميم؟', 'time': '1:10 م'},
      {'name': 'اصحاب الحارة', 'members': '25 عضو', 'msg': 'محمد: اليوم مباراة', 'time': 'أمس'},
    ];

    return Scaffold(
      backgroundColor: kBlack,
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('القروبات', style: TextStyle(color: kGold, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        itemCount: groups.length,
        itemBuilder: (_, i) {
          final g = groups[i];
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: CircleAvatar(radius: 26, backgroundColor: kGold, child: Text(g['name']![0], style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20))),
              title: Text(g['name']!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: Text('${g['msg']} • ${g['members']}', style: const TextStyle(color: Colors.white54)),
              trailing: Text(g['time']!, style: const TextStyle(color: Colors.white38, fontSize: 11)),
              onTap: () {},
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(backgroundColor: kGold, onPressed: () {}, child: const Icon(Icons.group_add, color: Colors.black)),
    );
  }
}
