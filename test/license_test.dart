// آزمون‌های لایسنس: توکن‌ها را سرور PHP واقعی (با کلیدهای آزمایشی ثابت) امضا کرده است،
// پس این آزمون سازگاری امضا/قالب بین سرور و برنامه را هم می‌سنجد.
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hashem_order/license/device_id.dart';
import 'package:hashem_order/license/jalali_cal.dart';
import 'package:hashem_order/license/license_logic.dart';
import 'package:hashem_order/license/license_store.dart';
import 'package:hashem_order/license/license_token.dart';
import 'package:hashem_order/license/win_native.dart';

const rootPub = 'IBLLkMpg6OXY2vZuInLSIz4EhtVX6MZhQe2JIBd9frc=';
const licTok = 'KDL1.eyJ0eXAiOiJsaWNlbnNlIiwibGlkIjoiMTExMTExMTEtMjIyMi00MzMzLTg0NDQtNTU1NTU1NTU1NTU1IiwiaGludCI6IkFCQ0RFIiwicGxhbiI6Im0xIiwiY3VzdCI6IlRlc3QiLCJkZXYiOlsiYWFhYWFhYWFhYWFhYWFhYSIsImJiYmJiYmJiYmJiYmJiYmIiLCJjY2NjY2NjY2NjY2NjY2NjIl0sIm5iZiI6MTc5ODAzMDM5NCwiZXhwIjoxODAwNjIyMzk0LCJpYXQiOjE3OTgwMzAzOTQsInNlcSI6MSwiY2hrIjoxODAwNjIyMzk0LCJjZyI6MywidiI6MSwia2lkIjoia3QifQ.FUd_Wl2YzgKx0-bAvc_QfhDD4-EOlndKM7TPoiBQpjPzalHp8a4kFBK-nT5HPFMHv8RqVUwVKJ__XG_RQ3o0Cw.eyJ2IjoxLCJraWQiOiJrdCIsInBrIjoiLUF6TTNPU3VIQWV1SUlvcTM1bWpFSzVDQi1Bd2I2QWpZUkN3YUNlN3VOQSIsIm5iZiI6MTc5Nzk0Mzk5NCwiZXhwIjoxODMyNTkwMzk0fQ.RiDxe4QKhvycuCIs8tj3g0gm572KtQjFgyq_bVDccPmjewJfrSMUDuQDyZVXVuKVsz8LBX92g0cD9q7faAMPBg';
const revTok = 'KDL1.eyJ0eXAiOiJyZXZva2UiLCJsaWQiOiIxMTExMTExMS0yMjIyLTQzMzMtODQ0NC01NTU1NTU1NTU1NTUiLCJzZXEiOjIsImlhdCI6MTc5ODAzMDM5NCwidiI6MSwia2lkIjoia3QifQ.k90ZliV-nJF5lsFEm4ZFvixwcycFNiapo76zuI9aCUluVZnl5rnB9j3_Jq_Kd-kkXKtNHKS0fXCQdZcgsHFgAA.eyJ2IjoxLCJraWQiOiJrdCIsInBrIjoiLUF6TTNPU3VIQWV1SUlvcTM1bWpFSzVDQi1Bd2I2QWpZUkN3YUNlN3VOQSIsIm5iZiI6MTc5Nzk0Mzk5NCwiZXhwIjoxODMyNTkwMzk0fQ.RiDxe4QKhvycuCIs8tj3g0gm572KtQjFgyq_bVDccPmjewJfrSMUDuQDyZVXVuKVsz8LBX92g0cD9q7faAMPBg';
const graceTok = 'KDL1.eyJ0eXAiOiJncmFjZSIsImdpZCI6ImctMSIsImRldiI6WyJhYWFhYWFhYWFhYWFhYWFhIiwiYmJiYmJiYmJiYmJiYmJiYiIsImNjY2NjY2NjY2NjY2NjY2MiXSwiZHUiOiJtIiwiZG4iOjIsInJiIjoxODAwNjIyMzk0LCJpYXQiOjE3OTgwMzAzOTQsInYiOjEsImtpZCI6Imt0In0.hGahCwVVd6nw4JlH0cP6adjXgcdS0jiFckgfHi-RaUlIqF8FDaeKzlqblmbtd1Stx6HmT-Ac5xFXl85bF512AQ.eyJ2IjoxLCJraWQiOiJrdCIsInBrIjoiLUF6TTNPU3VIQWV1SUlvcTM1bWpFSzVDQi1Bd2I2QWpZUkN3YUNlN3VOQSIsIm5iZiI6MTc5Nzk0Mzk5NCwiZXhwIjoxODMyNTkwMzk0fQ.RiDxe4QKhvycuCIs8tj3g0gm572KtQjFgyq_bVDccPmjewJfrSMUDuQDyZVXVuKVsz8LBX92g0cD9q7faAMPBg';
const trialTok = 'KDL1.eyJ0eXAiOiJ0cmlhbCIsImxpZCI6InRyaWFsLWFiYyIsInBsYW4iOiJ0cmlhbCIsImRldiI6WyJhYWFhYWFhYWFhYWFhYWFhIiwiYmJiYmJiYmJiYmJiYmJiYiIsImNjY2NjY2NjY2NjY2NjY2MiXSwibmJmIjoxNzk4MDMwMzk0LCJleHAiOjE3OTg4OTQzOTQsImlhdCI6MTc5ODAzMDM5NCwic2VxIjoxLCJjaGsiOjE4MDA2MjIzOTQsImNnIjozLCJ2IjoxLCJraWQiOiJrdCJ9.sWApRjbGj3xuAyqHVEapGW_fr3b62ovv4wu9Xb9xQp36zETQixCeItyzmocSjEJDQ-c4jeUGmB4Qmrb9CsgHCA.eyJ2IjoxLCJraWQiOiJrdCIsInBrIjoiLUF6TTNPU3VIQWV1SUlvcTM1bWpFSzVDQi1Bd2I2QWpZUkN3YUNlN3VOQSIsIm5iZiI6MTc5Nzk0Mzk5NCwiZXhwIjoxODMyNTkwMzk0fQ.RiDxe4QKhvycuCIs8tj3g0gm572KtQjFgyq_bVDccPmjewJfrSMUDuQDyZVXVuKVsz8LBX92g0cD9q7faAMPBg';
const iat = 1798030394;
const dev = ['aaaaaaaaaaaaaaaa', 'bbbbbbbbbbbbbbbb', 'cccccccccccccccc'];
final root = Uint8List.fromList(base64.decode(rootPub));

