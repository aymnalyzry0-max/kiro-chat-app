import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _gold = Color(0xFFE5B84B);

  final _nameController = TextEditingController();
  final _bioController = TextEditingController();
  final _picker = ImagePicker();

  String _kiroId = '';
  String? _avatarBase64;
  String? _coverBase64;
  bool _darkMode = true;
  bool _notificationsEnabled = true;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
    _loadPreferences();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  String _generateKiroId(String uid) {
    if (uid.length >= 7) {
      return '777${uid.substring(uid.length - 7).toUpperCase()}';
    }
    return '7770000000';
  }

  Future<void> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _kiroId = _generateKiroId(user.uid);

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = doc.data() ?? {};

    if (mounted) {
      setState(() {
        _nameController.text = (data['name'] ?? user.displayName ?? '').toString();
        _bioController.text = (data['bio'] ?? '').toString();
        _avatarBase64 = data['avatarBase64']?.toString();
        _coverBase64 = data['coverBase64']?.toString();
        final storedKiroId = (data['kiroId'] ?? '').toString().trim();
        if (storedKiroId.isNotEmpty) _kiroId = storedKiroId;
      });
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _darkMode = prefs.getBool('dark_mode') ?? true;
        _notificationsEnabled = prefs.getBool('notifications_enabled') ?? true;
      });
    }
  }

  Future<void> _pickAvatar() async {
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 40,
      maxWidth: 400,
      maxHeight: 400,
    );
    if (x == null) return;

    final bytes = await File(x.path).readAsBytes();
    final b64 = base64Encode(bytes);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({
      'avatarBase64': b64,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (mounted) {
      setState(() => _avatarBase64 = b64);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث الصورة الشخصية ✅')),
      );
    }
  }

  Future<void> _pickCover() async {
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 30,
      maxWidth: 800,
      maxHeight: 800,
    );
    if (x == null) return;

    final bytes = await File(x.path).readAsBytes();
    final b64 = base64Encode(bytes);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .set({
      'coverBase64': b64,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    if (mounted) {
      setState(() => _coverBase64 = b64);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تحديث خلفية الحساب ✅')),
      );
    }
  }

  Future<void> _saveProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الاسم لا يمكن أن يكون فارغاً'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await user.updateDisplayName(name);

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'name': name,
        'bio': _bioController.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ البيانات ✅')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyKiroId() async {
    await Clipboard.setData(ClipboardData(text: _kiroId));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تم نسخ Kiro ID: $_kiroId')),
      );
    }
  }

  Future<void> _toggleDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('dark_mode', value);
    if (mounted) setState(() => _darkMode = value);
  }

  Future<void> _toggleNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notifications_enabled', value);
    if (mounted) setState(() => _notificationsEnabled = value);
  }

  Future<void> _signOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: _cardDark,
          title: const Text('تسجيل الخروج', style: TextStyle(color: _gold)),
          content: const Text('هل أنت متأكد من تسجيل الخروج؟', style: TextStyle(color: Colors.white70)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('تسجيل الخروج'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          title: const Text('الإعدادات'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Cover
            Container(
              height: 170,
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _gold.withOpacity(0.3)),
                image: _coverBase64 != null
                    ? DecorationImage(
                        image: MemoryImage(base64Decode(_coverBase64!)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: Stack(
                children: [
                  if (_coverBase64 == null)
                    const Center(
                      child: Text('لا توجد خلفية', style: TextStyle(color: Colors.white54)),
                    ),
                  Positioned(
                    bottom: 8,
                    right: 8,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _gold,
                        foregroundColor: _bgDark,
                      ),
                      onPressed: _pickCover,
                      icon: const Icon(Icons.image, size: 18),
                      label: const Text('تغيير الخلفية'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Avatar
            Center(
              child: GestureDetector(
                onTap: _pickAvatar,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: _gold,
                      backgroundImage: _avatarBase64 != null
                          ? MemoryImage(base64Decode(_avatarBase64!))
                          : null,
                      child: _avatarBase64 == null
                          ? const Icon(Icons.person, size: 60, color: _bgDark)
                          : null,
                    ),
                    Container(
                      decoration: const BoxDecoration(
                        color: _gold,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(4),
                      child: const Icon(Icons.camera_alt, size: 16, color: _bgDark),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'اضغط لتغيير الصورة',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ),
            const SizedBox(height: 20),

            // الاسم
            TextField(
              controller: _nameController,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                labelText: 'الاسم',
                labelStyle: const TextStyle(color: _gold),
                prefixIcon: const Icon(Icons.person_outline, color: _gold),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _gold),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // النبذة
            TextField(
              controller: _bioController,
              style: const TextStyle(color: Colors.white),
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'الحالة / النبذة',
                hintText: 'متاح، مشغول، أو أي رسالة...',
                hintStyle: const TextStyle(color: Colors.white30),
                labelStyle: const TextStyle(color: _gold),
                prefixIcon: const Icon(Icons.info_outline, color: _gold),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Colors.white24),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _gold),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Kiro ID
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _gold.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.tag, color: _gold),
                  const SizedBox(width: 8),
                  const Text('Kiro ID:', style: TextStyle(color: Colors.white70)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _kiroId,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        color: _gold,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy, color: _gold, size: 20),
                    onPressed: _copyKiroId,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // حفظ
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _loading ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _bgDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _bgDark,
                        ),
                      )
                    : const Text(
                        'حفظ التغييرات',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
              ),
            ),

            const SizedBox(height: 24),

            // إعدادات التطبيق
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Text(
                'إعدادات التطبيق',
                style: TextStyle(
                  color: _gold,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _darkMode,
                    onChanged: _toggleDarkMode,
                    title: const Text('الوضع الداكن', style: TextStyle(color: Colors.white)),
                    secondary: const Icon(Icons.dark_mode, color: _gold),
                    activeColor: _gold, // ← تم التعديل هنا
                  ),
                  const Divider(color: Colors.white12, height: 0),
                  SwitchListTile(
                    value: _notificationsEnabled,
                    onChanged: _toggleNotifications,
                    title: const Text('الإشعارات', style: TextStyle(color: Colors.white)),
                    secondary: const Icon(Icons.notifications, color: _gold),
                    activeColor: _gold, // ← تم التعديل هنا
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // تسجيل الخروج
            Container(
              decoration: BoxDecoration(
                color: _cardDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                leading: const Icon(Icons.logout, color: Colors.redAccent),
                title: const Text('تسجيل الخروج', style: TextStyle(color: Colors.redAccent)),
                onTap: _signOut,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
