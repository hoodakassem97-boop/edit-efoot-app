import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/tool_sheet.dart';

/// شاشة الفلاتر والتأثيرات: فلاتر لونية، سرعة، موسيقى، تدوير، تلاشي،
/// حذف جزء من المنتصف، علامة مائية، وتثبيت الصورة
/// بترجع Map بالإجراء المطلوب لـ editor_screen يتولى تنفيذه بالـ FFmpeg
class EffectsScreen extends StatefulWidget {
  final double videoDuration;

  const EffectsScreen({super.key, required this.videoDuration});

  @override
  State<EffectsScreen> createState() => _EffectsScreenState();
}

class _EffectsScreenState extends State<EffectsScreen> {
  double _musicVolume = 0.3;
  bool _keepOriginalAudio = true;
  double _fadeIn = 1.0;
  double _fadeOut = 1.0;
  late RangeValues _cutRange;
  String _watermarkPosition = 'bottomRight';
  double _watermarkOpacity = 0.75;

  final List<_FilterOption> _filters = const [
    _FilterOption('bw', 'أبيض وأسود', Icons.filter_b_and_w),
    _FilterOption('vintage', 'فينتاج', Icons.filter_vintage),
    _FilterOption('warm', 'دافئ', Icons.wb_sunny),
    _FilterOption('cool', 'بارد', Icons.ac_unit),
    _FilterOption('cinematic', 'سينمائي', Icons.theaters),
    _FilterOption('sepia', 'سيبيا', Icons.filter_drama),
    _FilterOption('vivid', 'حيوي', Icons.auto_awesome),
    _FilterOption('glitch', 'جليتش', Icons.broken_image_rounded),
    _FilterOption('vhs', 'VHS قديم', Icons.tv_rounded),
    _FilterOption('dream', 'حالم', Icons.blur_on_rounded),
  ];

  @override
  void initState() {
    super.initState();
    final d = widget.videoDuration;
    _cutRange = RangeValues(d * 0.4, d * 0.6);
  }

