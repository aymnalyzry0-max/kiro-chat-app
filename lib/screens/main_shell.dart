import 'package:flutter/material.dart';
import 'home_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> with SingleTickerProviderStateMixin {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const Center(child: Text("الدردشات - قريباً", style: TextStyle(color: Colors.white, fontSize: 20))),
    const Center(child: Text("الأصدقاء - قريباً", style: TextStyle(color: Colors.white, fontSize: 20))),
    const Center(child: Text("القصص - قريباً", style: TextStyle(color: Colors.white, fontSize: 20))),
    const Center(child: Text("الإعدادات - قريباً", style: TextStyle(color: Colors.white, fontSize: 20))),
  ];

  final List<String> _titles = ["الرئيسية", "الدردشات", "الأصدقاء", "القصص", "الإعدادات"];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0.1, 0), end: Offset.zero).animate(animation),
              child: child,
            ),
          );
        },
        child: _screens[_currentIndex],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Color(0xFF0A0A0A),
          border: Border(top: BorderSide(color: Color(0xFFD4AF37), width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() => _currentIndex = index);
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: const Color(0xFF0A0A0A),
          selectedItemColor: const Color(0xFFD4AF37),
          unselectedItemColor: Colors.grey,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          items: const [
            BottomNavigationBarItem(icon: Icon(Icons.home), label: "الرئيسية"),
            BottomNavigationBarItem(icon: Icon(Icons.chat_bubble), label: "الدردشات"),
            BottomNavigationBarItem(icon: Icon(Icons.people), label: "الأصدقاء"),
            BottomNavigationBarItem(icon: Icon(Icons.circle), label: "القصص"),
            BottomNavigationBarItem(icon: Icon(Icons.settings), label: "الإعدادات"),
          ],
        ),
      ),
    );
  }
}
