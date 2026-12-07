import 'package:flutter/material.dart';

class ChatsScreen extends StatefulWidget {
  const ChatsScreen({super.key});
  @override
  State<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends State<ChatsScreen> {
  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);
  static const Color kCard = Color(0xFF1A1A1A);
  String search = '';

  final List<Map<String, dynamic>> allChats = [
    {'name': 'أحمد', 'msg': 'هلا وينك؟', 'time': '5:10 م', 'unread': 2, 'online': true},
    {'name': 'سارة', 'msg': 'تمام ارسلت لك الصورة', 'time': '4:45 م', 'unread': 0, 'online': false},
    {'name': 'قروب العائلة', 'msg': 'أمي: بكرة العزومة', 'time': '3:20 م', 'unread': 5, 'online': false},
    {'name': 'محمد', 'msg': 'شفت رسالتك', 'time': 'أمس', 'unread': 0, 'online': true},
  ];

  @override
  Widget build(BuildContext context) {
    final chats = allChats.where((c) => c['name'].toString().contains(search)).toList();
    return Scaffold(
      backgroundColor: kBlack,
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('كيرو', style: TextStyle(color: kGold, fontWeight: FontWeight.bold, fontSize: 24)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => search = v),
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'ابحث برقم أو اسم...',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.search, color: kGold),
                filled: true, fillColor: kCard,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SizedBox(
              width: double.infinity, height: 48,
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, color: Colors.black),
                label: const Text('تراسل برقم بدون حفظ', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(backgroundColor: kGold, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemCount: chats.length,
              itemBuilder: (_, i) {
                final c = chats[i];
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
                  child: ListTile(
                    leading: CircleAvatar(radius: 26, backgroundColor: kGold, child: Text(c['name'][0], style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 20))),
                    title: Text(c['name'], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    subtitle: Text(c['msg'], style: const TextStyle(color: Colors.white54)),
                    trailing: Text(c['time'], style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    onTap: () {},
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(backgroundColor: kGold, onPressed: () {}, child: const Icon(Icons.chat, color: Colors.black)),
    );
  }
}