Future<LicenseInfo> eval(String tok, {int? now, int? hwm, List<String> device = dev}) async {
  final t = await TokenVerifier.verify(tok, root);
  return evaluateLicense(
    stored: StoredLicense.token(tok),
    token: t,
    device: device,
    now: now ?? iat + 100,
    hwm: hwm ?? iat,
  );
}

void main() {
  group('توکن', () {
    test('توکن امضاشدهٔ سرور تأیید می‌شود', () async {
      final t = await TokenVerifier.verify(licTok, root);
      expect(t, isNotNull);
      expect(t!.typ, 'license');
      expect(t.plan, 'm1');
      expect(t.dev, dev);
      expect(t.exp, iat + 30 * 86400);
    });

    test('دستکاری payload رد می‌شود', () async {
      final p = licTok.split('.');
      final j = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(p[1])))) as Map<String, dynamic>;
      j['exp'] = (j['exp'] as int) + 86400 * 365;
      p[1] = base64Url.encode(utf8.encode(jsonEncode(j))).replaceAll('=', '');
      expect(await TokenVerifier.verify(p.join('.'), root), isNull);
    });

    test('کلید ریشهٔ دیگر رد می‌شود', () async {
      final other = Uint8List.fromList(List.filled(32, 7));
      expect(await TokenVerifier.verify(licTok, other), isNull);
    });

    test('ساختار خراب رد می‌شود', () async {
      expect(await TokenVerifier.verify('KDL1.a.b', root), isNull);
      expect(await TokenVerifier.verify('', root), isNull);
    });
  });

  group('وضعیت لایسنس', () {
    test('فعال', () async => expect((await eval(licTok)).status, LicenseStatus.active));

    test('آزمایشی', () async => expect((await eval(trialTok)).status, LicenseStatus.trial));

    test('انقضا در حالت آفلاین', () async {
      final i = await eval(licTok, now: iat + 31 * 86400, hwm: iat + 30 * 86400);
      expect(i.status, LicenseStatus.expired);
      expect(i.allowUse, false);
    });

    test('عقب بردن ساعت بعد از انقضا', () async {
      // قبلاً تا روز ۳۱ دیده‌ایم؛ ساعت به روز ۲۰ برگشته
      final i = await eval(licTok, now: iat + 20 * 86400, hwm: iat + 31 * 86400);
      expect(i.status, LicenseStatus.clockTamper);
      expect(i.allowUse, false);
    });

    test('ساعت عقب‌تر از زمان صدور توکن', () async {
      final i = await eval(licTok, now: iat - 3 * 86400, hwm: 0);
      expect(i.status, LicenseStatus.clockTamper);
    });

    test('اختلاف کوچک ساعت تحمل می‌شود', () async {
      final i = await eval(licTok, now: iat + 1000, hwm: iat + 1000 + 600);
      expect(i.status, LicenseStatus.active);
    });

    test('دستگاه دیگر', () async {
      final i = await eval(licTok, device: ['1111111111111111', '2222222222222222', '3333333333333333']);
      expect(i.status, LicenseStatus.deviceMismatch);
    });

    test('تغییر یک مؤلفهٔ سخت‌افزار مجاز است، دو مؤلفه نه', () async {
      expect((await eval(licTok, device: ['aaaaaaaaaaaaaaaa', 'bbbbbbbbbbbbbbbb', 'dddddddddddddddd'])).status, LicenseStatus.active);
      expect((await eval(licTok, device: ['aaaaaaaaaaaaaaaa', 'eeeeeeeeeeeeeeee', 'dddddddddddddddd'])).status, LicenseStatus.deviceMismatch);
    });

    test('هشدار و قفل مهلت هم‌گام‌سازی ۳۰ روزه', () async {
      // لایسنس دائمی‌گونه نیست؛ فقط chk را می‌سنجیم: بعد از روز ۲۶ هشدار، بعد از ۳۳ قفل
      // (exp لایسنس نمونه ۳۰ روز است، پس با انقضا قاطی نشود: توکن آزمایشی exp=۱۰ روز دارد)
      final t = await TokenVerifier.verify(licTok, root);
      expect(t!.chk, iat + 30 * 86400);
      final soon = evaluateLicense(stored: StoredLicense.token(licTok), token: LicenseToken(licTok, {...t.p, 'exp': null}), device: dev, now: iat + 27 * 86400, hwm: iat);
      expect(soon.status, LicenseStatus.syncSoon);
      expect(soon.allowUse, true);
      final hard = evaluateLicense(stored: StoredLicense.token(licTok), token: LicenseToken(licTok, {...t.p, 'exp': null}), device: dev, now: iat + 34 * 86400, hwm: iat);
      expect(hard.status, LicenseStatus.syncRequired);
      expect(hard.allowUse, false);
    });

    test('توکن مسدودسازی', () async {
      final i = await eval(revTok);
      expect(i.status, LicenseStatus.revoked);
      expect(i.allowUse, false);
    });

    test('بدون فایل و فایل خراب', () {
      expect(evaluateLicense(stored: null, token: null, device: dev, now: iat, hwm: 0).status, LicenseStatus.none);
      expect(evaluateLicense(stored: null, token: null, device: dev, now: iat, hwm: 0, unreadableFile: true).status, LicenseStatus.invalid);
    });

    test('توکن با امضای نامعتبر', () {
      final i = evaluateLicense(stored: StoredLicense.token('x'), token: null, device: dev, now: iat, hwm: 0);
      expect(i.status, LicenseStatus.invalid);
    });

    test('مهلت (grace)', () async {
      final g = await TokenVerifier.verify(graceTok, root);
      expect(g, isNotNull);
      expect(g!.typ, 'grace');
      final start = iat + 100;
      final exp = JalaliCal.expiryFrom(start, 2);
      final st = StoredLicense.grace(gid: 'g-1', start: start, exp: exp, dev: dev);
      expect(evaluateLicense(stored: st, token: null, device: dev, now: start + 86400, hwm: start).status, LicenseStatus.grace);
      expect(evaluateLicense(stored: st, token: null, device: dev, now: exp + 1, hwm: start).status, LicenseStatus.expired);
      expect(evaluateLicense(stored: st, token: null, device: dev, now: start - 5 * 86400, hwm: start).status, LicenseStatus.clockTamper);
    });
  });

  group('تقویم شمسی', () {
    test('تبدیل', () {
      expect(JalaliCal.fromGregorian(2026, 12, 23), const JDate(1405, 10, 2));
      expect(JalaliCal.fromGregorian(2025, 3, 21), const JDate(1404, 1, 1));
      expect(JalaliCal.toGregorian(const JDate(1405, 10, 2)), [2026, 12, 23]);
    });

    test('سال کبیسه', () {
      expect(JalaliCal.isLeap(1403), true);
      expect(JalaliCal.isLeap(1405), false);
      expect(JalaliCal.monthLength(1403, 12), 30);
      expect(JalaliCal.monthLength(1405, 12), 29);
    });

    test('افزودن ماه با چسباندن به آخر ماه', () {
      expect(JalaliCal.addMonths(const JDate(1405, 6, 31), 1), const JDate(1405, 7, 30));
      expect(JalaliCal.addMonths(const JDate(1405, 11, 30), 1), const JDate(1405, 12, 29));
      expect(JalaliCal.addMonths(const JDate(1403, 11, 30), 1), const JDate(1403, 12, 30));
      expect(JalaliCal.addMonths(const JDate(1405, 11, 15), 3), const JDate(1406, 2, 15));
      expect(JalaliCal.addMonths(const JDate(1405, 10, 2), 12), const JDate(1406, 10, 2));
    });

    test('انتهای روز به وقت تهران', () {
      final e = JalaliCal.endOfDay(const JDate(1405, 10, 2));
      expect(JalaliCal.fromEpoch(e), const JDate(1405, 10, 2));
      expect(JalaliCal.fromEpoch(e + 1), const JDate(1405, 10, 3));
    });

    test('هم‌خوانی با سرور: ۲ دی ۱۴۰۵ + ۱ ماه', () {
      // سرور: expiryFrom(iat) برای فعال‌سازی ۲ دی ۱۴۰۵ = انتهای ۲ بهمن ۱۴۰۵
      expect(JalaliCal.expiryFrom(iat, 1), JalaliCal.endOfDay(const JDate(1405, 11, 2)));
      expect(JalaliCal.expiryFrom(iat, 1), 1800649799);
    });
  });

  group('شناسهٔ دستگاه', () {
    test('هش ۱۶ نویسه و ثابت', () {
      final a = DeviceId.hashComponent('guid', 'ABC-123');
      expect(a.length, 16);
      expect(a, DeviceId.hashComponent('guid', 'abc-123'));
      expect(a, isNot(DeviceId.hashComponent('vol', 'abc-123')));
      expect(DeviceId.hashComponent('guid', null), DeviceId.hashComponent('guid', ''));
    });

    test('تطبیق ۲ از ۳', () {
      expect(DeviceId(['a', 'b', 'c']).matches(['a', 'b', 'z']), true);
      expect(DeviceId(['a', 'b', 'c']).matches(['a', 'y', 'z']), false);
    });

    test('تجزیهٔ UUID از جدول SMBIOS', () {
      // سرآیند ۸ بایتی + ساختار نوع ۱ با طول ۰x1B و UUID مشخص
      final uuid = List<int>.generate(16, (i) => 0x10 + i);
      final s1 = <int>[1, 0x1B, 1, 0, 1, 2, 3, 4, ...uuid, ...List.filled(0x1B - 24, 0), 0, 0];
      final end = <int>[127, 4, 2, 0, 0, 0];
      final body = [...s1, ...end];
      final raw = Uint8List.fromList([0, 3, 0, 0, body.length & 255, (body.length >> 8) & 255, 0, 0, ...body]);
      expect(WinNative.parseSmbiosUuid(raw), uuid.map((b) => b.toRadixString(16).padLeft(2, '0')).join());
    });
  });
}
