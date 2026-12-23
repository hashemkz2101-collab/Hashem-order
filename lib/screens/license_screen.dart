import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../data/database.dart';
import '../license/jalali_cal.dart';
import '../license/license_logic.dart';
import '../license/license_service.dart';
import '../widgets/ui.dart';

/// نگه‌دارندهٔ سراسری سرویس لایسنس (برای تب تنظیمات)
class LicenseHolder {
  static LicenseService? service;
}

/// محتوای صفحهٔ لایسنس: وضعیت، فعال‌سازی، آزمایشی، به‌روزرسانی، کد مهلت، کد دستگاه، پشتیبان
class LicenseView extends StatefulWidget {
  const LicenseView({super.key, required this.service, required this.db, this.locked = false});
  final LicenseService service;
  final LocalDatabase db;
  final bool locked;

  @override
  State<LicenseView> createState() => _LicenseViewState();
}

class _LicenseViewState extends State<LicenseView> {
  final _code = TextEditingController();
  final _grace = TextEditingController();
  String _msg = '';
  bool _err = false;

  LicenseService get s => widget.service;

  @override
  void dispose() {
    _code.dispose();
    _grace.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() f, String okText) async {
    setState(() => _msg = '');
    final e = await f();
    if (!mounted) return;
    setState(() {
      _err = e != null;
      _msg = e ?? okText;
    });
    if (e == null) {
      _code.clear();
      _grace.clear();
    }
  }

  Future<void> _backup() async {
    final now = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final name = '${Brand.backupPrefix}-${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}.json';
    final loc = await getSaveLocation(
      suggestedName: name,
      acceptedTypeGroups: const [XTypeGroup(label: 'Backup', extensions: ['json'])],
    );
    if (loc == null || !mounted) return;
    await guard(context, () async {
      final json = await widget.db.exportBackup();
      await File(loc.path).writeAsString(json, flush: true);
    }, success: 'پشتیبان ذخیره شد: ${loc.path}');
  }

  Color _statusColor(LicenseStatus st) {
    switch (st) {
      case LicenseStatus.active:
      case LicenseStatus.grace:
        return Colors.green.shade700;
      case LicenseStatus.trial:
      case LicenseStatus.syncSoon:
        return Colors.orange.shade800;
      default:
        return Colors.red.shade700;
    }
  }

