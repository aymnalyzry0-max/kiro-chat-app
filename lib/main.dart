import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // إضافة مهلة 10 ثوانٍ لمنع التعليق إذا كان الإنترنت ضعيفاً
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'AIzaSyBZ71rHskTpH7O5fPGHh3CPsFc7ICZBjqI',
        appId: '1:125788220549:android:7913704ef3ab193a680dec',
        messagingSenderId: '125788220549',
        projectId: 'kiro-c5e5a',
        storageBucket: 'kiro-c5e5a.firebasestorage.app',
      ),
    ).timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        throw Exception('انتهت مهلة الاتصال بالسيرفر. تأكد من الإنترنت.');
      },
    );
  } catch (e) {
    // إذا فشل الاتصال، تظهر هذه الشاشة بدلاً من التعليق
    runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Text(
              'خطأ: $e',
              style: const TextStyle(color: Colors.red, fontSize: 18),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    ));
    return;
  }

  runApp(const KiroApp());
}

class KiroApp extends StatelessWidget {
  const KiroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'كيرو · Kiro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          // تم إزالة كلمة const من هنا لحل مشكلة البناء
          if (snapshot.hasData && snapshot.data != null) {
            return HomeScreen();
          }
          return LoginScreen();
        },
      ),
    );
  }
}
