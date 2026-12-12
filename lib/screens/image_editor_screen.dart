import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:gal/gal.dart';
import '../services/ffmpeg_service.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/tool_sheet.dart';

/// محرر صور مستقل: فلاتر، تدوير/قلب، ضبط سطوع وتباين، نص، ستيكرز/إيموجي،
/// وتصدير/مشاركة — بديل بسيط لتطبيقات تعديل الصور والتصميم.
class ImageEditorScreen extends StatefulWidget {
  const ImageEditorScreen({super.key});

  @override
  State<ImageEditorScreen> createState() => _ImageEditorScreenState();
}

class _ImageEditorScreenState extends State<ImageEditorScreen> {
  File? _currentImage;
  bool _isProcessing = false;
  final List<File> _undoHistory = [];

  Future<void> _pickInitialImage() async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (img == null) return;
    setState(() => _currentImage = File(img.path));
  }

  void _pushUndo() {
    if (_currentImage == null) return;
    _undoHistory.add(_currentImage!);
    if (_undoHistory.length > 10) _undoHistory.removeAt(0);
  }

  void _undo() {
    if (_undoHistory.isEmpty) return;
    setState(() => _currentImage = _undoHistory.removeLast());
  }

  void _showFailure(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _runImageOp(Future<String?> Function() op, {String busyText = 'جاري التنفيذ...'}) async {
    if (_currentImage == null) return;
    _pushUndo();
    setState(() {
      _isProcessing = true;
    });
    try {
      final output = await op();
      if (output == null) throw Exception('فشلت العملية');
      setState(() => _currentImage = File(output));
    } catch (e) {
      if (_undoHistory.isNotEmpty) _undoHistory.removeLast();
      _showFailure('حصل خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _openFilters() async {
    const filters = [
      ('bw', 'أبيض وأسود'),
      ('vintage', 'فينتاج'),
      ('warm', 'دافئ'),
      ('cool', 'بارد'),
      ('cinematic', 'سينمائي'),
      ('sepia', 'سيبيا'),
      ('vivid', 'حيوي'),
      ('glitch', 'جليتش'),
      ('vhs', 'VHS قديم'),
      ('dream', 'حالم'),
    ];
    final type = await showToolSheet<String>(
      context,
      ToolSheet(
        title: 'الفلاتر',
        helpText: 'دوس على أي فلتر من الشبكة وهيتطبق على الصورة فورًا.\n'
            'تقدر تجرب فلاتر تانية بعد كده، أو تدوس "تراجع" في أعلى الشاشة لو عايز ترجع للي قبله.',
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.1,
          ),
          itemCount: filters.length,
          itemBuilder: (context, i) {
            final f = filters[i];
            return GestureDetector(
              onTap: () => Navigator.pop(context, f.$1),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SquircleIcon(
                      icon: Icons.filter_rounded,
                      size: 48,
                      gradientColors: AppGradients.cycle[i % AppGradients.cycle.length],
                      iconSize: 22,
                    ),
                    const SizedBox(height: 8),
                    Text(f.$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (type == null) return;
    await _runImageOp(() => FfmpegService.applyImageFilter(inputPath: _currentImage!.path, filterType: type));
  }

  Future<void> _openRotate() async {
    const options = [
      ('rotate90cw', 'تدوير 90° يمين', Icons.rotate_right),
      ('rotate90ccw', 'تدوير 90° شمال', Icons.rotate_left),
      ('rotate180', 'تدوير 180°', Icons.screen_rotation),
      ('flipH', 'قلب أفقي', Icons.flip),
      ('flipV', 'قلب رأسي', Icons.flip_camera_android),
    ];
    final mode = await showToolSheet<String>(
      context,
      ToolSheet(
        title: 'تدوير وقلب',
        helpText: 'اختار نوع التدوير أو القلب اللي محتاجه من القائمة ودوس عليه — هيتطبق على الصورة فورًا.',
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: options.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final o = options[i];
            return ListTile(
              tileColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              leading: Icon(o.$3),
              title: Text(o.$2),
              onTap: () => Navigator.pop(context, o.$1),
            );
          },
        ),
      ),
    );
    if (mode == null) return;
    await _runImageOp(() => FfmpegService.rotateOrFlipImage(inputPath: _currentImage!.path, mode: mode));
  }

  Future<void> _openAdjust() async {
    double brightness = 0, contrast = 1, saturation = 1;
    final result = await showToolSheet<Map<String, double>>(
      context,
      StatefulBuilder(
        builder: (context, setSheetState) {
          return ToolSheet(
            title: 'ضبط الصورة',
            heightFraction: 0.5,
            helpText: 'حرّك السلايدرات لضبط السطوع والتباين والتشبع، وشوف الفرق لما تدوس "تطبيق".\n'
                '0 = بدون تغيير في كل سلايدر.',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('السطوع: ${brightness.toStringAsFixed(2)}'),
                  Slider(
                    value: brightness,
                    min: -0.5,
                    max: 0.5,
                    onChanged: (v) => setSheetState(() => brightness = v),
                  ),
                  Text('التباين: ${contrast.toStringAsFixed(2)}'),
                  Slider(
                    value: contrast,
                    min: 0.5,
                    max: 1.8,
                    onChanged: (v) => setSheetState(() => contrast = v),
                  ),
                  Text('التشبع: ${saturation.toStringAsFixed(2)}'),
                  Slider(
                    value: saturation,
                    min: 0,
                    max: 2,
                    onChanged: (v) => setSheetState(() => saturation = v),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, {
                      'brightness': brightness,
                      'contrast': contrast,
                      'saturation': saturation,
                    }),
                    child: const Text('تطبيق'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result == null) return;
    await _runImageOp(() => FfmpegService.adjustImage(
          inputPath: _currentImage!.path,
          brightness: result['brightness']!,
          contrast: result['contrast']!,
          saturation: result['saturation']!,
        ));
  }

  Future<void> _openText() async {
    final controller = TextEditingController();
    String position = 'bottom';
    final result = await showToolSheet<Map<String, String>>(
      context,
      StatefulBuilder(
        builder: (context, setSheetState) {
          return ToolSheet(
            title: 'إضافة نص',
            heightFraction: 0.5,
            helpText: '١) اكتب النص في الخانة.\n'
                '٢) اختار مكان ظهوره (أعلى / منتصف / أسفل).\n'
                '٣) دوس "إضافة" وهيتكتب فوق الصورة فورًا.',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: controller,
                    decoration: const InputDecoration(labelText: 'النص', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: [
                      ('top', 'أعلى'),
                      ('center', 'منتصف'),
                      ('bottom', 'أسفل'),
                    ].map((p) {
                      return ChoiceChip(
                        label: Text(p.$2),
                        selected: position == p.$1,
                        onSelected: (_) => setSheetState(() => position = p.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () {
                      if (controller.text.trim().isEmpty) return;
                      Navigator.pop(context, {'text': controller.text.trim(), 'position': position});
                    },
                    child: const Text('إضافة'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (result == null) return;
    await _runImageOp(() => FfmpegService.addImageText(
          inputPath: _currentImage!.path,
          text: result['text']!,
          position: result['position']!,
        ));
  }

  Future<void> _openSticker() async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (file == null) return;
    String position = 'bottomRight';
    final chosen = await showToolSheet<String>(
      context,
      StatefulBuilder(
        builder: (context, setSheetState) {
          return ToolSheet(
            title: 'مكان الستيكر',
            heightFraction: 0.4,
            helpText: 'اخترت صورة الستيكر خلاص — دلوقتي حدد في أي ركن من الصورة تظهر، '
                'وبعدين دوس "إضافة الستيكر".',
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      ('topLeft', 'أعلى يسار'),
                      ('topRight', 'أعلى يمين'),
                      ('bottomLeft', 'أسفل يسار'),
                      ('bottomRight', 'أسفل يمين'),
                      ('center', 'منتصف'),
                    ].map((p) {
                      return ChoiceChip(
                        label: Text(p.$2),
                        selected: position == p.$1,
                        onSelected: (_) => setSheetState(() => position = p.$1),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, position),
                    child: const Text('إضافة الستيكر'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (chosen == null) return;
    await _runImageOp(() => FfmpegService.addImageSticker(
          inputPath: _currentImage!.path,
          stickerPath: file.path,
          position: chosen,
        ));
  }

  Future<void> _exportImage() async {
    if (_currentImage == null) return;
    await Gal.putImage(_currentImage!.path);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ في معرض الصور ✅')));
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('مشاركة الصورة'),
              onTap: () {
                Navigator.pop(context);
                Share.shareXFiles([XFile(_currentImage!.path)]);
              },
            ),
            ListTile(
              leading: const Icon(Icons.check),
              title: const Text('تم'),
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('محرر الصور'),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo_rounded),
            tooltip: 'تراجع',
            onPressed: _undoHistory.isEmpty || _isProcessing ? null : _undo,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(color: Colors.black87),
                if (_currentImage != null)
                  Image.file(_currentImage!, fit: BoxFit.contain)
                else
                  TextButton.icon(
                    onPressed: _pickInitialImage,
                    icon: const Icon(Icons.add_photo_alternate_rounded, color: Colors.white),
                    label: const Text('اختر صورة', style: TextStyle(color: Colors.white)),
                  ),
                if (_isProcessing)
                  Container(
                    color: Colors.black54,
                    child: const Center(child: CircularProgressIndicator(color: Colors.white)),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _Tool(
                  icon: Icons.image_rounded,
                  label: 'اختيار صورة',
                  gradientColors: AppGradients.gray,
                  onTap: _isProcessing ? null : _pickInitialImage,
                ),
                _Tool(
                  icon: Icons.auto_fix_high_rounded,
                  label: 'فلاتر',
                  gradientColors: AppGradients.pink,
                  onTap: _isProcessing || _currentImage == null ? null : _openFilters,
                ),
                _Tool(
                  icon: Icons.rotate_right_rounded,
                  label: 'تدوير/قلب',
                  gradientColors: AppGradients.purple,
                  onTap: _isProcessing || _currentImage == null ? null : _openRotate,
                ),
                _Tool(
                  icon: Icons.tune_rounded,
                  label: 'ضبط',
                  gradientColors: AppGradients.blue,
                  onTap: _isProcessing || _currentImage == null ? null : _openAdjust,
                ),
                _Tool(
                  icon: Icons.text_fields_rounded,
                  label: 'نص',
                  gradientColors: AppGradients.indigo,
                  onTap: _isProcessing || _currentImage == null ? null : _openText,
                ),
                _Tool(
                  icon: Icons.emoji_emotions_rounded,
                  label: 'ستيكر/إيموجي',
                  gradientColors: AppGradients.yellow,
                  onTap: _isProcessing || _currentImage == null ? null : _openSticker,
                ),
                _Tool(
                  icon: Icons.file_download_done_rounded,
                  label: 'حفظ ومشاركة',
                  gradientColors: AppGradients.green,
                  onTap: _isProcessing || _currentImage == null ? null : _exportImage,
                  highlight: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;
  final List<Color> gradientColors;

  const _Tool({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.gradientColors,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Opacity(
            opacity: disabled ? 0.45 : 1,
            child: Container(
              width: 82,
              padding: const EdgeInsets.all(6),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SquircleIcon(
                    icon: icon,
                    size: 52,
                    gradientColors: gradientColors,
                    iconSize: 24,
                    selected: highlight,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 10, color: Colors.black87, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
