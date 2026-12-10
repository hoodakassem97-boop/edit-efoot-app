import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

/// الاتصال بخدمات الذكاء الاصطناعي الخارجية (OpenAI) باستخدام مفتاح
/// المستخدم الخاص. الطلبات بتتبعت من الهاتف مباشرة وقت الاستخدام فقط.
class AiService {
  static const _whisperUrl = 'https://api.openai.com/v1/audio/transcriptions';
  static const _chatUrl = 'https://api.openai.com/v1/chat/completions';

  /// تحويل ملف صوت (wav/mp3) لنص ترجمة بصيغة SRT جاهزة للدمج مع الفيديو
  static Future<String> transcribeToSrt({
    required File audioFile,
    required String apiKey,
  }) async {
    final request = http.MultipartRequest('POST', Uri.parse(_whisperUrl));
    request.headers['Authorization'] = 'Bearer $apiKey';
    request.fields['model'] = 'whisper-1';
    request.fields['response_format'] = 'srt';
    request.files.add(await http.MultipartFile.fromPath('file', audioFile.path));

    final streamed = await request.send();
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode != 200) {
      throw Exception('فشل التفريغ الصوتي (${response.statusCode}): ${response.body}');
    }
    return response.body;
  }

  /// اقتراح نص بانر قصير وجذاب بناءً على وصف اللحظة اللي كتبها المستخدم
  static Future<String> suggestBannerText({
    required String description,
    required String apiKey,
  }) async {
    final body = jsonEncode({
      'model': 'gpt-4o-mini',
      'messages': [
        {
          'role': 'system',
          'content':
              'أنت مساعد يكتب نصوص بانرات قصيرة وجذابة (3 إلى 6 كلمات) '
              'لفيديوهات هايلايتس ألعاب كرة قدم على السوشيال ميديا. '
              'اكتب نص واحد فقط بدون شرح وبدون علامات اقتباس.'
        },
        {'role': 'user', 'content': description},
      ],
      'max_tokens': 30,
      'temperature': 0.8,
    });

    final response = await http.post(
      Uri.parse(_chatUrl),
      headers: {
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
      },
      body: body,
    );

    if (response.statusCode != 200) {
      throw Exception('فشل الاقتراح (${response.statusCode}): ${response.body}');
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final text = decoded['choices'][0]['message']['content'] as String;
    return text.trim();
  }
}
