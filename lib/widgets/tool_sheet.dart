import 'package:flutter/material.dart';

/// غلاف موحّد لكل أدوات التعديل: بيحوّل أي أداة لقائمة سفلية (Bottom Sheet)
/// بتتفتح فوق الفيديو/الصورة مباشرة زي كاب كات، بدل ما تاخد المستخدم
/// لصفحة كاملة جديدة ويضيع منه المعاينة اللي بيشتغل عليها.
class ToolSheet extends StatelessWidget {
  final String title;
  final Widget child;
  final double heightFraction;

  /// نص شرح طريقة الاستخدام بالخطوات — لو موجود، بيظهر زرار (ℹ️) بجانب العنوان
  final String? helpText;

  const ToolSheet({
    super.key,
    required this.title,
    required this.child,
    this.heightFraction = 0.64,
    this.helpText,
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
                if (helpText != null)
                  IconButton(
                    icon: const Icon(Icons.info_outline_rounded),
                    tooltip: 'طريقة الاستخدام',
                    onPressed: () => showHelpDialog(context, title, helpText!),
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

/// نافذة موحّدة لعرض شرح طريقة استخدام أي أداة بالخطوات بالظبط
void showHelpDialog(BuildContext context, String title, String helpText) {
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: Colors.green),
          const SizedBox(width: 8),
          Expanded(child: Text('طريقة استخدام: $title')),
        ],
      ),
      content: SingleChildScrollView(
        child: Text(helpText, style: const TextStyle(height: 1.5)),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('تمام، فهمت'),
        ),
      ],
    ),
  );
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
