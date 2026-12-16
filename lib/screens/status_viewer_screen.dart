import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/status_service.dart';

class StatusViewerScreen extends StatefulWidget {
  final QueryDocumentSnapshot statusDoc;
  final List<QueryDocumentSnapshot>? allStories;

  const StatusViewerScreen({
    super.key,
    required this.statusDoc,
    this.allStories,
  });

  @override
  State<StatusViewerScreen> createState() => _StatusViewerScreenState();
}

class _StatusViewerScreenState extends State<StatusViewerScreen> {
  int _currentIndex = 0;
  late List<QueryDocumentSnapshot> _stories;

  @override
  void initState() {
    super.initState();
    _stories = widget.allStories ?? [widget.statusDoc];
    _currentIndex = _stories.indexWhere((s) => s.id == widget.statusDoc.id);
    if (_currentIndex < 0) _currentIndex = 0;
    _markViewedCurrent();
  }

  Future<void> _markViewedCurrent() async {
    if (_currentIndex < _stories.length) {
      await StatusService.markViewed(_stories[_currentIndex].id);
    }
  }

  void _nextStory() {
    if (_currentIndex < _stories.length - 1) {
      setState(() => _currentIndex++);
      _markViewedCurrent();
    } else {
      Navigator.pop(context);
    }
  }

  void _prevStory() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _markViewedCurrent();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stories.isEmpty) return const SizedBox.shrink();
    final data = _stories[_currentIndex].data() as Map<String, dynamic>;
    final imageUrl = data['imageUrl'] ?? '';
    final caption = (data['caption'] ?? '').toString();
    final userName = (data['userName'] ?? 'مستخدم').toString();
    final createdAt = data['createdAt'] as Timestamp?;

    String timeAgo = '';
    if (createdAt != null) {
      final diff = DateTime.now().difference(createdAt.toDate());
      if (diff.inMinutes < 60) timeAgo = 'قبل ${diff.inMinutes} د';
      else if (diff.inHours < 24) timeAgo = 'قبل ${diff.inHours} س';
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapUp: (details) {
          final screenWidth = MediaQuery.of(context).size.width;
          if (details.localPosition.dx < screenWidth / 2) {
            _prevStory();
          } else {
            _nextStory();
          }
        },
        onVerticalDragEnd: (details) {
          if (details.primaryVelocity != null && details.primaryVelocity! > 300) {
            Navigator.pop(context);
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(imageUrl, fit: BoxFit.contain),
            Positioned(
              top: 40,
              left: 10,
              right: 10,
              child: Row(
                children: List.generate(
                  _stories.length,
                  (i) => Expanded(
                    child: Container(
                      height: 3,
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: i <= _currentIndex ? Colors.white : Colors.white30,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 55,
              left: 16,
              right: 60,
              child: Row(
                children: [
                  const CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(0xFFE5B84B),
                    child: Icon(Icons.person, color: Color(0xFF0B0C10), size: 20),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(userName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                        if (timeAgo.isNotEmpty)
                          Text(timeAgo, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 50,
              right: 12,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            if (caption.isNotEmpty)
              Positioned(
                bottom: 60,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    caption,
                    style: const TextStyle(color: Colors.white, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
