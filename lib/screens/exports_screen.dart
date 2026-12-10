import 'dart:io';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/export_history_store.dart';
import '../widgets/squircle_icon.dart';
import '../widgets/app_back_button.dart';

/// شاشة سجل الفيديوهات اللي اتصدرت قبل كده من التطبيق
/// عشان ترجع لأي فيديو صدرته من غير ما تدور عليه في معرض الصور
class ExportsScreen extends StatefulWidget {
  const ExportsScreen({super.key});

  @override
  State<ExportsScreen> createState() => _ExportsScreenState();
}

class _ExportsScreenState extends State<ExportsScreen> {
  List<ExportRecord> _records = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await ExportHistoryStore.getAll();
    // نعرض بس الفيديوهات اللي لسه موجودة فعليًا على الهاتف
    final existing = <ExportRecord>[];
    for (final r in all) {
      if (await File(r.path).exists()) existing.add(r);
    }
    if (!mounted) return;
    setState(() {
      _records = existing;
      _loading = false;
    });
  }

  Future<void> _delete(ExportRecord r) async {
    await ExportHistoryStore.remove(r.path);
    final file = File(r.path);
    if (await file.exists()) {
      try {
        await file.delete();
      } catch (_) {}
    }
    _load();
  }

  String _formatDate(int ts) {
    final d = DateTime.fromMillisecondsSinceEpoch(ts);
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')} '
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: const Text('الفيديوهات المُصدَّرة'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SquircleIcon(
                        icon: Icons.video_library_outlined,
                        size: 72,
                        gradientColors: AppGradients.gray,
                      ),
                      const SizedBox(height: 16),
                      const Text('لسه مفيش فيديوهات مُصدَّرة', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _records.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final r = _records[i];
                    final name = r.path.split('/').last;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Row(
                        children: [
                          const SquircleIcon(
                            icon: Icons.movie_rounded,
                            size: 48,
                            gradientColors: AppGradients.green,
                            iconSize: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _formatDate(r.timestamp),
                                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.share_rounded),
                            onPressed: () => Share.shareXFiles([XFile(r.path)]),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                            onPressed: () => _delete(r),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
