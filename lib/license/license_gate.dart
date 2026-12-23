import 'package:flutter/material.dart';

import '../data/database.dart';
import '../screens/license_screen.dart';
import 'license_logic.dart';
import 'license_service.dart';

/// دروازهٔ لایسنس: بدون لایسنس معتبر فقط صفحهٔ لایسنس/پشتیبان نمایش داده می‌شود
class LicenseGate extends StatelessWidget {
  const LicenseGate({super.key, required this.service, required this.db, required this.child});
  final LicenseService service;
  final LocalDatabase db;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        if (!service.loaded) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final i = service.info;
        if (!i.allowUse) {
          return LicenseScreen(service: service, db: db, locked: true);
        }
        final days = i.daysLeft(service.now);
        String? banner;
        if (i.status == LicenseStatus.trial) {
          banner = 'دورهٔ آزمایشی — ${days ?? 0} روز مانده';
        } else if (i.status == LicenseStatus.grace) {
          banner = 'دورهٔ مهلت — ${days ?? 0} روز مانده؛ لایسنس تهیه کنید';
        } else if (i.status == LicenseStatus.syncSoon) {
          banner = i.message;
        } else if (days != null && days <= 7) {
          banner = 'اعتبار لایسنس $days روز دیگر تمام می‌شود';
        }
        if (banner == null) return child;
        return Column(children: [
          Material(
            color: Colors.amber.shade200,
            child: SizedBox(
              width: double.infinity,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Row(children: [
                  const Icon(Icons.info_outline, size: 18),
                  const SizedBox(width: 8),
                  Expanded(child: Text(banner, style: const TextStyle(fontSize: 13, color: Colors.black87))),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => LicenseScreen(service: service, db: db),
                    )),
                    child: const Text('لایسنس'),
                  ),
                ]),
              ),
            ),
          ),
          Expanded(child: child),
        ]);
      },
    );
  }
}
