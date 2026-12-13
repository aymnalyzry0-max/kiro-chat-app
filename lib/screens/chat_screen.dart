import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

enum MediaQuality {
  low('توفير البيانات'),
  medium('متوسطة'),
  high('عالية');

  final String label;
  const MediaQuality(this.label);
}

enum MessageType {
  text,
  image,
  video,
}

class ChatScreen extends StatefulWidget {
  final String peerName;
  final String peerStatus;
  final VoidCallback? onAudioCall;
  final VoidCallback? onVideoCall;

  const ChatScreen({
    super.key,
    required this.peerName,
    this.peerStatus = 'دردشة مباشرة',
    this.onAudioCall,
    this.onVideoCall,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<_ChatItem> _messages = [
    const _ChatItem(
      type: MessageType.text,
      text: 'مرحباً بك في كيرو',
      time: '16:34',
      isMe: false,
    ),
    const _ChatItem(
      type: MessageType.text,
      text: 'أهلاً، كيف حالك؟',
      time: '16:35',
      isMe: true,
    ),
  ];

  MediaQuality _selectedQuality = MediaQuality.medium;
  bool _showScrollDown = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScrollChanged);
    _scrollToBottom(jump: true);
  }

  void _onScrollChanged() {
    if (!_scrollController.hasClients) return;
    final maxExtent = _scrollController.position.maxScrollExtent;
    final currentPos = _scrollController.position.pixels;
    final shouldShow = (maxExtent - currentPos) > 150;

    if (shouldShow != _showScrollDown && mounted) {
      setState(() {
        _showScrollDown = shouldShow;
      });
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final target = _scrollController.position.maxScrollExtent;
      if (jump) {
        _scrollController.jumpTo(target);
      } else {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _currentTimeString() {
    final now = TimeOfDay.now();
    final hh = now.hour.toString().padLeft(2, '0');
    final mm = now.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  void _sendTextMessage() {
    final cleanText = _textController.text.trim();
    if (cleanText.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatItem(
          type: MessageType.text,
          text: cleanText,
          time: _currentTimeString(),
          isMe: true,
        ),
      );
    });

    _textController.clear();
    _focusNode.requestFocus();
    _scrollToBottom(jump: false);
  }

  Future<void> _pickMedia({
    required ImageSource source,
    required bool isVideo,
  }) async {
    try {
      XFile? pickedFile;

      if (isVideo) {
        pickedFile = await _picker.pickVideo(source: source);
      } else {
        int? imageQuality;
        if (_selectedQuality == MediaQuality.low) {
          imageQuality = 35;
        } else if (_selectedQuality == MediaQuality.medium) {
          imageQuality = 70;
        } else {
          imageQuality = 95;
        }

        pickedFile = await _picker.pickImage(
          source: source,
          imageQuality: imageQuality,
        );
      }

      if (pickedFile == null || !mounted) return;

      final caption = _textController.text.trim();
      _textController.clear();

      setState(() {
        _messages.add(
          _ChatItem(
            type: isVideo ? MessageType.video : MessageType.image,
            text: caption,
            mediaPath: pickedFile!.path,
            quality: _selectedQuality,
            time: _currentTimeString(),
            isMe: true,
          ),
        );
      });

      _scrollToBottom(jump: false);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر الوصول للوسائط، تحقق من الأذونات'),
        ),
      );
    }
  }

