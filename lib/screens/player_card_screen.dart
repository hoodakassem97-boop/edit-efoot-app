import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/tool_sheet.dart';

/// شاشة "كارت لاعب / مدرب": تصميم فاضي من التطبيق، والمستخدم هو اللي بيحط
/// فيه أي صورة من معرض هاتفه (مش التطبيق اللي بيجيب صور لاعبين من مكان تاني)
class PlayerCardScreen extends StatefulWidget {
  final double videoDuration;

  const PlayerCardScreen({super.key, required this.videoDuration});

  @override
  State<PlayerCardScreen> createState() => _PlayerCardScreenState();
}

class _PlayerCardScreenState extends State<PlayerCardScreen> {
  final GlobalKey _cardKey = GlobalKey();
  final _nameController = TextEditingController();
  final _infoController = TextEditingController();

  File? _photo;
  String _kind = 'player'; // player | coach
  String _position = 'bottomLeft';
  late RangeValues _timeRange;
  bool _rendering = false;

  @override
  void initState() {
    super.initState();
    final d = widget.videoDuration;
    final end = d > 6 ? 5.0 : d;
    _timeRange = RangeValues(0, end);
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery, imageQuality: 90);
    if (img == null) return;
    setState(() => _photo = File(img.path));
  }

  Future<void> _createCard() async {
    if (_photo == null || _nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختار صورة واكتب الاسم الأول')),
      );
      return;
    }
    setState(() => _rendering = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/footedit_playercard_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);

      if (!mounted) return;
      Navigator.pop(context, {
        'action': 'playerCard',
        'imagePath': file.path,
        'position': _position,
        'start': _timeRange.start,
        'end': _timeRange.end,
      });
    } finally {
      if (mounted) setState(() => _rendering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.videoDuration;
    return ToolSheet(
      title: 'كارت لاعب / مدرب',
      helpText: '١) اختر "لاعب" أو "مدرب".\n'
          '٢) دوس "اختيار صورة" وهات صورة من جهازك إنت (مش صور رسمية من اللعبة).\n'
          '٣) اكتب الاسم والمعلومة اللي عايزها تظهر.\n'
          '٤) حدد في أنهي مكان في الفيديو يظهر فيه الكارت (الفترة الزمنية بالسلايدر).\n'
          '٥) دوس "إنشاء الكارت" — هيتحط فوق الفيديو في الوقت ده بس.',
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'الكارت ده تصميم فاضي من التطبيق بس — إنت اللي بتحط فيه صورتك إنت '
              '(سكرين شوت من اللعب بتاعك أو أي صورة تانية إنت حاططها). التطبيق '
              'مش بيجيب صور لاعبين من أي مكان تاني.',
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Center(
              child: RepaintBoundary(
                key: _cardKey,
                child: _CardPreview(
                  photo: _photo,
                  name: _nameController.text,
                  info: _infoController.text,
                  kind: _kind,
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _pickPhoto,
              icon: const Icon(Icons.add_photo_alternate_rounded),
              label: Text(_photo == null ? 'اختر صورة من معرضك' : 'تغيير الصورة'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Text('لاعب'),
                    selected: _kind == 'player',
                    onSelected: (_) => setState(() => _kind = 'player'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Text('مدرب'),
                    selected: _kind == 'coach',
                    onSelected: (_) => setState(() => _kind = 'coach'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(labelText: 'الاسم', border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _infoController,
              decoration: const InputDecoration(
                labelText: 'المركز / معلومة إضافية (اختياري)',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            const Text('مكان الكارت في الفيديو', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ('topLeft', 'أعلى يسار'),
                ('topRight', 'أعلى يمين'),
                ('bottomLeft', 'أسفل يسار'),
                ('bottomRight', 'أسفل يمين'),
              ].map((p) {
                final selected = _position == p.$1;
                return ChoiceChip(
                  label: Text(p.$2),
                  selected: selected,
                  onSelected: (_) => setState(() => _position = p.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            if (d > 0) ...[
              const Text('مدة ظهور الكارت في الفيديو', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                'من ${_timeRange.start.toStringAsFixed(1)}s لـ ${_timeRange.end.toStringAsFixed(1)}s',
                style: const TextStyle(color: Colors.grey),
              ),
              RangeSlider(
                values: _timeRange,
                min: 0,
                max: d,
                divisions: d > 1 ? d.toInt() : 1,
                onChanged: (v) => setState(() => _timeRange = v),
              ),
            ],
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _rendering ? null : _createCard,
              child: _rendering
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('أضف الكارت للفيديو'),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardPreview extends StatelessWidget {
  final File? photo;
  final String name;
  final String info;
  final String kind;

  const _CardPreview({
    required this.photo,
    required this.name,
    required this.info,
    required this.kind,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = kind == 'coach' ? AppGradients.indigo : AppGradients.green;
    return Container(
      width: 230,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              image: photo != null ? DecorationImage(image: FileImage(photo!), fit: BoxFit.cover) : null,
              color: Colors.white24,
            ),
            child: photo == null ? const Icon(Icons.person, color: Colors.white, size: 30) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name.isEmpty ? (kind == 'coach' ? 'اسم المدرب' : 'اسم اللاعب') : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                ),
                if (info.isNotEmpty)
                  Text(
                    info,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
