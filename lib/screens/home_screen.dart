import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/platform_preset.dart';
import '../utils/navigation.dart';
import '../widgets/squircle_icon.dart';
import 'editor_screen.dart';
import 'exports_screen.dart';
import 'settings_screen.dart';
import 'image_editor_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PlatformPreset _selected = PlatformPreset.all.first;

  Future<void> _requestPermissions() async {
    await [
      Permission.camera,
      Permission.microphone,
      Permission.storage,
      Permission.videos,
      Permission.photos,
    ].request();
  }

  Future<void> _pickVideo() async {
    await _requestPermissions();
    final picker = ImagePicker();
    final video = await picker.pickVideo(source: ImageSource.gallery);
    if (video == null || !mounted) return;
    pushSmooth(
      context,
      EditorScreen(videoFile: File(video.path), preset: _selected),
    );
  }

  Future<void> _recordVideo() async {
    await _requestPermissions();
    final picker = ImagePicker();
    final video = await picker.pickVideo(source: ImageSource.camera);
    if (video == null || !mounted) return;
    pushSmooth(
      context,
      EditorScreen(videoFile: File(video.path), preset: _selected),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit efoot — مونتاج فيديوهات الفوتبول'),
        actions: [
          IconButton(
            icon: const Icon(Icons.video_library_outlined),
            tooltip: 'الفيديوهات المُصدَّرة',
            onPressed: () => pushSmooth(context, const ExportsScreen()),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Row(
                  children: [
                    const SquircleIcon(
                      icon: Icons.sports_soccer,
                      size: 48,
                      gradientColors: AppGradients.green,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Edit efoot',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.home_rounded),
                title: const Text('الرئيسية'),
                onTap: () => Navigator.pop(context),
              ),
              ListTile(
                leading: const Icon(Icons.video_library_outlined),
                title: const Text('الفيديوهات المُصدَّرة'),
                onTap: () {
                  Navigator.pop(context);
                  pushSmooth(context, const ExportsScreen());
                },
              ),
              ListTile(
                leading: const Icon(Icons.image_rounded),
                title: const Text('محرر الصور'),
                onTap: () {
                  Navigator.pop(context);
                  pushSmooth(context, const ImageEditorScreen());
                },
              ),
              ListTile(
                leading: const Icon(Icons.auto_awesome),
                title: const Text('إعدادات الذكاء الاصطناعي'),
                onTap: () {
                  Navigator.pop(context);
                  pushSmooth(context, const SettingsScreen());
                },
              ),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Text(
                  'الإصدار 1.0 — تطبيق مونتاج فيديوهات شخصي',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                  textAlign: TextAlign.center,
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Mahmoud Mossad Kassem',
                  style: TextStyle(color: Colors.black26, fontSize: 9),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اختر منصة النشر',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 118,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: PlatformPreset.all.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, i) {
                    final preset = PlatformPreset.all[i];
                    final isSelected = preset.id == _selected.id;
                    return _PlatformCard(
                      preset: preset,
                      isSelected: isSelected,
                      onTap: () => setState(() => _selected = preset),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SquircleIcon(
                        icon: Icons.sports_soccer,
                        size: 96,
                        gradientColors: AppGradients.green,
                        iconSize: 46,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'نسبة التصدير الحالية: ${_selected.width}×${_selected.height}',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.video_library_rounded,
                      label: 'استيراد فيديو',
                      gradientColors: AppGradients.green,
                      onTap: _pickVideo,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.videocam_rounded,
                      label: 'تسجيل مباشر',
                      gradientColors: AppGradients.blue,
                      onTap: _recordVideo,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<Color> gradientColors;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.gradientColors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SquircleIcon(icon: icon, size: 46, gradientColors: gradientColors, iconSize: 22),
              const SizedBox(height: 8),
              Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlatformCard extends StatelessWidget {
  final PlatformPreset preset;
  final bool isSelected;
  final VoidCallback onTap;

  const _PlatformCard({
    required this.preset,
    required this.isSelected,
    required this.onTap,
  });

  IconData get _icon {
    switch (preset.id) {
      case 'yt_shorts':
      case 'yt_long':
        return Icons.smart_display_rounded;
      case 'tiktok':
        return Icons.music_note_rounded;
      case 'ig_reels':
        return Icons.camera_alt_rounded;
      case 'fb_reels':
        return Icons.facebook_rounded;
      default:
        return Icons.video_collection_rounded;
    }
  }

  List<Color> get _gradient {
    switch (preset.id) {
      case 'yt_shorts':
      case 'yt_long':
        return AppGradients.red;
      case 'tiktok':
        return [const Color(0xFF111827), const Color(0xFF374151)];
      case 'ig_reels':
        return AppGradients.pink;
      case 'fb_reels':
        return AppGradients.blue;
      default:
        return AppGradients.gray;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 100,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.green.shade50 : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? Colors.green.shade400 : Colors.grey.shade200,
            width: isSelected ? 1.6 : 1,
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
              icon: _icon,
              size: 44,
              gradientColors: _gradient,
              selected: isSelected,
              iconSize: 20,
            ),
            const SizedBox(height: 8),
            Text(
              preset.labelAr,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: isSelected ? Colors.green.shade800 : Colors.black87,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
