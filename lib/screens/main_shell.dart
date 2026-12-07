import 'package:flutter/material.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  static const Color kGold = Color(0xFFD4AF37);
  static const Color kBlack = Color(0xFF0A0A0A);

  final List<Widget> _pages = const [
    HomeScreen(), // المحادثات
    Center(child: Text('القروبات - قريباً', style: TextStyle(color: Colors.white))),
    Center(child: Text('الأصدقاء - قريباً', style: TextStyle(color: Colors.white))),
    Center(child: Text('المكالمات - قريباً', style: TextStyle(color: Colors.white))),
    Center(child: Text('الاعدادات - قريباً', style: TextStyle(color: Colors.white))),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBlack,
      body: _pages[_index],
      bottomNavigationBar: BottomNavigationBar(
        backgroundColor: const Color(0xFF111111),
        selectedItemColor: kGold,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        currentIndex: _index,
        onTap: (i) => setState(() => _index = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: 'محادثات'),
          BottomNavigationBarItem(icon: Icon(Icons.group), label: 'قروبات'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'أصدقاء'),
          BottomNavigationBarItem(icon: Icon(Icons.call), label: 'مكالمات'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'اعدادات'),
        ],
      ),
    );
  }
}
