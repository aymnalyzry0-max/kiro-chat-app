import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'supabase_config.dart';

class StorageService {
  static const String _bucket = 'kiro';

  /// رفع صورة (حتى 5MB)
  static Future<String?> uploadImage(File file) async {
    return _upload(file, 'image');
  }

  /// رفع فيديو (حتى 30 ثانية)
  static Future<String?> uploadVideo(File file) async {
    return _upload(file, 'video');
  }

  /// رفع صوت (تسجيل أو موسيقى)
  static Future<String?> uploadAudio(File file) async {
    return _upload(file, 'audio');
  }

  /// رفع ملف/مستند
  static Future<String?> uploadFile(File file) async {
    return _upload(file, 'file');
  }

  static Future<String?> _upload(File file, String folder) async {
    try {
      if (SupabaseConfig.url.isEmpty || SupabaseConfig.anonKey.isEmpty) {
        return null;
      }

      final ext = file.path.split('.').last.toLowerCase();
      final fileName =
          '${DateTime.now().millisecondsSinceEpoch}_${file.hashCode.abs()}.$ext';
      final path = 'kiro/$folder/$fileName';

      final uri = Uri.parse(
        '${SupabaseConfig.url}/storage/v1/object/$_bucket/$path',
      );

      final request = http.Request('POST', uri);
      request.headers['apikey'] = SupabaseConfig.anonKey;
      request.headers['Authorization'] = 'Bearer ${SupabaseConfig.anonKey}';
      request.headers['Content-Type'] = 'application/octet-stream';
      request.bodyBytes = await file.readAsBytes();

      final streamed = await request.send().timeout(const Duration(seconds: 120));
      if (streamed.statusCode != 200 && streamed.statusCode != 201) {
        final body = await streamed.stream.bytesToString();
        print('Upload failed: $body');
        return null;
      }

      // الرابط العام المباشر
      return '${SupabaseConfig.url}/storage/v1/object/public/$_bucket/$path';
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }
}
