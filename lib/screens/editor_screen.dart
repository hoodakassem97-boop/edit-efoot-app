import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:gal/gal.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../models/platform_preset.dart';
import '../services/ffmpeg_service.dart';
import '../services/ai_service.dart';
import '../services/settings_store.dart';
import '../services/export_history_store.dart';
import '../widgets/overlay_templates.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/app_back_button.dart';
import '../utils/navigation.dart';
import 'templates_screen.dart';
import 'settings_screen.dart';
import 'effects_screen.dart';
import 'player_card_screen.dart';
import 'extras_screen.dart';

class EditorScreen extends StatefulWidget {
  final File videoFile;
  final PlatformPreset preset;

  const EditorScreen({super.key, required this.videoFile, required this.preset});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late VideoPlayerController _controller;
  late File _currentFile;
  bool _isProcessing = false;
  String _statusMessage = '';
  double _progress = 0; // 0..1 لو العملية بتدعم نسبة تقدم فعلية

  double _trimStart = 0;
  double _trimEnd = 0;
  double _videoDuration = 0;

  OverlayTemplateType? _overlayType;
  String _overlayPrimary = '';
  String _overlaySecondary = '';

  // سجل التراجع: كل خطوة بتعدل الفيديو بتحفظ النسخة اللي قبلها هنا
  final List<File> _undoHistory = [];

  @override
  void initState() {
    super.initState();
    _currentFile = widget.videoFile;
    _initPlayer(_currentFile);
  }

  Future<void> _initPlayer(File file) async {
    _controller = VideoPlayerController.file(file);
    await _controller.initialize();
    _controller.addListener(_onPlayerChanged);
    setState(() {
      _videoDuration = _controller.value.duration.inMilliseconds / 1000;
      _trimEnd = _videoDuration;
    });
  }

  void _onPlayerChanged() {
    if (mounted) setState(() {});
  }

