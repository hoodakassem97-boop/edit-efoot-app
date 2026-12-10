import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../models/platform_preset.dart';
import '../services/ffmpeg_service.dart';
import '../services/ai_service.dart';
import '../services/settings_store.dart';
import '../widgets/overlay_templates.dart';
import 'templates_screen.dart';
import 'settings_screen.dart';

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

  double _trimStart = 0;
  double _trimEnd = 0;
  double _videoDuration = 0;

  OverlayTemplateType? _overlayType;
  String _overlayPrimary = '';
  String _overlaySecondary = '';

  @override
  void initState() {
    super.initState();
    _currentFile = widget.videoFile;
    _initPlayer(_currentFile);
  }

  Future<void> _initPlayer(File file) async {
    _controller = VideoPlayerController.file(file);
    await _controller.initialize();
    setState(() {
      _videoDuration = _controller.value.duration.inMilliseconds / 1000;
      _trimEnd = _videoDuration;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _applyTrim() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري قص الفيديو...';
    });
    final result = await FfmpegService.trim(
      inputPath: _currentFile.path,
      startSeconds: _trimStart,
      endSeconds: _trimEnd,
    );
    if (result != null) {
      await _controller.pause();
      await _controller.dispose();
      _currentFile = File(result);
      await _initPlayer(_currentFile);
    }
    setState(() => _isProcessing = false);
  }

  Future<void> _applyFitToPlatform() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري تحويل النسبة لمقاس ${widget.preset.labelAr}...';
    });
    final result = await FfmpegService.fitToPlatform(
      inputPath: _currentFile.path,
      preset: widget.preset,
    );
    if (result != null) {
      await _controller.pause();
      await _controller.dispose();
      _currentFile = File(result);
      await _initPlayer(_currentFile);
    }
    setState(() => _isProcessing = false);
  }

  Future<void> _pickOverlayTemplate() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => const TemplatesScreen()),
    );
    if (result == null) return;
    setState(() {
      _overlayType = result['type'] as OverlayTemplateType;
      _overlayPrimary = result['primary'] as String;
      _overlaySecondary = result['secondary'] as String;
    });

    if (_overlayPrimary.isNotEmpty) {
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
        await _controller.pause();
        await _controller.dispose();
        _currentFile = File(output);
        await _initPlayer(_currentFile);
      }
      setState(() => _isProcessing = false);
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
            'ميزات الذكاء الاصطناعي محتاجة مفتاح OpenAI API. تحب تروح لصفحة الإعدادات تضيفه دلوقتي؟',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('الإعدادات')),
          ],
        ),
      );
      if (go == true && mounted) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
        return SettingsStore.getApiKey();
      }
      return null;
    }
    return key;
  }  Future<void> _generateAiCaptions() async {
    final apiKey = await _requireApiKey();
    if (apiKey == null) return;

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

      await _controller.pause();
      await _controller.dispose();
      _currentFile = File(output);
      await _initPlayer(_currentFile);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إضافة الترجمة التلقائية بنجاح ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حصل خطأ: $e')),
      );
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
        await _controller.pause();
        await _controller.dispose();
        _currentFile = File(output);
        await _initPlayer(_currentFile);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('حصل خطأ: $e')),
      );
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _exportAndSave() async {
    setState(() {
      _isProcessing = true;
      _statusMessage = 'جاري التصدير النهائي بجودة عالية...';
    });
    final fileName = 'footedit_${DateTime.now().millisecondsSinceEpoch}';
    final finalPath = await FfmpegService.exportFinal(
      inputPath: _currentFile.path,
      fileName: fileName,
    );
    setState(() => _isProcessing = false);

    if (finalPath == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدث خطأ أثناء التصدير')),
      );
      return;
    }

    await GallerySaver.saveVideo(finalPath);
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
        title: Text('المحرر — ${widget.preset.labelAr}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_awesome),
            tooltip: 'إعدادات الذكاء الاصطناعي',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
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
                  AspectRatio(
                    aspectRatio: _controller.value.aspectRatio,
                    child: VideoPlayer(_controller),
                  )
                else
                  const CircularProgressIndicator(),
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
                          const CircularProgressIndicator(color: Colors.white),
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
            height: 90,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _ToolButton(icon: Icons.content_cut, label: 'قص', onTap: _isProcessing ? null : _applyTrim),
                _ToolButton(
                  icon: Icons.aspect_ratio,
                  label: 'تحويل النسبة',
                  onTap: _isProcessing ? null : _applyFitToPlatform,
                ),
                _ToolButton(
                  icon: Icons.dashboard_customize,
                  label: 'قوالب',
                  onTap: _isProcessing ? null : _pickOverlayTemplate,
                ),
                _ToolButton(
                  icon: Icons.subtitles,
                  label: 'ترجمة AI',
                  onTap: _isProcessing ? null : _generateAiCaptions,
                ),
                _ToolButton(
                  icon: Icons.psychology,
                  label: 'اقتراح نص AI',
                  onTap: _isProcessing ? null : _suggestAiBannerText,
                ),
                _ToolButton(
                  icon: Icons.file_download_done,
                  label: 'تصدير وحفظ',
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

  const _ToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 84,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: highlight ? Colors.green.shade600 : Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: highlight ? Colors.white : Colors.black87),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: highlight ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
