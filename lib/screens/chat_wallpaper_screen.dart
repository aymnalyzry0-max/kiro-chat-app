import 'dart:io';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class ChatWallpaperScreen extends StatefulWidget {
  final String chatId;
  const ChatWallpaperScreen({super.key, required this.chatId});

  @override
  State<ChatWallpaperScreen> createState() => _ChatWallpaperScreenState();
}

class _ChatWallpaperScreenState extends State<ChatWallpaperScreen> {
  int _selectedIndex = 0;
  String? _customImagePath;
  final ImagePicker _picker = ImagePicker();
  
  final List<Color> _colors = [
    const Color(0xFF0E0E10),
    const Color(0xFF1E2A38),
    const Color(0xFF1E2A24),
    const Color(0xFF2A1E2A),
  ];

  @override
  void initState() {
    super.initState();
    _loadWallpaper();
  }

  Future<void> _loadWallpaper() async {
    final prefs = await SharedPreferences.getInstance();
    final index = prefs.getInt('wallpaper_${widget.chatId}') ?? 0;
    final imgPath = prefs.getString('wallpaper_img_${widget.chatId}');
    if (mounted) {
      setState(() {
        _selectedIndex = index;
        _customImagePath = imgPath;
      });
    }
  }

  Future<void> _pickImage() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 70);
    if (image == null) return;

    final directory = await getApplicationDocumentsDirectory();
    final fileName = 'wallpaper_${widget.chatId}_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final savedImage = await File(image.path).copy('${directory.path}/$fileName');

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('wallpaper_img_${widget.chatId}', savedImage.path);
    await prefs.setInt('wallpaper_${widget.chatId}', -1);

    if (mounted) {
      setState(() {
        _customImagePath = savedImage.path;
        _selectedIndex = -1;
      });
      Navigator.pop(context, savedImage.path);
    }
  }

  Future<void> _saveColor(int index) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('wallpaper_${widget.chatId}', index);
    await prefs.remove('wallpaper_img_${widget.chatId}');
    
    if (mounted) {
      setState(() {
        _selectedIndex = index;
        _customImagePath = null;
      });
      Navigator.pop(context, null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E10),
        appBar: AppBar(
          title: const Text('خلفية المحادثة', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF16161A),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image),
                  label: const Text('اختيار صورة من المعرض'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE5B84B),
                    foregroundColor: const Color(0xFF0E0E10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ),
            if (_customImagePath != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Container(
                  height: 100,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE5B84B), width: 3),
                    image: DecorationImage(
                      image: FileImage(File(_customImagePath!)),
                      fit: BoxFit.cover,
                    ),
                  ),
                  child: const Center(
                    child: Icon(Icons.check_circle, color: Color(0xFFE5B84B), size: 40),
                  ),
                ),
              ),
            const Divider(color: Colors.white24, height: 32),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: _colors.length,
                itemBuilder: (context, index) {
                  final isSelected = _selectedIndex == index;
                  return GestureDetector(
                    onTap: () => _saveColor(index),
                    child: Container(
                      decoration: BoxDecoration(
                        color: _colors[index],
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected ? const Color(0xFFE5B84B) : Colors.white12,
                          width: isSelected ? 3 : 1,
                        ),
                      ),
                      child: isSelected
                          ? const Center(child: Icon(Icons.check_circle, color: Color(0xFFE5B84B), size: 40))
                          : null,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