  void _togglePlayPause() {
    if (_controller.value.isPlaying) {
      _controller.pause();
    } else {
      _controller.play();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// بتتسجل قبل أي عملية بتغيّر الفيديو عشان نقدر نرجع خطوة لو احتجنا
  void _pushUndo() {
    _undoHistory.add(_currentFile);
    if (_undoHistory.length > 10) _undoHistory.removeAt(0);
  }

  Future<void> _undo() async {
    if (_undoHistory.isEmpty) return;
    final previous = _undoHistory.removeLast();
    await _controller.pause();
    await _controller.dispose();
    _currentFile = previous;
    await _initPlayer(_currentFile);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم التراجع لآخر خطوة ↩️')),
    );
  }

  Future<void> _swapCurrentFile(String? newPath) async {
    if (newPath == null) return;
    await _controller.pause();
    await _controller.dispose();
    _currentFile = File(newPath);
    await _initPlayer(_currentFile);
  }

  /// بتعرض رسالة فشل مع إمكانية مشاهدة لوج FFmpeg الحقيقي لو موجود
  void _showFailure(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: FfmpegService.lastErrorLog == null
            ? null
            : SnackBarAction(
                label: 'تفاصيل',
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('تفاصيل الخطأ'),
                      content: SingleChildScrollView(
                        child: Text(
                          FfmpegService.lastErrorLog ?? '',
                          style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('إغلاق'),
                        ),
                      ],
                    ),
                  );
                },
              ),
      ),
    );
  }

  Future<void> _applyTrim() async {
    _pushUndo();
    setState(() {
      _isProcessing = true;
      _progress = 0;
      _statusMessage = 'جاري قص الفيديو...';
    });
    final result = await FfmpegService.trim(
      inputPath: _currentFile.path,
      startSeconds: _trimStart,
      endSeconds: _trimEnd,
      onProgress: (p) {
        if (mounted) {
          setState(() {
            _progress = p;
            _statusMessage = 'جاري قص الفيديو... ${(p * 100).toStringAsFixed(0)}%';
          });
        }
      },
    );
    if (result != null) {
      await _swapCurrentFile(result);
    } else {
      _undoHistory.removeLast();
      _showFailure('حصل خطأ أثناء القص');
    }
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _applyFitToPlatform() async {
    _pushUndo();
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري تحويل النسبة لمقاس ${widget.preset.labelAr}...';
    });
    final result = await FfmpegService.fitToPlatform(
      inputPath: _currentFile.path,
      preset: widget.preset,
    );
    if (result != null) {
      await _swapCurrentFile(result);
    } else {
      _undoHistory.removeLast();
      _showFailure('حصل خطأ أثناء تحويل النسبة');
    }
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _pickOverlayTemplate() async {
    final result = await pushSmooth<Map<String, dynamic>>(
      context,
      const TemplatesScreen(),
    );
    if (result == null) return;
    setState(() {
      _overlayType = result['type'] as OverlayTemplateType;
      _overlayPrimary = result['primary'] as String;
      _overlaySecondary = result['secondary'] as String;
    });

    // دمج النص الأساسي كنص فعلي داخل الفيديو عبر FFmpeg
    if (_overlayPrimary.isNotEmpty) {
      _pushUndo();
      setState(() {
        _isProcessing = true;
        _statusMessage = 'جاري إضافة القالب...';
      });
      final output = await FfmpegService.addTextOverlay(
        inputPath: _currentFile.path,
        text: _overlayPrimary,
        position: 'bottom',
      );
      if (output != null) {
        await _swapCurrentFile(output);
      } else {
        _undoHistory.removeLast();
        _showFailure('حصل خطأ أثناء إضافة القالب');
      }
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _openEffects() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => EffectsScreen(videoDuration: _videoDuration),
    );
    if (result == null) return;

    _pushUndo();
    setState(() {
      _isProcessing = true;
      _progress = 0;
      _statusMessage = 'جاري تطبيق التأثير...';
    });

    String? output;
    try {
      switch (result['action']) {
        case 'filter':
          output = await FfmpegService.applyFilter(
            inputPath: _currentFile.path,
            filterType: result['filterType'] as String,
          );
          break;
        case 'speed':
          output = await FfmpegService.changeSpeed(
            inputPath: _currentFile.path,
            speedFactor: result['factor'] as double,
          );
          break;
        case 'music':
          output = await FfmpegService.addBackgroundMusic(
            inputPath: _currentFile.path,
            musicPath: result['path'] as String,
            musicVolume: result['volume'] as double,
            keepOriginalAudio: result['keepOriginal'] as bool,
          );
          break;
        case 'denoise':
          output = await FfmpegService.reduceNoise(inputPath: _currentFile.path);
          break;
        case 'rotate':
          output = await FfmpegService.rotateOrFlip(
            inputPath: _currentFile.path,
            mode: result['mode'] as String,
          );
          break;
        case 'fade':
          output = await FfmpegService.fadeInOut(
            inputPath: _currentFile.path,
            videoDurationSeconds: _videoDuration,
            fadeInSeconds: result['fadeIn'] as double,
            fadeOutSeconds: result['fadeOut'] as double,
          );
          break;
        case 'removeSegment':
          output = await FfmpegService.removeSegment(
            inputPath: _currentFile.path,
            cutStart: result['cutStart'] as double,
            cutEnd: result['cutEnd'] as double,
            totalDurationSeconds: _videoDuration,
          );
          break;
        case 'watermark':
          output = await FfmpegService.addWatermark(
            inputPath: _currentFile.path,
            imagePath: result['path'] as String,
            position: result['position'] as String,
            opacity: result['opacity'] as double,
          );
          break;
        case 'stabilize':
          output = await FfmpegService.stabilize(inputPath: _currentFile.path);
          break;
      }

      if (output == null) throw Exception('فشل تطبيق التأثير');

      await _swapCurrentFile(output);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تطبيق التأثير بنجاح ✅')),
      );
    } catch (e) {
      if (_undoHistory.isNotEmpty) _undoHistory.removeLast();
      _showFailure('حصل خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _openPlayerCard() async {
    final result = await pushSmooth<Map<String, dynamic>>(
      context,
      PlayerCardScreen(videoDuration: _videoDuration),
    );
    if (result == null) return;

    _pushUndo();
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري إضافة الكارت...';
    });
    final output = await FfmpegService.addTimedOverlay(
      inputPath: _currentFile.path,
      overlayImagePath: result['imagePath'] as String,
      position: result['position'] as String,
      startSeconds: result['start'] as double,
      endSeconds: result['end'] as double,
    );
    if (output != null) {
      await _swapCurrentFile(output);
    } else {
      if (_undoHistory.isNotEmpty) _undoHistory.removeLast();
      _showFailure('فشل إضافة الكارت للفيديو');
    }
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _openExtras() async {
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ExtrasScreen(videoDuration: _videoDuration),
    );
    if (result == null) return;

    _pushUndo();
    setState(() {
      _isProcessing = true;
      _progress = 0;
      _statusMessage = 'جاري التنفيذ...';
    });

    String? output;
    try {
      switch (result['action']) {
        case 'sticker':
          setState(() => _statusMessage = 'جاري إضافة الستيكر...');
          output = await FfmpegService.addTimedOverlay(
            inputPath: _currentFile.path,
            overlayImagePath: result['imagePath'] as String,
            position: result['position'] as String,
            startSeconds: result['start'] as double,
            endSeconds: result['end'] as double,
          );
          break;
        case 'animatedText':
          setState(() => _statusMessage = 'جاري إضافة النص المتحرك...');
          output = await FfmpegService.addAnimatedText(
            inputPath: _currentFile.path,
            text: result['text'] as String,
            animation: result['animation'] as String,
            startSeconds: result['start'] as double,
            endSeconds: result['end'] as double,
          );
          break;
        case 'zoomPunch':
          setState(() => _statusMessage = 'جاري تطبيق زووم بنش...');
          output = await FfmpegService.zoomPunch(
            inputPath: _currentFile.path,
            intensity: result['intensity'] as double,
          );
          break;
        case 'generatedMusic':
          setState(() => _statusMessage = 'جاري توليد الموسيقى...');
          final musicPath = await FfmpegService.generateMusic(
            mood: result['mood'] as String,
            durationSeconds: result['duration'] as double,
          );
          if (musicPath == null) throw Exception('فشل توليد الموسيقى');
          setState(() => _statusMessage = 'جاري دمج الموسيقى مع الفيديو...');
          output = await FfmpegService.addBackgroundMusic(
            inputPath: _currentFile.path,
            musicPath: musicPath,
            musicVolume: result['volume'] as double,
            keepOriginalAudio: result['keepOriginal'] as bool,
          );
          break;
        case 'sfx':
          setState(() => _statusMessage = 'جاري توليد المؤثر الصوتي...');
          final sfxPath = await FfmpegService.generateSfx(type: result['sfxType'] as String);
          if (sfxPath == null) throw Exception('فشل توليد المؤثر الصوتي');
          setState(() => _statusMessage = 'جاري دمج المؤثر مع الفيديو...');
          output = await FfmpegService.addSfxAt(
            inputPath: _currentFile.path,
            sfxPath: sfxPath,
            atSeconds: result['atSeconds'] as double,
          );
          break;
      }

      if (output == null) throw Exception('فشلت العملية');

      await _swapCurrentFile(output);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم التنفيذ بنجاح ✅')),
      );
    } catch (e) {
      if (_undoHistory.isNotEmpty) _undoHistory.removeLast();
      _showFailure('حصل خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<String?> _requireApiKey() async {
    final key = await SettingsStore.getApiKey();
    if (key == null && mounted) {
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('محتاج مفتاح API'),
          content: const Text(
            'ميزات الذكاء الاصطناعي (الترجمة التلقائية واقتراح النصوص) بتشتغل عن طريق '
            'حساب OpenAI بتاعك إنت. التطبيق مبيجيش بمفتاح جاهز لأسباب أمان وخصوصية — '
            'كل مستخدم بيستخدم حسابه هو ويتحاسب حسب استهلاكه فقط. تحب تروح لصفحة '
            'الإعدادات تضيف مفتاحك دلوقتي؟',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('الإعدادات')),
          ],
        ),
      );
      if (go == true && mounted) {
        await pushSmooth(context, const SettingsScreen());
        return SettingsStore.getApiKey();
      }
      return null;
    }
    return key;
  }

  Future<void> _generateAiCaptions() async {
    final apiKey = await _requireApiKey();
    if (apiKey == null) return;

    _pushUndo();
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري استخراج الصوت...';
    });

    try {
      final audioPath = await FfmpegService.extractAudio(inputPath: _currentFile.path);
      if (audioPath == null) throw Exception('فشل استخراج الصوت من الفيديو');

      setState(() => _statusMessage = 'جاري تفريغ الكلام بالذكاء الاصطناعي...');
      final srtContent = await AiService.transcribeToSrt(
        audioFile: File(audioPath),
        apiKey: apiKey,
      );

      final dir = await getTemporaryDirectory();
      final srtFile = File('${dir.path}/footedit_captions_${DateTime.now().millisecondsSinceEpoch}.srt');
      await srtFile.writeAsString(srtContent);

      setState(() => _statusMessage = 'جاري دمج الترجمة مع الفيديو...');
      final output = await FfmpegService.burnSubtitles(
        inputPath: _currentFile.path,
        srtPath: srtFile.path,
      );
      if (output == null) throw Exception('فشل دمج الترجمة مع الفيديو');

      await _swapCurrentFile(output);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إضافة الترجمة التلقائية بنجاح ✅')),
      );
    } catch (e) {
      if (_undoHistory.isNotEmpty) _undoHistory.removeLast();
      _showFailure('حصل خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _suggestAiBannerText() async {
    final apiKey = await _requireApiKey();
    if (apiKey == null) return;
    if (!mounted) return;

    final descController = TextEditingController();
    final description = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('وصف اللحظة'),
        content: TextField(
          controller: descController,
          decoration: const InputDecoration(
            hintText: 'مثال: هدف قاتل في الدقيقة 90 في مباراة النهائي',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, descController.text),
            child: const Text('اقترح نص'),
          ),
        ],
      ),
    );
    if (description == null || description.trim().isEmpty) return;

    setState(() {
      _isProcessing = true;
      _statusMessage = 'الذكاء الاصطناعي بيفكر في نص مناسب...';
    });

    try {
      final suggestion = await AiService.suggestBannerText(
        description: description,
        apiKey: apiKey,
      );
      setState(() => _isProcessing = false);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('النص المقترح'),
          content: Text(suggestion, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('دمج مع الفيديو')),
          ],
        ),
      );
      if (confirmed != true) return;

      _pushUndo();
      setState(() {
        _isProcessing = true;
        _statusMessage = 'جاري دمج النص مع الفيديو...';
      });
      final output = await FfmpegService.addTextOverlay(
        inputPath: _currentFile.path,
        text: suggestion,
        position: 'top',
      );
      if (output != null) {
        await _swapCurrentFile(output);
      } else {
        _undoHistory.removeLast();
        _showFailure('فشل دمج النص مع الفيديو');
      }
    } catch (e) {
      _showFailure('حصل خطأ: $e');
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _exportAndSave() async {
    setState(() {
      _isProcessing = true;
      _progress = 0;
      _statusMessage = 'جاري التصدير النهائي بجودة عالية...';
    });
    final fileName = 'footedit_${DateTime.now().millisecondsSinceEpoch}';
    final finalPath = await FfmpegService.exportFinal(
      inputPath: _currentFile.path,
      fileName: fileName,
      videoDurationSeconds: _videoDuration,
      onProgress: (p) {
        if (mounted) {
          setState(() {
            _progress = p;
            _statusMessage = 'جاري التصدير... ${(p * 100).toStringAsFixed(0)}%';
          });
        }
      },
    );
    if (mounted) setState(() => _isProcessing = false);

    if (finalPath == null) {
      _showFailure('حدث خطأ أثناء التصدير');
      return;
    }

    await ExportHistoryStore.add(finalPath);
    await Gal.putVideo(finalPath);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم الحفظ في معرض الصور بنجاح ✅')),
    );

    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.share),
              title: const Text('مشاركة الفيديو'),
              onTap: () {
                Navigator.pop(context);
                Share.shareXFiles([XFile(finalPath)]);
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
        leading: const AppBackButton(),
        title: Text('المحرر — ${widget.preset.labelAr}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo_rounded),
            tooltip: 'تراجع',
            onPressed: _undoHistory.isEmpty || _isProcessing ? null : _undo,
          ),
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'إعدادات الذكاء الاصطناعي',
            onPressed: () => pushSmooth(context, const SettingsScreen()),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(color: Colors.black),
                if (_controller.value.isInitialized)
                  GestureDetector(
                    onTap: _togglePlayPause,
                    child: AspectRatio(
                      aspectRatio: _controller.value.aspectRatio,
                      child: VideoPlayer(_controller),
                    ),
                  )
                else
                  const CircularProgressIndicator(),
                if (_controller.value.isInitialized && !_controller.value.isPlaying)
                  GestureDetector(
                    onTap: _togglePlayPause,
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: Colors.black45,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: const Icon(Icons.play_arrow, color: Colors.white, size: 40),
                    ),
                  ),
                if (_overlayType != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: OverlayTemplateWidget(
                        type: _overlayType!,
                        primaryText: _overlayPrimary,
                        secondaryText: _overlaySecondary,
                      ),
                    ),
                  ),
                if (_isProcessing)
                  Container(
                    color: Colors.black54,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 64,
                            height: 64,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              value: _progress > 0 ? _progress : null,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(_statusMessage, style: const TextStyle(color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (_controller.value.isInitialized && _videoDuration > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: RangeSlider(
                values: RangeValues(_trimStart, _trimEnd),
                min: 0,
                max: _videoDuration,
                divisions: _videoDuration > 1 ? _videoDuration.toInt() : 1,
                labels: RangeLabels(
                  '${_trimStart.toStringAsFixed(1)}s',
                  '${_trimEnd.toStringAsFixed(1)}s',
                ),
                onChanged: (values) {
                  setState(() {
                    _trimStart = values.start;
                    _trimEnd = values.end;
                  });
                },
              ),
            ),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _ToolButton(
                  icon: Icons.content_cut_rounded,
                  label: 'قص',
                  gradientColors: AppGradients.blue,
                  onTap: _isProcessing ? null : _applyTrim,
                ),
                _ToolButton(
                  icon: Icons.aspect_ratio_rounded,
                  label: 'تحويل النسبة',
                  gradientColors: AppGradients.purple,
                  onTap: _isProcessing ? null : _applyFitToPlatform,
                ),
                _ToolButton(
                  icon: Icons.dashboard_customize_rounded,
                  label: 'قوالب',
                  gradientColors: AppGradients.orange,
                  onTap: _isProcessing ? null : _pickOverlayTemplate,
                ),
                _ToolButton(
                  icon: Icons.auto_fix_high_rounded,
                  label: 'فلاتر وتأثيرات',
                  gradientColors: AppGradients.pink,
                  onTap: _isProcessing ? null : _openEffects,
                ),
                _ToolButton(
                  icon: Icons.badge_rounded,
                  label: 'كارت لاعب/مدرب',
                  gradientColors: AppGradients.yellow,
                  onTap: _isProcessing ? null : _openPlayerCard,
                ),
                _ToolButton(
                  icon: Icons.auto_awesome_motion_rounded,
                  label: 'إضافات برو',
                  gradientColors: AppGradients.red,
                  onTap: _isProcessing ? null : _openExtras,
                ),
                _ToolButton(
                  icon: Icons.subtitles_rounded,
                  label: 'ترجمة AI',
                  gradientColors: AppGradients.teal,
                  onTap: _isProcessing ? null : _generateAiCaptions,
                ),
                _ToolButton(
                  icon: Icons.psychology_rounded,
                  label: 'اقتراح نص AI',
                  gradientColors: AppGradients.indigo,
                  onTap: _isProcessing ? null : _suggestAiBannerText,
                ),
                _ToolButton(
                  icon: Icons.file_download_done_rounded,
                  label: 'تصدير وحفظ',
                  gradientColors: AppGradients.green,
                  onTap: _isProcessing ? null : _exportAndSave,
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

class _ToolButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlight;
  final List<Color> gradientColors;

  const _ToolButton({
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
              width: 80,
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
