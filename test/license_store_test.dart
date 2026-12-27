// آزمون‌های ذخیره‌سازی لایسنس: اطمینان از این‌که «بالاترین زمان دیده‌شده» (hwm) و
// کدهای مهلتِ مصرف‌شده دیگر در فایل جداگانه‌ای (clock.bin) نیستند که بشود فقط همان
// را حذف کرد و وضعیت ساعت را به عقب برد؛ این‌ها از نگارش ۲ بخشی از همان رکورد
// رمزشدهٔ لایسنس‌اند.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/license/license_store.dart';
import 'package:hashem_order/license/win_native.dart';

File _f(Directory d, String name) => File('${d.path}${Platform.pathSeparator}$name');

void _writeRaw(Directory d, String name, Object json) {
  d.createSync(recursive: true);
  _f(d, name).writeAsBytesSync(WinNative.protect(Uint8List.fromList(utf8.encode(jsonEncode(json)))));
}

void main() {
  late Directory dir1;
  late Directory dir2;

  setUp(() {
    dir1 = Directory.systemTemp.createTempSync('kodel-lic-test-1-');
    dir2 = Directory.systemTemp.createTempSync('kodel-lic-test-2-');
  });

  tearDown(() {
    for (final d in [dir1, dir2]) {
      if (d.existsSync()) d.deleteSync(recursive: true);
    }
  });

  group('ذخیرهٔ لایسنس (نگارش ۲)', () {
    test('نوشتن و خواندن معمولی: hwm و usedGrace حفظ می‌شوند', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      final clock = ClockData(hwm: 1000, lastSync: 900, usedGrace: {'g-1'});
      expect(store.writeLicense(StoredLicense.token('tok-x', clock: clock)), true);

      final read = store.readLicense();
      expect(read, isNotNull);
      expect(read!.token, 'tok-x');
      expect(read.clock.hwm, 1000);
      expect(read.clock.usedGrace, {'g-1'});
    });

    test('حذف فقط clock.bin قدیمی، hwm را به عقب برنمی‌گرداند', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      store.writeLicense(StoredLicense.token('tok-x', clock: ClockData(hwm: 5000, usedGrace: {'g-1'})));

      // شبیه‌سازی یک نصب قدیمی که از نگارش قبل یک clock.bin جدا هم روی دیسک دارد
      _writeRaw(dir1, 'clock.bin', {'hwm': 100, 'lastSync': 50, 'usedGrace': []});
      _writeRaw(dir2, 'clock.bin', {'hwm': 100, 'lastSync': 50, 'usedGrace': []});

      // کاربر فقط هر دو clock.bin را حذف می‌کند (دقیقاً سناریوی یافتهٔ امنیتی)
      _f(dir1, 'clock.bin').deleteSync();
      _f(dir2, 'clock.bin').deleteSync();

      final read = store.readLicense();
      expect(read, isNotNull);
      // hwm باید همان ۵۰۰۰ (از خودِ license.bin) بماند، نه صفر و نه ۱۰۰
      expect(read!.clock.hwm, 5000);
      expect(read.clock.usedGrace, {'g-1'});
    });

    test('مهاجرت یک‌بارهٔ clock.bin قدیمی وقتی license.bin هنوز نگارش ۱ است', () {
      // شبیه‌سازی یک نصب از نسخهٔ قبل از این اصلاح: license.bin بدون فیلدهای ساعت،
      // و clock.bin جدا با تاریخچهٔ واقعی.
      _writeRaw(dir1, 'license.bin', {'kind': 'token', 'token': 'old-tok'});
      _writeRaw(dir2, 'license.bin', {'kind': 'token', 'token': 'old-tok'});
      _writeRaw(dir1, 'clock.bin', {'hwm': 7777, 'lastSync': 7000, 'usedGrace': ['g-9']});
      _writeRaw(dir2, 'clock.bin', {'hwm': 7777, 'lastSync': 7000, 'usedGrace': ['g-9']});

      final store = LicenseStore(dirs: [dir1, dir2]);
      final read = store.readLicense();
      expect(read, isNotNull);
      expect(read!.token, 'old-tok');
      // تاریخچهٔ نسخهٔ قبلی باید حفظ شود، نه این‌که چون license.bin نگارش ۱ است صفر بشود
      expect(read.clock.hwm, 7777);
      expect(read.clock.usedGrace, {'g-9'});

      // بعد از یک نوشتن مجدد (همان کاری که سرویس در عمل انجام می‌دهد)، دیگر به clock.bin
      // قدیمی وابسته نیست؛ حذفش هم چیزی را عوض نمی‌کند.
      store.writeLicense(read);
      _f(dir1, 'clock.bin').deleteSync();
      _f(dir2, 'clock.bin').deleteSync();
      final read2 = store.readLicense();
      expect(read2!.clock.hwm, 7777);
    });

    test('ادغام بیشینه بین دو مسیر وقتی یکی عقب‌تر مانده', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      // یک مسیر با hwm بالاتر نوشته شده (مثلاً نوشتن در مسیر دیگر یک‌بار شکست خورده)
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 9000)).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 1000)).toJson());

      final read = store.readLicense();
      expect(read!.clock.hwm, 9000);
    });

    test('حذف کامل license.bin از هر دو مسیر: بازگشت به «ذخیره نشده»، نه استفادهٔ نامحدود', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      store.writeLicense(StoredLicense.token('tok-x', clock: ClockData(hwm: 5000)));
      _f(dir1, 'license.bin').deleteSync();
      _f(dir2, 'license.bin').deleteSync();
      expect(store.readLicense(), isNull);
      expect(store.licenseFileExistsButUnreadable, false);
    });

    test('بیشینهٔ hwm بین دو فایل v2 با همان هویت لایسنس', () {
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 300)).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 900)).toJson());
      final store = LicenseStore(dirs: [dir1, dir2]);
      expect(store.readLicense()!.clock.hwm, 900);
    });

    test('بیشینهٔ lastSync بین دو فایل v2 با همان هویت لایسنس', () {
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 500, lastSync: 100)).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 500, lastSync: 777)).toJson());
      final store = LicenseStore(dirs: [dir1, dir2]);
      expect(store.readLicense()!.clock.lastSync, 777);
    });

    test('اجتماع usedGrace وقتی هر فایل شناسه‌های متفاوتی دارد', () {
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 500, usedGrace: {'g-1', 'g-2'})).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 500, usedGrace: {'g-2', 'g-3'})).toJson());
      final store = LicenseStore(dirs: [dir1, dir2]);
      // هیچ شناسهٔ مصرف‌شده‌ای از هیچ مسیر نباید حذف شود
      expect(store.readLicense()!.clock.usedGrace, {'g-1', 'g-2', 'g-3'});
    });

    test('اجرای مجدد (idempotent) چیزی را از دست نمی‌دهد', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 300, usedGrace: {'g-1'})).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 900, usedGrace: {'g-2'})).toJson());

      final r1 = store.readLicense()!;
      expect(r1.clock.hwm, 900);
      expect(r1.clock.usedGrace, {'g-1', 'g-2'});

      // همان چیزی که سرویس در عمل انجام می‌دهد: نتیجهٔ ادغام را دوباره می‌نویسد
      store.writeLicense(r1);
      final r2 = store.readLicense()!;
      expect(r2.clock.hwm, 900);
      expect(r2.clock.usedGrace, {'g-1', 'g-2'});

      // یک بار دیگر، بدون هیچ نوشتن جدیدی: نتیجه باید عیناً پایدار بماند
      final r3 = store.readLicense()!;
      expect(r3.clock.hwm, r2.clock.hwm);
      expect(r3.clock.usedGrace, r2.clock.usedGrace);
    });

    test('خرابی یکی از دو فایل v2، اطلاعات معتبر مسیر دیگر را حذف نمی‌کند', () {
      final store = LicenseStore(dirs: [dir1, dir2]);
      _writeRaw(dir1, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 4000, usedGrace: {'g-1'})).toJson());
      _writeRaw(dir2, 'license.bin', StoredLicense.token('tok-x', clock: ClockData(hwm: 4000, usedGrace: {'g-1'})).toJson());

      // خرابی واقعی: بایت‌های تصادفی به‌جای بلاک DPAPI معتبر (نه فقط حذف فایل)
      _f(dir2, 'license.bin').writeAsBytesSync([1, 2, 3, 4, 5]);

      final r = store.readLicense();
      expect(r, isNotNull);
      expect(r!.token, 'tok-x');
      expect(r.clock.hwm, 4000);
      expect(r.clock.usedGrace, {'g-1'});
    });

    test('مهلت (grace) هم clock خودش را حمل می‌کند', () {
      final store = LicenseStore(dirs: [dir1]);
      final clock = ClockData(hwm: 42, usedGrace: {'g-1'});
      store.writeLicense(StoredLicense.grace(gid: 'g-1', start: 10, exp: 99999, dev: const ['a', 'b', 'c'], clock: clock));
      final read = store.readLicense();
      expect(read!.kind, 'grace');
      expect(read.clock.usedGrace, {'g-1'});
    });
  });
}
