import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// عنصر واحد في سجل الفيديوهات المُصدَّرة
class ExportRecord {
  final String path;
  final int timestamp;

  ExportRecord({required this.path, required this.timestamp});

  Map<String, dynamic> toJson() => {'path': path, 'timestamp': timestamp};

  factory ExportRecord.fromJson(Map<String, dynamic> json) => ExportRecord(
        path: json['path'] as String,
        timestamp: json['timestamp'] as int,
      );
}

/// سجل الفيديوهات اللي اتصدرت من التطبيق، متخزن محليًا على الهاتف
class ExportHistoryStore {
  static const _key = 'export_history';

  static Future<List<ExportRecord>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => ExportRecord.fromJson(e as Map<String, dynamic>))
        .toList()
        .reversed
        .toList();
  }

  static Future<void> add(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final list = raw == null || raw.isEmpty ? <dynamic>[] : jsonDecode(raw) as List<dynamic>;
    list.add(ExportRecord(path: path, timestamp: DateTime.now().millisecondsSinceEpoch).toJson());
    await prefs.setString(_key, jsonEncode(list));
  }

  static Future<void> remove(String path) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    final list = (jsonDecode(raw) as List<dynamic>)
        .where((e) => (e as Map<String, dynamic>)['path'] != path)
        .toList();
    await prefs.setString(_key, jsonEncode(list));
  }
}