  String _statusTitle(LicenseStatus st) {
    switch (st) {
      case LicenseStatus.none:
        return 'فعال‌نشده';
      case LicenseStatus.trial:
        return 'دورهٔ آزمایشی';
      case LicenseStatus.active:
        return 'فعال';
      case LicenseStatus.grace:
        return 'در مهلت';
      case LicenseStatus.syncSoon:
        return 'نیاز به تأیید آنلاین';
      case LicenseStatus.syncRequired:
        return 'نیاز به اتصال به سرور';
      case LicenseStatus.expired:
        return 'منقضی';
      case LicenseStatus.revoked:
        return 'مسدود';
      case LicenseStatus.clockTamper:
        return 'ساعت سیستم مشکوک';
      case LicenseStatus.deviceMismatch:
        return 'دستگاه نامطابق';
      case LicenseStatus.invalid:
        return 'لایسنس نامعتبر';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final i = s.info;
        final now = s.now;
        final hasToken = i.token != null && i.token!.typ != 'trial';
        final canActivate = !(i.status == LicenseStatus.active || i.status == LicenseStatus.syncSoon) || widget.locked;
        return ListView(padding: const EdgeInsets.all(16), children: [
          SectionCard(
            title: 'وضعیت لایسنس',
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(i.allowUse ? Icons.verified_outlined : Icons.lock_outline, color: _statusColor(i.status)),
                const SizedBox(width: 8),
                Text(_statusTitle(i.status), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: _statusColor(i.status))),
              ]),
              const SizedBox(height: 6),
              Text(i.message),
              if (i.planName.isNotEmpty) Text('نوع: ${i.planName}'),
              if (i.customer.isNotEmpty) Text('مشتری: ${i.customer}'),
              if (i.expiresAt != null)
                Text('پایان اعتبار: ${JalaliCal.format(i.expiresAt!)}'
                    '${(i.daysLeft(now) ?? 0) >= 0 ? '  (${i.daysLeft(now)} روز مانده)' : ''}')
              else if (i.plan == 'perm')
                const Text('پایان اعتبار: دائمی'),
              if (i.syncDeadline != null) Text('مهلت تأیید آنلاین بعدی: ${JalaliCal.format(i.syncDeadline!)}'),
              if (!i.allowUse && i.status != LicenseStatus.none)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text('اطلاعات شما سالم است و پاک نمی‌شود. فقط پشتیبان‌گیری فعال است و پس از رفع مشکل همه‌چیز برمی‌گردد.',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                ),
            ]),
          ),
          if (_msg.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_msg, style: TextStyle(color: _err ? Colors.red.shade700 : Colors.green.shade800, fontWeight: FontWeight.w600)),
            ),
          if (canActivate)
            SectionCard(
              title: 'فعال‌سازی با کد لایسنس',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('کد لایسنس را که هنگام خرید دریافت کرده‌اید وارد کنید (نیاز به اینترنت، فقط برای یک‌بار).'),
                const SizedBox(height: 8),
                TextField(
                  controller: _code,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(labelText: 'کد لایسنس', hintText: 'KDL-XXXXX-XXXXX-XXXXX'),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    onPressed: s.busy ? null : () => _run(() => s.activate(_code.text), 'لایسنس با موفقیت فعال شد.'),
                    icon: s.busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.key),
                    label: const Text('فعال‌سازی'),
                  ),
                ),
              ]),
            ),
          if (hasToken)
            SectionCard(
              title: 'به‌روزرسانی لایسنس',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('تأیید آنلاین هر ۳۰ روز و دریافت تمدید. اگر تمدید کرده‌اید این دکمه را بزنید.'),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: s.busy ? null : () => _run(() => s.refresh(), 'لایسنس به‌روز شد.'),
                    icon: const Icon(Icons.sync),
                    label: const Text('به‌روزرسانی از سرور'),
                  ),
                ),
              ]),
            ),
          if (i.status == LicenseStatus.none || i.status == LicenseStatus.invalid || i.status == LicenseStatus.expired && i.token?.typ == 'trial')
            SectionCard(
              title: 'دورهٔ آزمایشی ۱۰ روزه',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('برای هر کامپیوتر فقط یک‌بار و با اتصال به اینترنت.'),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: s.busy ? null : () => _run(() => s.startTrial(), 'دورهٔ آزمایشی شروع شد.'),
                    icon: const Icon(Icons.timer_outlined),
                    label: const Text('شروع دورهٔ آزمایشی'),
                  ),
                ),
              ]),
            ),
          if (widget.locked)
            SectionCard(
              title: 'کد مهلت (مشتریان فعلی)',
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('اگر قبل از لایسنس‌دار شدن برنامه را داشته‌اید، «کد دستگاه» (پایین همین صفحه) را برای فروشنده بفرستید و کد مهلت را اینجا وارد کنید. این کد اینترنت نمی‌خواهد.'),
                const SizedBox(height: 8),
                TextField(controller: _grace, minLines: 2, maxLines: 4, textDirection: TextDirection.ltr, decoration: const InputDecoration(labelText: 'کد مهلت')),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: () => _run(() => s.redeemGrace(_grace.text), 'مهلت ثبت شد.'),
                    icon: const Icon(Icons.card_giftcard),
                    label: const Text('ثبت کد مهلت'),
                  ),
                ),
              ]),
            ),
          SectionCard(
            title: 'کد دستگاه',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('این کد را هنگام درخواست آزادسازی دستگاه یا کد مهلت برای فروشنده بفرستید.'),
              const SizedBox(height: 8),
              SelectableText(s.deviceCode, textDirection: TextDirection.ltr, style: const TextStyle(fontFamily: 'Consolas', fontSize: 13)),
              const SizedBox(height: 6),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: s.deviceCode));
                    showMessage(context, 'کپی شد.');
                  },
                  icon: const Icon(Icons.copy, size: 16),
                  label: const Text('کپی'),
                ),
              ),
            ]),
          ),
          SectionCard(
            title: 'پشتیبان‌گیری',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('همیشه در دسترس است، حتی اگر لایسنس تمام شده باشد.'),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(onPressed: _backup, icon: const Icon(Icons.save_alt), label: const Text('تهیهٔ فایل پشتیبان')),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}

/// صفحهٔ کامل: هنگام قفل (locked) تنها صفحهٔ برنامه است؛ در غیر این‌صورت از نوار بالا باز می‌شود
class LicenseScreen extends StatelessWidget {
  const LicenseScreen({super.key, required this.service, required this.db, this.locked = false});
  final LicenseService service;
  final LocalDatabase db;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(locked ? '${Brand.appTitle} — لایسنس' : 'لایسنس'),
        automaticallyImplyLeading: !locked,
      ),
      body: Center(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: LicenseView(service: service, db: db, locked: locked)),
      ),
    );
  }
}
