import 'package:shared_preferences/shared_preferences.dart';

/// تخزين مفتاح الذكاء الاصطناعي محليًا على الهاتف فقط (مش بيتبعت لأي سيرفر
/// غير OpenAI وقت الاستخدام الفعلي، ومش متخزن في الكود أو أي مكان تاني).
class SettingsStore {
  static const _keyOpenAi = 'openai_api_key';

  static Future<void> saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOpenAi, key.trim());
  }

  static Future<String?> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_keyOpenAi);
    return (value == null || value.isEmpty) ? null : value;
  }

  static Future<void> clearApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyOpenAi);
  }
}
