import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);
  static const Color kCard = Color(0xFF1A1A1A);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBlack,
      appBar: AppBar(
        backgroundColor: const Color(0xFF111111),
        title: const Text('الاعدادات', style: TextStyle(color: kGold, fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
            child: const Row(
              children: [
                CircleAvatar(radius: 30, backgroundColor: kGold, child: Text('A', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 24))),
                SizedBox(width: 12),
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('أيمن', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                  Text('@aym.1867', style: TextStyle(color: Colors.white54)),
                ]),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _tile(Icons.person, 'الملف الشخصي'),
          _tile(Icons.notifications, 'الاشعارات'),
          _tile(Icons.lock, 'الخصوصية'),
          _tile(Icons.palette, 'المظهر - أسود وذهبي'),
          _tile(Icons.help, 'المساعدة'),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(color: Colors.red.withOpacity(0.15), borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
              onTap: () {},
            ),
          ),
        ],
      ),
    );
  }

  static Widget _tile(IconData icon, String title) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        leading: Icon(icon, color: kGold),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
        onTap: () {},
      ),
    );
  }
}
