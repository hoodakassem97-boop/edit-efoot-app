import 'package:flutter/material.dart';
import '../widgets/overlay_templates.dart';

/// شاشة اختيار قالب التصميم (بانر هدف / فوز / هايلايتس ...)
/// ترجع للمحرر بالنوع المختار + النص المطلوب
class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key});

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  OverlayTemplateType? _selectedType;
  final _primaryController = TextEditingController();
  final _secondaryController = TextEditingController();

  @override
  void dispose() {
    _primaryController.dispose();
    _secondaryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('قوالب التصميم')),
      body: Column(
        children: [
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.1,
              ),
              itemCount: OverlayTemplate.library.length,
              itemBuilder: (context, i) {
                final t = OverlayTemplate.library[i];
                final selected = _selectedType == t.type;
                return GestureDetector(
                  onTap: () => setState(() => _selectedType = t.type),
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected ? Colors.green.shade100 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: selected ? Colors.green : Colors.grey.shade300,
                        width: selected ? 2 : 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(t.icon, size: 42, color: Colors.green.shade700),
                        const SizedBox(height: 10),
                        Text(t.nameAr, style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_selectedType != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(
                    controller: _primaryController,
                    decoration: const InputDecoration(
                      labelText: 'النص الأساسي (مثال: GOAL / الفوز بالنهائي)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _secondaryController,
                    decoration: const InputDecoration(
                      labelText: 'نص ثانوي (اختياري)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context, {
                          'type': _selectedType,
                          'primary': _primaryController.text,
                          'secondary': _secondaryController.text,
                        });
                      },
                      child: const Text('إضافة القالب للفيديو'),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