  void _openMediaSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF16161A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'اختر جودة الوسائط',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: MediaQuality.values.map((q) {
                        final isSelected = _selectedQuality == q;
                        return ChoiceChip(
                          label: Text(q.label),
                          selected: isSelected,
                          selectedColor: const Color(0xFFE5B94C),
                          backgroundColor: const Color(0xFF22232B),
                          labelStyle: TextStyle(
                            color: isSelected
                                ? const Color(0xFF141417)
                                : Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedQuality = q;
                            });
                            setSheetState(() {});
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    ListTile(
                      leading: const Icon(
                        Icons.photo_library_rounded,
                        color: Color(0xFFE5B94C),
                      ),
                      title: const Text(
                        'صورة من المعرض',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _pickMedia(source: ImageSource.gallery, isVideo: false);
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.camera_alt_rounded,
                        color: Color(0xFFE5B94C),
                      ),
                      title: const Text(
                        'التقاط صورة بالكاميرا',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _pickMedia(source: ImageSource.camera, isVideo: false);
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.video_library_rounded,
                        color: Color(0xFFE5B94C),
                      ),
                      title: const Text(
                        'فيديو من المعرض',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _pickMedia(source: ImageSource.gallery, isVideo: true);
                      },
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.videocam_rounded,
                        color: Color(0xFFE5B94C),
                      ),
                      title: const Text(
                        'تصوير فيديو بالكاميرا',
                        style: TextStyle(color: Colors.white),
                      ),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _pickMedia(source: ImageSource.camera, isVideo: true);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E0E10),
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.peerName,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                widget.peerStatus,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFE5B94C),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              onPressed: widget.onAudioCall,
              icon: const Icon(
                Icons.call_rounded,
                color: Color(0xFFE5B94C),
              ),
            ),
            IconButton(
              onPressed: widget.onVideoCall,
              icon: const Icon(
                Icons.videocam_rounded,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  ListView.builder(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      return _MessageBubbleWidget(
                        item: msg,
                        onMediaLoaded: () => _scrollToBottom(jump: false),
                      );
                    },
                  ),
                  if (_showScrollDown)
                    Positioned(
                      bottom: 12,
                      left: 14,
                      child: FloatingActionButton.small(
                        backgroundColor: const Color(0xFF1F222E),
                        foregroundColor: const Color(0xFFE5B94C),
                        onPressed: () => _scrollToBottom(jump: false),
                        child: const Icon(Icons.keyboard_arrow_down_rounded),
                      ),
                    ),
                ],
              ),
            ),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      color: const Color(0xFF121215),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
      child: Row(
        children: [
          IconButton(
            onPressed: _openMediaSheet,
            icon: const Icon(
              Icons.attach_file_rounded,
              color: Color(0xFFE5B94C),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1A1F),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white12),
              ),
              child: TextField(
                controller: _textController,
                focusNode: _focusNode,
                style: const TextStyle(color: Colors.white),
                maxLines: 4,
                minLines: 1,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendTextMessage(),
                decoration: const InputDecoration(
                  hintText: 'اكتب رسالة...',
                  hintStyle: TextStyle(color: Colors.white54),
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFE5B94C),
            child: IconButton(
              onPressed: _sendTextMessage,
              icon: const Icon(
                Icons.send_rounded,
                color: Color(0xFF141417),
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubbleWidget extends StatelessWidget {
  final _ChatItem item;
  final VoidCallback? onMediaLoaded;

  const _MessageBubbleWidget({
    required this.item,
    this.onMediaLoaded,
  });

  @override
  Widget build(BuildContext context) {
    final maxBubbleWidth = MediaQuery.of(context).size.width * 0.78;

    return Align(
      alignment: item.isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(10),
        constraints: BoxConstraints(maxWidth: maxBubbleWidth),
        decoration: BoxDecoration(
          color: item.isMe ? const Color(0xFF1E2230) : const Color(0xFF17181E),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: item.isMe
                ? const Color(0xFFE5B94C).withValues(alpha: 0.45)
                : Colors.white12,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.type == MessageType.image && item.mediaPath != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  File(item.mediaPath!),
                  fit: BoxFit.cover,
                  frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                    if (frame != null || wasSynchronouslyLoaded) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        onMediaLoaded?.call();
                      });
                    }
                    return child;
                  },
                ),
              ),
              if (item.quality != null) ...[
                const SizedBox(height: 6),
                Text(
                  'الجودة: ${item.quality!.label}',
                  style: const TextStyle(
                    color: Color(0xFFE5B94C),
                    fontSize: 11,
                  ),
                ),
              ],
              if (item.text.isNotEmpty) const SizedBox(height: 6),
            ],
            if (item.type == MessageType.video && item.mediaPath != null) ...[
              _VideoMessagePlayer(
                filePath: item.mediaPath!,
                onInitialized: onMediaLoaded,
              ),
              if (item.quality != null) ...[
                const SizedBox(height: 6),
                Text(
                  'الجودة: ${item.quality!.label}',
                  style: const TextStyle(
                    color: Color(0xFFE5B94C),
                    fontSize: 11,
                  ),
                ),
              ],
              if (item.text.isNotEmpty) const SizedBox(height: 6),
            ],
            if (item.text.isNotEmpty)
              Text(
                item.text,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              item.time,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VideoMessagePlayer extends StatefulWidget {
  final String filePath;
  final VoidCallback? onInitialized;

  const _VideoMessagePlayer({
    required this.filePath,
    this.onInitialized,
  });

  @override
  State<_VideoMessagePlayer> createState() => _VideoMessagePlayerState();
}

class _VideoMessagePlayerState extends State<_VideoMessagePlayer> {
  late final VideoPlayerController _controller;
  bool _isReady = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(File(widget.filePath))
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() {
          _isReady = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          widget.onInitialized?.call();
        });
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _togglePlay() {
    if (!_isReady) return;
    setState(() {
      if (_controller.value.isPlaying) {
        _controller.pause();
      } else {
        _controller.play();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isReady) {
      return Container(
        height: 160,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const CircularProgressIndicator(
          color: Color(0xFFE5B94C),
        ),
      );
    }

    return GestureDetector(
      onTap: _togglePlay,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: _controller.value.aspectRatio == 0
                  ? 16 / 9
                  : _controller.value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
          ),
          CircleAvatar(
            radius: 24,
            backgroundColor: Colors.black54,
            child: Icon(
              _controller.value.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
              color: const Color(0xFFE5B94C),
              size: 30,
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatItem {
  final MessageType type;
  final String text;
  final String? mediaPath;
  final MediaQuality? quality;
  final String time;
  final bool isMe;

  const _ChatItem({
    required this.type,
    required this.text,
    this.mediaPath,
    this.quality,
    required this.time,
    required this.isMe,
  });
}
