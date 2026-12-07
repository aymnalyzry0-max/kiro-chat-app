import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  final List<Map<String, String>> friends = const [
    {"name": "سارة", "status": "متصل الآن"},
    {"name": "خالد", "status": "متصل الآن"},
    {"name": "ليلى", "status": "منذ 5 د"},
    {"name": "أحمد", "status": "متصل الآن"},
    {"name": "نور", "status": "منذ ساعة"},
  ];

  final List<Map<String, String>> groups = const [
    {"name": "مجموعة العمل - مشروع 2024", "info": "12 عضو • 3 رسائل جديدة"},
    {"name": "مجموعة العائلة", "info": "7 أعضاء • لا رسائل جديدة"},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("KIRO", style: TextStyle(color: Color(0xFFD4AF37), fontWeight: FontWeight.bold, letterSpacing: 3)),
            Text("معرف كيرو: #KR-784029", style: TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.more_horiz, color: Color(0xFFD4AF37)),
            onPressed: () => _showMore(context),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          TextField(
            decoration: InputDecoration(
              hintText: "بحث في كيرو، الأصدقاء، المجموعات...",
              hintStyle: TextStyle(color: Colors.grey),
              prefixIcon: Icon(Icons.search, color: Color(0xFFD4AF37)),
              filled: true,
              fillColor: Color(0xFF1A1A1A),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
            ),
          ),
          SizedBox(height: 20),
          Text("القصص", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 10),
          SizedBox(
            height: 80,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _story("أضف قصة +", true),
                ...friends.map((f) => _story(f["name"]!, false)),
              ],
            ),
          ),
          SizedBox(height: 20),
          Text("نشط الآن", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ...friends.map((f) => ListTile(
            leading: CircleAvatar(backgroundColor: Color(0xFFD4AF37), child: Text(f["name"]![0], style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold))),
            title: Text(f["name"]!, style: TextStyle(color: Colors.white)),
            subtitle: Text(f["status"]!, style: TextStyle(color: Colors.green)),
            trailing: Icon(Icons.chat_bubble, color: Color(0xFFD4AF37)),
          )),
          SizedBox(height: 20),
          Text("مجموعاتك", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
          ...groups.map((g) => Card(
            color: Color(0xFF1A1A1A),
            child: ListTile(
              leading: CircleAvatar(backgroundColor: Color(0xFFD4AF37), child: Icon(Icons.group, color: Colors.black)),
              title: Text(g["name"]!, style: TextStyle(color: Colors.white)),
              subtitle: Text(g["info"]!, style: TextStyle(color: Colors.grey)),
            ),
          )),
        ],
      ),
    );
  }

  Widget _story(String name, bool isAdd) {
    return Padding(
      padding: EdgeInsets.only(left: 8),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(3),
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Color(0xFFD4AF37), width: 2)),
            child: CircleAvatar(radius: 25, backgroundColor: isAdd ? Color(0xFFD4AF37) : Colors.grey[800], child: Text(isAdd ? "+" : name[0], style: TextStyle(color: Colors.black, fontSize: 20))),
          ),
          SizedBox(height: 4),
          Text(name, style: TextStyle(color: Colors.white, fontSize: 11)),
        ],
      ),
    );
  }

  void _showMore(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Color(0xFF1A1A1A),
      builder: (c) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(leading: Icon(Icons.settings, color: Color(0xFFD4AF37)), title: Text("الإعدادات", style: TextStyle(color: Colors.white)), onTap: () {}),
          ListTile(leading: Icon(Icons.person, color: Color(0xFFD4AF37)), title: Text("الملف الشخصي", style: TextStyle(color: Colors.white)), onTap: () {}),
          ListTile(leading: Icon(Icons.logout, color: Colors.red), title: Text("تسجيل الخروج", style: TextStyle(color: Colors.red)), onTap: () {}),
        ],
      ),
    );
  }
}
