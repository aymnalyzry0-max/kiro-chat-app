import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class FriendProfileScreen extends StatelessWidget {
  final String friendUid;
  const FriendProfileScreen({super.key, required this.friendUid});

  static const Color _bgDark = Color(0xFF0B0C10);
  static const Color _cardDark = Color(0xFF151821);
  static const Color _gold = Color(0xFFE5B84B);

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bgDark,
        appBar: AppBar(
          backgroundColor: const Color(0xFF16161A),
          foregroundColor: Colors.white,
          title: const Text('الملف الشخصي'),
        ),
        body: StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance.collection('users').doc(friendUid).snapshots(),
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: _gold));
            }
            final data = snapshot.data!.data() as Map<String, dynamic>? ?? {};
            final name = (data['name'] ?? 'مستخدم كيرو').toString();
            final bio = (data['bio'] ?? '').toString();
            final kiroId = (data['kiroId'] ?? '').toString();
            final cover = data['coverBase64']?.toString();
            final avatar = data['avatarBase64']?.toString();

            return ListView(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Container(
                      height: 200,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: _cardDark,
                        image: cover != null
                            ? DecorationImage(image: MemoryImage(base64Decode(cover)), fit: BoxFit.cover)
                            : null,
                      ),
                    ),
                    Positioned(
                      bottom: -50,
                      child: CircleAvatar(
                        radius: 54,
                        backgroundColor: _gold,
                        backgroundImage: avatar != null ? MemoryImage(base64Decode(avatar)) : null,
                        child: avatar == null ? const Icon(Icons.person, size: 56, color: _bgDark) : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 60),
                Center(
                  child: Text(
                    name,
                    style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ),
                if (bio.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                    child: Center(
                      child: Text(
                        bio,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                if (kiroId.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _cardDark,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _gold.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.tag, color: _gold, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          kiroId,
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(color: _gold, fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            );
          },
        ),
      ),
    );
  }
}