  @override
  Widget build(BuildContext context) {
    final sheetHeight = MediaQuery.of(context).size.height * 0.68;
    return DefaultTabController(
      length: 8,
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
                      'الفلاتر والتأثيرات',
                      style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    tooltip: 'طريقة الاستخدام',
                    onPressed: () => showHelpDialog(
                      context,
                      'الفلاتر والتأثيرات',
                      '• فلاتر: دوس على أي فلتر وهيتطبق على الفيديو كله فورًا.\n'
                      '• السرعة: اختار نسبة السرعة (أبطأ/أسرع) وطبّق.\n'
                      '• موسيقى: اختار ملف صوت من جهازك ليتحط كخلفية للفيديو.\n'
                      '• تدوير: دوّر أو اقلب الفيديو بزاوية معينة.\n'
                      '• تلاشي: يضيف تلاشي (fade in/out) في بداية ونهاية الفيديو.\n'
                      '• حذف جزء: حرّك طرفي الشريط لتحديد الجزء اللي عايز تشيله من المنتصف.\n'
                      '• علامة مائية: اختار صورة/شعار وحدد مكانها وشفافيتها.\n'
                      '• تثبيت: يقلل الاهتزاز في الفيديو (مفيد لو مصوّر بإيدك).\n\n'
                      'كل أداة بتطبّق فورًا على الفيديو، وتقدر تتراجع عنها بزرار "تراجع" أعلى شاشة المونتاج.',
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
                Tab(text: 'فلاتر'),
                Tab(text: 'السرعة'),
                Tab(text: 'موسيقى'),
                Tab(text: 'تدوير'),
                Tab(text: 'تلاشي'),
                Tab(text: 'حذف جزء'),
                Tab(text: 'علامة مائية'),
                Tab(text: 'تثبيت'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildFiltersTab(),
                  _buildSpeedTab(),
                  SingleChildScrollView(child: _buildMusicTab()),
                  _buildRotateTab(),
                  SingleChildScrollView(child: _buildFadeTab()),
                  SingleChildScrollView(child: _buildRemoveSegmentTab()),
                  SingleChildScrollView(child: _buildWatermarkTab()),
                  SingleChildScrollView(child: _buildStabilizeTab()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFiltersTab() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.95,
      ),
      itemCount: _filters.length,
      itemBuilder: (context, i) {
        final f = _filters[i];
        return GestureDetector(
          onTap: () => Navigator.pop(context, {'action': 'filter', 'filterType': f.id}),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade200),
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
                  icon: f.icon,
                  size: 52,
                  gradientColors: AppGradients.cycle[i % AppGradients.cycle.length],
                  iconSize: 24,
                ),
                const SizedBox(height: 8),
                Text(f.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSpeedTab() {
    final speeds = [0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 2.0];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'اختر سرعة الفيديو (أقل من 1x = سلو موشن، أكبر من 1x = فاست فورورد)',
          style: TextStyle(color: Colors.grey),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: speeds.map((s) {
            return ActionChip(
              label: Text('${s}x'),
              onPressed: () => Navigator.pop(context, {'action': 'speed', 'factor': s}),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildMusicTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: () async {
              final file = await FilePicker.pickFile(type: FileType.audio);
              if (file == null || file.path == null) return;
              if (!mounted) return;
              Navigator.pop(context, {
                'action': 'music',
                'path': file.path!,
                'volume': _musicVolume,
                'keepOriginal': _keepOriginalAudio,
              });
            },
            icon: const Icon(Icons.music_note),
            label: const Text('اختر ملف موسيقى'),
          ),
          const SizedBox(height: 20),
          const Text('مستوى صوت الموسيقى'),
          Slider(
            value: _musicVolume,
            min: 0,
            max: 1,
            divisions: 20,
            label: _musicVolume.toStringAsFixed(2),
            onChanged: (v) => setState(() => _musicVolume = v),
          ),
          SwitchListTile(
            title: const Text('الاحتفاظ بصوت الفيديو الأصلي'),
            value: _keepOriginalAudio,
            onChanged: (v) => setState(() => _keepOriginalAudio = v),
          ),
          const Divider(height: 32),
          const Text(
            'لو في ضوضاء خلفية (زي صوت الهاتف أثناء اللعب)، تقدر تقلل الضوضاء من صوت الفيديو:',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context, {'action': 'denoise'}),
            icon: const Icon(Icons.graphic_eq_rounded),
            label: const Text('تقليل ضوضاء الصوت'),
          ),
          const SizedBox(height: 8),
          const Text(
            'تنويه: استخدم موسيقى خالية من حقوق الملكية عشان يوتيوب أو تيك توك ميعملوش Claim على الفيديو.',
            style: TextStyle(color: Colors.orange, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildRotateTab() {
    final options = [
      ('rotate90cw', 'تدوير 90° يمين', Icons.rotate_right),
      ('rotate90ccw', 'تدوير 90° شمال', Icons.rotate_left),
      ('rotate180', 'تدوير 180°', Icons.screen_rotation),
      ('flipH', 'قلب أفقي', Icons.flip),
      ('flipV', 'قلب رأسي', Icons.flip_camera_android),
    ];
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: options.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final o = options[i];
        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => Navigator.pop(context, {'action': 'rotate', 'mode': o.$1}),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  SquircleIcon(
                    icon: o.$3,
                    size: 44,
                    gradientColors: AppGradients.cycle[i % AppGradients.cycle.length],
                    iconSize: 20,
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Text(o.$2, style: const TextStyle(fontWeight: FontWeight.w600))),
                  Icon(Icons.chevron_left_rounded, color: Colors.grey.shade400),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFadeTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('مدة التلاشي عند الدخول: ${_fadeIn.toStringAsFixed(1)} ثانية'),
          Slider(
            value: _fadeIn,
            min: 0,
            max: 5,
            divisions: 10,
            onChanged: (v) => setState(() => _fadeIn = v),
          ),
          const SizedBox(height: 16),
          Text('مدة التلاشي عند الخروج: ${_fadeOut.toStringAsFixed(1)} ثانية'),
          Slider(
            value: _fadeOut,
            min: 0,
            max: 5,
            divisions: 10,
            onChanged: (v) => setState(() => _fadeOut = v),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, {
              'action': 'fade',
              'fadeIn': _fadeIn,
              'fadeOut': _fadeOut,
            }),
            child: const Text('تطبيق التلاشي'),
          ),
        ],
      ),
    );
  }

  Widget _buildRemoveSegmentTab() {
    final d = widget.videoDuration;
    if (d <= 0) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('مدة الفيديو مش متاحة دلوقتي', style: TextStyle(color: Colors.grey)),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'حدد الجزء اللي عايز تشيله من منتصف الفيديو (مش من البداية أو النهاية)، '
            'وهنوصل الجزء اللي قبله بالجزء اللي بعده في فيديو واحد متصل:',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Text(
            'هيتشال من ${_cutRange.start.toStringAsFixed(1)}s لـ ${_cutRange.end.toStringAsFixed(1)}s',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          RangeSlider(
            values: _cutRange,
            min: 0,
            max: d,
            divisions: d > 1 ? d.toInt() : 1,
            labels: RangeLabels(
              '${_cutRange.start.toStringAsFixed(1)}s',
              '${_cutRange.end.toStringAsFixed(1)}s',
            ),
            onChanged: (v) => setState(() => _cutRange = v),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _cutRange.end > _cutRange.start
                ? () => Navigator.pop(context, {
                      'action': 'removeSegment',
                      'cutStart': _cutRange.start,
                      'cutEnd': _cutRange.end,
                    })
                : null,
            child: const Text('حذف هذا الجزء'),
          ),
        ],
      ),
    );
  }

  Widget _buildWatermarkTab() {
    final positions = [
      ('topLeft', 'أعلى يسار'),
      ('topRight', 'أعلى يمين'),
      ('bottomLeft', 'أسفل يسار'),
      ('bottomRight', 'أسفل يمين'),
    ];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('إضافة شعار أو علامة مائية (صورة PNG يفضل تكون شفافة) فوق الفيديو:'),
          const SizedBox(height: 14),
          const Text('مكان الشعار', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: positions.map((p) {
              final selected = _watermarkPosition == p.$1;
              return ChoiceChip(
                label: Text(p.$2),
                selected: selected,
                onSelected: (_) => setState(() => _watermarkPosition = p.$1),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('شفافية الشعار'),
          Slider(
            value: _watermarkOpacity,
            min: 0.2,
            max: 1,
            divisions: 16,
            label: _watermarkOpacity.toStringAsFixed(2),
            onChanged: (v) => setState(() => _watermarkOpacity = v),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            onPressed: () async {
              final file = await FilePicker.pickFile(type: FileType.image);
              if (file == null || file.path == null) return;
              if (!mounted) return;
              Navigator.pop(context, {
                'action': 'watermark',
                'path': file.path!,
                'position': _watermarkPosition,
                'opacity': _watermarkOpacity,
              });
            },
            icon: const Icon(Icons.image_rounded),
            label: const Text('اختر صورة الشعار وطبّق'),
          ),
        ],
      ),
    );
  }

  Widget _buildStabilizeTab() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'لو الفيديو فيه اهتزاز بسيط (مثلاً لقطات متحركة من الموبايل)، '
            'الأداة دي بتحاول تثبّت الصورة تلقائيًا.',
            style: TextStyle(color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Center(
            child: SquircleIcon(
              icon: Icons.vibration_rounded,
              size: 90,
              gradientColors: AppGradients.indigo,
              iconSize: 42,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, {'action': 'stabilize'}),
            child: const Text('ثبّت الفيديو'),
          ),
        ],
      ),
    );
  }
}

class _FilterOption {
  final String id;
  final String label;
  final IconData icon;
  const _FilterOption(this.id, this.label, this.icon);
}
