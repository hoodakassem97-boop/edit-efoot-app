import 'package:flutter/material.dart';
import '../services/settings_store.dart';
import '../services/cache_cleaner.dart';
import '../widgets/app_back_button.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _controller = TextEditingController();
  bool _hasKey = false;
  double _cacheSizeMb = 0;
  bool _clearingCache = false;

  @override
  void initState() {
    super.initState();
    _loadKey();
    _loadCacheSize();
  }

  Future<void> _loadCacheSize() async {
    final size = await CacheCleaner.currentCacheSizeMb();
    if (mounted) setState(() => _cacheSizeMb = size);
  }

  Future<void> _clearCache() async {
    setState(() => _clearingCache = true);
    final freed = await CacheCleaner.clear();
    if (!mounted) return;
    setState(() {
      _clearingCache = false;
      _cacheSizeMb = 0;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم تفضية ${freed.toStringAsFixed(1)} ميجا ✅')),
    );
  }

  Future<void> _loadKey() async {
    final key = await SettingsStore.getApiKey();
    if (key != null) {
      _controller.text = key;
      setState(() => _hasKey = true);
    }
  }

  Future<void> _save() async {
    await SettingsStore.saveApiKey(_controller.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم حفظ المفتاح ✅')),
    );
    setState(() => _hasKey = _controller.text.trim().isNotEmpty);
  }

  Future<void> _clear() async {
    await SettingsStore.clearApiKey();
    _controller.clear();
    setState(() => _hasKey = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('إعدادات الذكاء الاصطناعي'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  _hasKey ? Icons.check_circle : Icons.info_outline,
                  color: _hasKey ? Colors.green : Colors.orange,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _hasKey
                        ? 'الذكاء الاصطناعي مفعّل'
                        : 'محتاج تضيف مفتاح API عشان تشتغل ميزات الذكاء الاصطناعي',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              'مفتاح OpenAI API',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _controller,
              obscureText: true,
              decoration: const InputDecoration(
                hintText: 'sk-...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _save,
                    child: const Text('حفظ'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _clear,
                    child: const Text('مسح'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 12),
            const Text(
              'إزاي تجيب مفتاح API؟',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            const Text(
              '1. افتح platform.openai.com وسجل دخول\n'
              '2. روح لقسم API Keys\n'
              '3. اعمل مفتاح جديد وانسخه هنا\n'
              '4. الاستخدام بيتحاسب حسب استهلاكك الفعلي من حساب OpenAI بتاعك\n\n'
              'المفتاح بيتخزن على هاتفك بس، ومبيتبعتش لأي سيرفر غير OpenAI '
              'وقت استخدام ميزات الترجمة أو الاقتراحات.',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
