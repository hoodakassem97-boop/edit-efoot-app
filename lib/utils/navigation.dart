import 'package:flutter/material.dart';

/// انتقال سلس بين الشاشات (Fade + Slide خفيف) عشان التنقل في كل التطبيق
/// يحس بسلاسة زي تطبيقات iOS بدل القفزة المفاجئة لـ MaterialPageRoute العادي
Route<T> smoothRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 260),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.05, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// اختصار بيبعت الشاشة الجديدة بالانتقال السلس (يستخدم بدل Navigator.push)
Future<T?> pushSmooth<T>(BuildContext context, Widget page) {
  return Navigator.push<T>(context, smoothRoute<T>(page));
}
