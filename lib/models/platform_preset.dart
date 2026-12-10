/// الأبعاد والمواصفات الخاصة بكل منصة نشر فيديو
class PlatformPreset {
  final String id;
  final String label;
  final String labelAr;
  final int width;
  final int height;
  final int maxDurationSeconds; // 0 = بدون حد أقصى
  final int fps;

  const PlatformPreset({
    required this.id,
    required this.label,
    required this.labelAr,
    required this.width,
    required this.height,
    required this.maxDurationSeconds,
    required this.fps,
  });

  double get aspectRatio => width / height;
  bool get isVertical => height > width;

  static const List<PlatformPreset> all = [
    PlatformPreset(
      id: 'yt_shorts',
      label: 'YouTube Shorts',
      labelAr: 'يوتيوب شورتس',
      width: 1080,
      height: 1920,
      maxDurationSeconds: 60,
      fps: 30,
    ),
    PlatformPreset(
      id: 'tiktok',
      label: 'TikTok',
      labelAr: 'تيك توك',
      width: 1080,
      height: 1920,
      maxDurationSeconds: 180,
      fps: 30,
    ),
    PlatformPreset(
      id: 'ig_reels',
      label: 'Instagram Reels',
      labelAr: 'انستجرام ريلز',
      width: 1080,
      height: 1920,
      maxDurationSeconds: 90,
      fps: 30,
    ),
    PlatformPreset(
      id: 'fb_reels',
      label: 'Facebook Reels',
      labelAr: 'فيسبوك ريلز',
      width: 1080,
      height: 1920,
      maxDurationSeconds: 90,
      fps: 30,
    ),
    PlatformPreset(
      id: 'yt_long',
      label: 'YouTube (Long)',
      labelAr: 'يوتيوب عادي (طويل)',
      width: 1920,
      height: 1080,
      maxDurationSeconds: 0,
      fps: 60,
    ),
  ];
}
