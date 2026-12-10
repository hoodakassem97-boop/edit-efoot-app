import 'dart:io';
import 'package:path_provider/path_provider.dart';

/// إدارة الملفات المؤقتة اللي بتتعمل أثناء كل خطوة مونتاج (قص/فلتر/تدوير..)
/// عشان المستخدم يقدر يفضي المساحة من غير ما يمسح الفيديوهات المُصدَّرة النهائية
class CacheCleaner {
  /// بيحسب حجم الملفات المؤقتة الحالية بالميجابايت
  static Future<double> currentCacheSizeMb() async {
    final dir = await getTemporaryDirectory();
    if (!await dir.exists()) return 0;
    int totalBytes = 0;
    await for (final entity in dir.list(recursive: false, followLinks: false)) {
      if (entity is File && entity.path.contains('footedit_')) {
        try {
          totalBytes += await entity.length();
        } catch (_) {}
      }
    }
    return totalBytes / (1024 * 1024);
  }

  /// بيمسح كل الملفات المؤقتة الخاصة بالتطبيق ويرجع المساحة اللي اتفضيت بالميجابايت
  static Future<double> clear() async {
    final dir = await getTemporaryDirectory();
    if (!await dir.exists()) return 0;
    double freedMb = 0;
    final entities = await dir.list(recursive: false, followLinks: false).toList();
    for (final entity in entities) {
      if (entity is File && entity.path.contains('footedit_')) {
        try {
          final size = await entity.length();
          await entity.delete();
          freedMb += size / (1024 * 1024);
        } catch (_) {}
      }
    }
    return freedMb;
  }
}
