import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../widgets/tool_sheet.dart';

/// لوحة "إضافات برو" — بتتفتح كقائمة سفلية (Bottom Sheet) فوق الفيديو
/// بالظبط زي كاب كات، عشان الفيديو يفضل ظاهر وانت بتعدل.
/// ستيكرز عامة، نص متحرك، زووم بنش، ومكتبة موسيقى ومؤثرات صوتية مُصنَّعة محليًا.
class ExtrasScreen extends StatefulWidget {
  final double videoDuration;
  const ExtrasScreen({super.key, required this.videoDuration});

  @override
  State<ExtrasScreen> createState() => _ExtrasScreenState();
}

class _ExtrasScreenState extends State<ExtrasScreen> {
  // ستيكرز
  String _stickerPosition = 'bottomRight';
  late RangeValues _stickerRange;

  // نص متحرك
  final _textController = TextEditingController();
  String _animation = 'fadeIn';
  late RangeValues _textRange;

  // زووم بنش
  double _zoomIntensity = 0.12;

  // موسيقى مُصنَّعة
  String _musicMood = 'chill';
  double _musicDuration = 20;
  double _musicVolume = 0.3;
  bool _keepOriginalAudio = true;

  // مؤثرات صوتية
  String _sfxType = 'whoosh';
  double _sfxAt = 0;

