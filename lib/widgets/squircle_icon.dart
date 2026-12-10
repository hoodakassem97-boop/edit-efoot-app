import 'package:flutter/material.dart';

/// أيقونة بتصميم مربع بحواف دائرية (Squircle) على طراز Xiaomi / iOS
/// تُستخدم في كل أزرار وشبكات الأيقونات بالتطبيق عشان شكل موحّد واحترافي
class SquircleIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final List<Color>? gradientColors;
  final Color? backgroundColor;
  final Color iconColor;
  final double? iconSize;
  final bool selected;

  const SquircleIcon({
    super.key,
    required this.icon,
    this.size = 56,
    this.gradientColors,
    this.backgroundColor,
    this.iconColor = Colors.white,
    this.iconSize,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.32; // نفس نسبة انحناء أيقونات iOS / MIUI
    final baseColor = gradientColors?.first ?? backgroundColor ?? Colors.grey.shade500;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: gradientColors != null
            ? LinearGradient(
                colors: gradientColors!,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: gradientColors == null ? backgroundColor ?? Colors.grey.shade300 : null,
        border: selected ? Border.all(color: Colors.white, width: 2.4) : null,
        boxShadow: [
          BoxShadow(
            color: baseColor.withOpacity(0.32),
            blurRadius: selected ? 14 : 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: iconColor, size: iconSize ?? size * 0.46),
    );
  }
}

/// مجموعة تدرجات ألوان جاهزة لتلوين الأيقونات بشكل متناسق في كل التطبيق
class AppGradients {
  static const List<Color> green = [Color(0xFF34D399), Color(0xFF059669)];
  static const List<Color> blue = [Color(0xFF60A5FA), Color(0xFF2563EB)];
  static const List<Color> orange = [Color(0xFFFBBF24), Color(0xFFEA580C)];
  static const List<Color> purple = [Color(0xFFC084FC), Color(0xFF7C3AED)];
  static const List<Color> pink = [Color(0xFFF472B6), Color(0xFFDB2777)];
  static const List<Color> red = [Color(0xFFF87171), Color(0xFFDC2626)];
  static const List<Color> teal = [Color(0xFF2DD4BF), Color(0xFF0D9488)];
  static const List<Color> indigo = [Color(0xFF818CF8), Color(0xFF4F46E5)];
  static const List<Color> gray = [Color(0xFF9CA3AF), Color(0xFF4B5563)];
  static const List<Color> yellow = [Color(0xFFFDE047), Color(0xFFCA8A04)];

  static const List<List<Color>> cycle = [
    green, blue, orange, purple, pink, red, teal, indigo, yellow,
  ];
}
