import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';

import '../../brand.dart';
import '../../core/app_state.dart';
import '../../widgets/ui.dart';

/// پشتیبان‌گیری و بازگردانی کامل اطلاعات در یک فایل
class BackupTab extends StatelessWidget {
  const BackupTab({super.key, required this.state});
  final AppState state;

  Future<void> _export(BuildContext context) async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name = '${Brand.backupPrefix}-${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}.json';
    final location = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [XTypeGroup(label: 'Backup', extensions: ['json'])],
    );
    if (location == null || !context.mounted) return;
    await guard(context, () async {
      final json = await state.db.exportBackup();
      await File(location.path).writeAsString(json, flush: true);
    }, success: 'بک‌آپ ذخیره شد: ${location.path}');
  }

  Future<void> _import(BuildContext context) async {
    final file = await openFile(
      acceptedTypeGroups: const [XTypeGroup(label: 'Backup', extensions: ['json'])],
    );
    if (file == null || !context.mounted) return;
    final ok = await confirm(
      context,
      'بازگردانی پشتیبان',
      'همهٔ اطلاعات فعلی این کامپیوتر با محتوای فایل پشتیبان جایگزین می‌شود. پیشنهاد می‌شود اول از وضعیت فعلی بک‌آپ بگیرید. ادامه می‌دهید؟',
      ok: 'بازگردانی',
    );
    if (!ok || !context.mounted) return;
    final done = await guard(context, () async {
      final json = await file.readAsString();
      await state.db.importBackup(json);
      return true;
    });
    if (done == true) {
      await state.load();
      state.signOut(); // ورود دوباره با کاربران فایل پشتیبان
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      SectionCard(
        title: 'پشتیبان‌گیری',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('همهٔ اطلاعات (تنظیمات، کاربران، مدل‌ها، فاکتورها، رسیدها، قفسه و خرده‌کاری) '
              'در یک فایل ذخیره می‌شود. این فایل را روی فلش یا کامپیوتر دیگر نگه دارید.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => _export(context),
            icon: const Icon(Icons.download),
            label: const Text('ذخیرهٔ بک‌آپ'),
          ),
        ]),
      ),
      SectionCard(
        title: 'بازگردانی',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('برای انتقال برنامه به کامپیوتر جدید، اینجا فایل بک‌آپ را انتخاب کنید.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _import(context),
            icon: const Icon(Icons.upload),
            label: const Text('بازگردانی از فایل'),
          ),
        ]),
      ),
      SectionCard(
        title: 'محل دیتابیس',
        child: SelectableText(state.db.path, textDirection: TextDirection.ltr),
      ),
    ]);
  }
}
