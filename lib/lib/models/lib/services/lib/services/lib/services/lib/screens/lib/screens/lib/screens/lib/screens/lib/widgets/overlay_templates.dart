import 'package:flutter/material.dart';

/// قوالب تصميم أصلية (غير مأخوذة من أي شركة) مناسبة لفيديوهات
/// هايلايتس وألعاب كرة القدم: بانر هدف، نتيجة، هايلايتس، مقارنة لاعبين.
/// كل قالب عبارة عن Widget يترسم فوق الفيديو، ويتحول لاحقًا لصورة PNG
/// شفافة عشان ffmpeg يدمجها مع الفيديو (overlayImage في FfmpegService).

enum OverlayTemplateType { goal, win, lose, highlights, scoreCompare, subscribe }

class OverlayTemplate {
  final OverlayTemplateType type;
  final String nameAr;
  final IconData icon;
  const OverlayTemplate(this.type, this.nameAr, this.icon);

  static const List<OverlayTemplate> library = [
    OverlayTemplate(OverlayTemplateType.goal, 'بانر هدف ⚽', Icons.sports_soccer),
    OverlayTemplate(OverlayTemplateType.win, 'بانر فوز 🏆', Icons.emoji_events),
    OverlayTemplate(OverlayTemplateType.lose, 'بانر خسارة', Icons.sentiment_dissatisfied),
    OverlayTemplate(OverlayTemplateType.highlights, 'شريط هايلايتس', Icons.movie_filter),
    OverlayTemplate(OverlayTemplateType.scoreCompare, 'مقارنة نتيجة', Icons.compare_arrows),
    OverlayTemplate(OverlayTemplateType.subscribe, 'تذكير اشتراك', Icons.notifications_active),
  ];
}

/// ويدجت المعاينة اللي بتتحط فوق الفيديو في شاشة المحرر
class OverlayTemplateWidget extends StatelessWidget {
  final OverlayTemplateType type;
  final String primaryText;
  final String secondaryText;

  const OverlayTemplateWidget({
    super.key,
    required this.type,
    this.primaryText = '',
    this.secondaryText = '',
  });

  @override
  Widget build(BuildContext context) {
    switch (type) {
      case OverlayTemplateType.goal:
        return _bannerBadge(
          text: primaryText.isEmpty ? 'GOAL!' : primaryText,
          colors: const [Color(0xFF00E676), Color(0xFF00897B)],
          icon: Icons.sports_soccer,
        );
      case OverlayTemplateType.win:
        return _bannerBadge(
          text: primaryText.isEmpty ? 'VICTORY' : primaryText,
          colors: const [Color(0xFFFFD700), Color(0xFFFF8F00)],
          icon: Icons.emoji_events,
        );
      case OverlayTemplateType.lose:
        return _bannerBadge(
          text: primaryText.isEmpty ? 'DEFEAT' : primaryText,
          colors: const [Color(0xFF616161), Color(0xFF263238)],
          icon: Icons.sentiment_dissatisfied,
        );
      case OverlayTemplateType.highlights:
        return _lowerThird(
          title: primaryText.isEmpty ? 'HIGHLIGHTS' : primaryText,
          subtitle: secondaryText,
        );
      case OverlayTemplateType.scoreCompare:
        return _scoreBar(left: primaryText, right: secondaryText);
      case OverlayTemplateType.subscribe:
        return _subscribeBanner(text: primaryText.isEmpty ? 'اشترك في القناة 🔔' : primaryText);
    }
  }

  Widget _bannerBadge({
    required String text,
    required List<Color> colors,
    required IconData icon,
  }) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 34),
            const SizedBox(width: 12),
            Text(
              text,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _lowerThird({required String title, required String subtitle}) {
    return Align(
      alignment: Alignment.bottomLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 90, left: 0),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xDD1B5E20), Color(0x001B5E20)],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style: const TextStyle(
                    color: Colors.white, fontSize: 28, fontWeight: FontWeight.w900)),
            if (subtitle.isNotEmpty)
              Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 16)),
          ],
        ),
      ),
    );
  }

  Widget _scoreBar({required String left, required String right}) {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        margin: const EdgeInsets.only(top: 40),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(left, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: Text('-', style: TextStyle(color: Colors.white54, fontSize: 26)),
            ),
            Text(right, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Widget _subscribeBanner({required String text}) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 40),
        padding: const EdgeInsets.symmetric(vertical: 12),
        color: Colors.red.withOpacity(0.85),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}
