import 'package:flutter/material.dart';

/// غلاف موحّد لكل أدوات التعديل: بيحوّل أي أداة لقائمة سفلية (Bottom Sheet)
/// بتتفتح فوق الفيديو/الصورة مباشرة زي كاب كات، بدل ما تاخد المستخدم
/// لصفحة كاملة جديدة ويضيع منه المعاينة اللي بيشتغل عليها.
class ToolSheet extends StatelessWidget {
  final String title;
  final Widget child;
  final double heightFraction;

  const ToolSheet({
    super.key,
    required this.title,
    required this.child,
    this.heightFraction = 0.64,
  });

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * heightFraction;
    return Container(
      height: height,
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
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

/// دالة مساعدة موحّدة لفتح أي أداة كقائمة سفلية فوق الشاشة الحالية
/// (الفيديو أو الصورة بيفضلوا ظاهرين خلفها بدل ما يختفوا بالكامل)
Future<T?> showToolSheet<T>(BuildContext context, Widget sheet) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => sheet,
  );
}
