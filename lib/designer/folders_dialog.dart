// تنظیم پوشه‌های تصاویر و خروجی چاپ (مخصوص همین کامپیوتر)
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../data/database.dart';
import 'asset_library.dart';
import 'design_models.dart';

class FoldersPanel extends StatefulWidget {
  const FoldersPanel({super.key, required this.db, this.onChanged});
  final LocalDatabase db;
  final VoidCallback? onChanged;

  @override
  State<FoldersPanel> createState() => _FoldersPanelState();
}

class _FoldersPanelState extends State<FoldersPanel> {
  AssetLibrary? _lib;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final lib = await AssetLibrary.load(widget.db);
    if (mounted) setState(() => _lib = lib);
  }

  Future<void> _pick(String key, String label) async {
    final path = await getDirectoryPath(confirmButtonText: 'انتخاب پوشه');
    if (path == null) return;
    await widget.db.saveWorkstationFolder(key, path);
    widget.onChanged?.call();
    _load();
  }

  Future<void> _clear(String key) async {
    await widget.db.saveWorkstationFolder(key, '');
    widget.onChanged?.call();
    _load();
  }

  Widget _row(String key, String label, String? path, String status) {
    final ok = path != null && Directory(path).existsSync();
    return ListTile(
      leading: Icon(ok ? Icons.folder : Icons.folder_off_outlined, color: ok ? Colors.amber.shade800 : Colors.grey),
      title: Text(label),
      subtitle: Text(path == null ? 'انتخاب نشده' : '$path\n$status', textDirection: TextDirection.ltr),
      isThreeLine: path != null,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        OutlinedButton(onPressed: () => _pick(key, label), child: const Text('انتخاب پوشه')),
        if (path != null) IconButton(tooltip: 'حذف مسیر', onPressed: () => _clear(key), icon: const Icon(Icons.close)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = _lib;
    if (lib == null) return const Center(child: CircularProgressIndicator());
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Padding(
        padding: EdgeInsets.all(8),
        child: Text('این مسیرها مخصوص همین کامپیوتر هستند و بدون اینترنت ذخیره می‌شوند. '
            'نام هر فایل تصویر (بدون پسوند) همان کد ابزار است؛ مثلاً 211.png'),
      ),
      for (final k in AssetKind.values)
        _row(k.key, k.label, lib.folder(k),
            '${faDigits(lib.count(k))} تصویر'),
      _row(printOutputFolderKey, 'خروجی چاپ', lib.printOutputFolder, 'فایل‌های PNG چاپ اینجا ذخیره می‌شوند'),
    ]);
  }
}

/// پنجرهٔ تنظیم پوشه‌ها؛ اگر چیزی تغییر کرد true برمی‌گرداند
Future<bool?> showFoldersDialog(BuildContext context, LocalDatabase db) {
  var changed = false;
  return showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: const Text('پوشه‌های طراحی'),
      content: SizedBox(
        width: 720,
        child: SingleChildScrollView(child: FoldersPanel(db: db, onChanged: () => changed = true)),
      ),
      actions: [FilledButton(onPressed: () => Navigator.pop(d, changed), child: const Text('بستن'))],
    ),
  );
}
