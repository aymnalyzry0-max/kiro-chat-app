import 'dart:io';
import 'package:http/http.dart' as http;
import 'supabase_config.dart';

class StorageService {
  static const String _bucket = 'kiro';

  static Future<String?> uploadImage(File file) => _upload(file, 'image');
  static Future<String?> uploadStory(File file) => _upload(file, 'stories');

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
        return null;
      }

      return '${SupabaseConfig.url}/storage/v1/object/public/$_bucket/$path';
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }
}