  @override
  void initState() {
    super.initState();
    final end = widget.videoDuration > 0 ? widget.videoDuration : 10.0;
    _stickerRange = RangeValues(0, (end < 4 ? end : 4));
    _textRange = RangeValues(0, (end < 3 ? end : 3));
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight = MediaQuery.of(context).size.height * 0.64;
    return DefaultTabController(
      length: 4,
      child: Container(
        height: sheetHeight,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.black12,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 4, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'إضافات برو',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    tooltip: 'طريقة الاستخدام',
                    onPressed: () => showHelpDialog(
                      context,
                      'إضافات برو',
                      '• ستيكرز: اختار صورة من جهازك، حدد مكانها والوقت اللي تظهر فيه، ودوس "إضافة".\n'
                      '• نص متحرك: اكتب النص، اختار نوع الحركة والوقت، ودوس "إضافة".\n'
                      '• زووم بنش: حدد قوة التأثير بالأرقام أو السلايدر، ودوس "تطبيق".\n'
                      '• مكتبة صوتية: اختار نوع الموسيقى أو المؤثر الصوتي، حدد المستوى/الوقت، ودوس "توليد وإضافة".\n\n'
                      'كل أداة هنا بتتصنّع وتتطبّق تلقائي على الفيديو الحالي، وتقدر تتراجع عنها بزرار "تراجع" أعلى الشاشة.',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'ستيكرز'),
                Tab(text: 'نص متحرك'),
                Tab(text: 'زووم بنش'),
                Tab(text: 'مكتبة صوتية'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  SingleChildScrollView(child: _buildStickersTab()),
                  SingleChildScrollView(child: _buildAnimatedTextTab()),
                  SingleChildScrollView(child: _buildZoomPunchTab()),
                  _buildAudioLibraryTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionChips(String current, ValueChanged<String> onChanged) {
    const positions = {
      'topLeft': 'أعلى يسار',
      'topRight': 'أعلى يمين',
      'bottomLeft': 'أسفل يسار',
      'bottomRight': 'أسفل يمين',
    };
    return Wrap(
      spacing: 8,
      children: positions.entries.map((e) {
        return ChoiceChip(
          label: Text(e.value),
          selected: current == e.key,
          onSelected: (_) => onChanged(e.key),
        );
      }).toList(),
    );
  }

  Widget _buildStickersTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ضيف أي صورة أو شعار أو ستيكر فوق الفيديو في الوقت اللي تحدده — نفس فكرة كارت اللاعب '
            'بس لأي صورة عامة (شعار قناتك، إيموجي PNG، ستيكر جاهز عندك).',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 16),
          const Text('مكان الستيكر', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _buildPositionChips(_stickerPosition, (v) => setState(() => _stickerPosition = v)),
          const SizedBox(height: 20),
          Text(
            'الفترة الزمنية: ${_stickerRange.start.toStringAsFixed(1)}ث → ${_stickerRange.end.toStringAsFixed(1)}ث',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          RangeSlider(
            values: _stickerRange,
            min: 0,
            max: widget.videoDuration > 0 ? widget.videoDuration : 10,
            onChanged: (v) => setState(() => _stickerRange = v),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            icon: const Icon(Icons.image_rounded),
            label: const Text('اختيار صورة وإضافتها'),
            onPressed: () async {
              final file = await FilePicker.pickFile(type: FileType.image);
              if (file == null || file.path == null) return;
              if (!mounted) return;
              Navigator.pop(context, {
                'action': 'sticker',
                'imagePath': file.path!,
                'position': _stickerPosition,
                'start': _stickerRange.start,
                'end': _stickerRange.end,
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildAnimatedTextTab() {
    const animations = {
      'fadeIn': 'ظهور تدريجي',
      'slideUp': 'انزلاق لأعلى',
      'slideDown': 'انزلاق لأسفل',
      'typewriter': 'ثابت بحد واضح',
    };
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _textController,
            decoration: const InputDecoration(
              labelText: 'النص',
              hintText: 'مثال: هدف! ⚽',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          const Text('نوع الحركة', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: animations.entries.map((e) {
              return ChoiceChip(
                label: Text(e.value),
                selected: _animation == e.key,
                onSelected: (_) => setState(() => _animation = e.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 20),
          Text(
            'وقت الظهور: ${_textRange.start.toStringAsFixed(1)}ث → ${_textRange.end.toStringAsFixed(1)}ث',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          RangeSlider(
            values: _textRange,
            min: 0,
            max: widget.videoDuration > 0 ? widget.videoDuration : 10,
            onChanged: (v) => setState(() => _textRange = v),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            icon: const Icon(Icons.text_fields_rounded),
            label: const Text('إضافة النص المتحرك'),
            onPressed: () {
              if (_textController.text.trim().isEmpty) return;
              Navigator.pop(context, {
                'action': 'animatedText',
                'text': _textController.text.trim(),
                'animation': _animation,
                'start': _textRange.start,
                'end': _textRange.end,
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildZoomPunchTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'نبضات تكبير سريعة متكررة على طول الفيديو — تأثير شائع في مقاطع الأهداف واللقطات الحماسية.',
            style: TextStyle(color: Colors.black54),
          ),
          const SizedBox(height: 20),
          const Text('قوة التأثير', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.remove_rounded),
                onPressed: () => setState(
                  () => _zoomIntensity = (_zoomIntensity - 0.01).clamp(0.05, 0.25),
                ),
              ),
              SizedBox(
                width: 70,
                child: Text(
                  '${(_zoomIntensity * 100).round()}%',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add_rounded),
                onPressed: () => setState(
                  () => _zoomIntensity = (_zoomIntensity + 0.01).clamp(0.05, 0.25),
                ),
              ),
            ],
          ),
          Slider(
            value: _zoomIntensity,
            min: 0.05,
            max: 0.25,
            divisions: 20,
            onChanged: (v) => setState(() => _zoomIntensity = v),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            icon: const Icon(Icons.zoom_in_rounded),
            label: const Text('تطبيق زووم بنش'),
            onPressed: () => Navigator.pop(context, {
              'action': 'zoomPunch',
              'intensity': _zoomIntensity,
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioLibraryTab() {
    const moods = {
      'chill': 'هادئة',
      'epic': 'ملحمية',
      'upbeat': 'حماسية',
      'dramatic': 'درامية/توتر',
      'victory': 'احتفال/فوز',
      'sad': 'حزينة',
    };
    const sfxTypes = {
      'whoosh': 'ووش (حركة سريعة)',
      'pop': 'بوب',
      'impact': 'ارتطام',
      'drumroll': 'دفوف تشويق',
      'click': 'كليك',
      'whistle': 'صافرة حكم',
      'crowdCheer': 'هتاف جمهور',
      'crowdBoo': 'استهجان جمهور',
      'goalHorn': 'بوق هدف',
      'cardAlert': 'تنبيه كارت',
      'beep': 'بيب عدّاد',
      'suspenseRiser': 'توتر صاعد',
    };
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'موسيقى ومؤثرات صوتية مُصنَّعة داخل التطبيق بالكامل — حرة الاستخدام 100% '
            'لأنها مش مسجّلة ولا مأخوذة من أي مصدر خارجي.',
            style: TextStyle(color: Colors.black54),
          ),
          const Divider(height: 32),
          const Text('🎵 موسيقى خلفية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: moods.entries.map((e) {
              return ChoiceChip(
                label: Text(e.value),
                selected: _musicMood == e.key,
                onSelected: (_) => setState(() => _musicMood = e.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('المدة: ${_musicDuration.toStringAsFixed(0)} ثانية'),
          Slider(
            value: _musicDuration,
            min: 5,
            max: 60,
            divisions: 11,
            onChanged: (v) => setState(() => _musicDuration = v),
          ),
          Text('مستوى الصوت: ${(_musicVolume * 100).toStringAsFixed(0)}%'),
          Slider(
            value: _musicVolume,
            min: 0.05,
            max: 1.0,
            divisions: 19,
            onChanged: (v) => setState(() => _musicVolume = v),
          ),
          SwitchListTile(
            value: _keepOriginalAudio,
            onChanged: (v) => setState(() => _keepOriginalAudio = v),
            title: const Text('الإبقاء على صوت الفيديو الأصلي'),
            contentPadding: EdgeInsets.zero,
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.music_note_rounded),
            label: const Text('توليد وإضافة الموسيقى'),
            onPressed: () => Navigator.pop(context, {
              'action': 'generatedMusic',
              'mood': _musicMood,
              'duration': _musicDuration,
              'volume': _musicVolume,
              'keepOriginal': _keepOriginalAudio,
            }),
          ),
          const Divider(height: 32),
          const Text('🔊 مؤثرات صوتية (SFX)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: sfxTypes.entries.map((e) {
              return ChoiceChip(
                label: Text(e.value),
                selected: _sfxType == e.key,
                onSelected: (_) => setState(() => _sfxType = e.key),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text('وقت الإضافة: ${_sfxAt.toStringAsFixed(1)} ثانية'),
          Slider(
            value: _sfxAt,
            min: 0,
            max: widget.videoDuration > 0 ? widget.videoDuration : 10,
            onChanged: (v) => setState(() => _sfxAt = v),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.graphic_eq_rounded),
            label: const Text('توليد وإضافة المؤثر الصوتي'),
            onPressed: () => Navigator.pop(context, {
              'action': 'sfx',
              'sfxType': _sfxType,
              'atSeconds': _sfxAt,
            }),
          ),
        ],
      ),
    );
  }
}
