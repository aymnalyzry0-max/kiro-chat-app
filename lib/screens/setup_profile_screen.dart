import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'home_screen.dart';

class SetupProfileScreen extends StatefulWidget {
  const SetupProfileScreen({super.key});

  @override
  State<SetupProfileScreen> createState() => _SetupProfileScreenState();
}

class _SetupProfileScreenState extends State<SetupProfileScreen> {
  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _gold = Color(0xFFE5B84B);

  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  String? _avatarBase64;
  String? _generatedKiroId;
  bool _loading = false;

  Future<void> _pickAvatar() async {
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 40,
      maxWidth: 400,
      maxHeight: 400,
    );
    if (x == null) return;
    final bytes = await File(x.path).readAsBytes();
    setState(() => _avatarBase64 = base64Encode(bytes));
  }

  Future<String> _generateUniqueKiroId() async {
    final random = Random();
    for (int attempt = 0; attempt < 20; attempt++) {
      final rest = List.generate(7, (_) => random.nextInt(10)).join();
      final formatted = '777$rest';
      final q = await FirebaseFirestore.instance
          .collection('users')
          .where('kiroId', isEqualTo: formatted)
          .limit(1)
          .get();
      if (q.docs.isEmpty) return formatted;
    }
    final rest = List.generate(7, (_) => random.nextInt(10)).join();
    return '777$rest';
  }

  Future<void> _getKiroId() async {
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب اسمك أولاً')),
      );
      return;
    }
    setState(() => _loading = true);
    try {
      final id = await _generateUniqueKiroId();
      setState(() => _generatedKiroId = id);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveAndContinue() async {
    if (_generatedKiroId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اضغط "الحصول على Kiro ID" أولاً')),
      );
      return;
    }
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اكتب اسمك')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await user.updateDisplayName(name);

      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'name': name,
        'bio': _bioController.text.trim(),
        'kiroId': _generatedKiroId,
        'avatarBase64': _avatarBase64,
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const SizedBox(height: 20),
                const Text(
                  'إعداد الملف الشخصي',
                  style: TextStyle(color: _gold, fontSize: 24, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 24),

                GestureDetector(
                  onTap: _pickAvatar,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 55,
                        backgroundColor: _gold,
                        backgroundImage: _avatarBase64 != null
                            ? MemoryImage(base64Decode(_avatarBase64!))
                            : null,
                        child: _avatarBase64 == null
                            ? const Icon(Icons.person, size: 60, color: _bgDark)
                            : null,
                      ),
                      Container(
                        decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
                        padding: const EdgeInsets.all(6),
                        child: const Icon(Icons.camera_alt, size: 18, color: _bgDark),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text('اضغط لتغيير الصورة', style: TextStyle(color: Colors.white54, fontSize: 12)),
                const SizedBox(height: 20),

                TextField(
                  controller: _nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: 'الاسم',
                    labelStyle: const TextStyle(color: _gold),
                    prefixIcon: const Icon(Icons.person_outline, color: _gold),
                    filled: true,
                    fillColor: _cardDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 14),

                TextField(
                  controller: _bioController,
                  style: const TextStyle(color: Colors.white),
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'نبذة / حالة',
                    labelStyle: const TextStyle(color: _gold),
                    prefixIcon: const Icon(Icons.info_outline, color: _gold),
                    filled: true,
                    fillColor: _cardDark,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _getKiroId,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1E2230),
                      foregroundColor: _gold,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      side: BorderSide(color: _gold.withOpacity(0.5)),
                    ),
                    icon: const Icon(Icons.tag),
                    label: const Text('الحصول على Kiro ID'),
                  ),
                ),

                if (_generatedKiroId != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _gold, width: 2),
                    ),
                    child: Column(
                      children: [
                        const Text('Kiro ID الخاص بك:', style: TextStyle(color: Colors.white70)),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _generatedKiroId!,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                color: _gold,
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.5,
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              icon: const Icon(Icons.copy, color: _gold),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: _generatedKiroId!));
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('تم نسخ Kiro ID ✅')),
                                );
                              },
                            ),
                          ],
                        ),
                        const Text(
                          'احفظه جيداً — أصدقاؤك يستخدمونه لإضافتك',
                          style: TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _loading ? null : _saveAndContinue,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _gold,
                      foregroundColor: _bgDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _loading
                        ? const CircularProgressIndicator(color: _bgDark)
                        : const Text('حفظ ومتابعة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
