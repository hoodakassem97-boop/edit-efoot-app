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

    // دمج النص الأساسي كنص فعلي داخل الفيديو عبر FFmpeg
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
            Tex
