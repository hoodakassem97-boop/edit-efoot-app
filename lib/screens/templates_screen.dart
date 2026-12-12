import 'package:flutter/material.dart';
import '../widgets/overlay_templates.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/tool_sheet.dart';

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
    return ToolSheet(
      title: 'قوالب التصميم',
      helpText: 'دوس على أي قالب من القائمة عشان يتحط فوق فيديوهك مباشرة.\n'
          '• القوالب دي إطارات/بانرات تصميم عامة بس، مش شعارات أو كروت لاعبين.\n'
          '• تقدر تشيله لاحقًا بزرار "تراجع" في أعلى شاشة المونتاج لو مش عاجبك.',
      child: Column(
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
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: selected ? Colors.green.shade50 : Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: selected ? Colors.green : Colors.grey.shade200,
                        width: selected ? 1.8 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.04),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SquircleIcon(
                          icon: t.icon,
                          size: 56,
                          gradientColors: AppGradients.cycle[i % AppGradients.cycle.length],
                          selected: selected,
                        ),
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
