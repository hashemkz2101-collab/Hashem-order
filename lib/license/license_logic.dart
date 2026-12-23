import 'device_id.dart';
import 'license_config.dart';
import 'license_store.dart';
import 'license_token.dart';

enum LicenseStatus {
  none,
  trial,
  active,
  grace,
  syncSoon,
  syncRequired,
  expired,
  revoked,
  clockTamper,
  deviceMismatch,
  invalid,
}

const planNames = {
  'm1': 'یک‌ماهه',
  'm3': 'سه‌ماهه',
  'y1': 'یک‌ساله',
  'perm': 'دائمی',
  'trial': 'آزمایشی',
};

class LicenseInfo {
  const LicenseInfo({
    required this.status,
    this.token,
    this.expiresAt,
    this.syncDeadline,
    this.plan = '',
    this.customer = '',
    this.message = '',
  });

  final LicenseStatus status;
  final LicenseToken? token;
  final int? expiresAt;
  final int? syncDeadline;
  final String plan;
  final String customer;
  final String message;

  /// فقط در این وضعیت‌ها برنامه کار می‌کند؛ در بقیه فقط پشتیبان‌گیری و صفحهٔ لایسنس
  bool get allowUse =>
      status == LicenseStatus.trial ||
      status == LicenseStatus.active ||
      status == LicenseStatus.grace ||
      status == LicenseStatus.syncSoon;

  String get planName => planNames[plan] ?? plan;

  int? daysLeft(int now) => expiresAt == null ? null : ((expiresAt! - now) / 86400).ceil();
}

/// قلب منطق لایسنس؛ خالص و بدون ورودی/خروجی تا قابل آزمون باشد.
/// [hwm] بالاترین زمانی که قبلاً دیده‌ایم؛ [now] ساعت فعلی سیستم (epoch ثانیه UTC).
LicenseInfo evaluateLicense({
  required StoredLicense? stored,
  required LicenseToken? token,
  required List<String> device,
  required int now,
  required int hwm,
  bool unreadableFile = false,
}) {
  const tol = LicenseConfig.clockToleranceSec;
  if (stored == null) {
    return unreadableFile
        ? const LicenseInfo(
            status: LicenseStatus.invalid,
            message: 'فایل لایسنس خراب است یا از کامپیوتر دیگری کپی شده. لایسنس را دوباره فعال کنید.')
        : const LicenseInfo(status: LicenseStatus.none, message: 'این نسخه هنوز فعال نشده است.');
  }

  if (stored.kind == 'grace') {
    final exp = stored.exp!;
    if (DeviceId.matchCount(device, stored.dev!) < 2) {
      return const LicenseInfo(status: LicenseStatus.deviceMismatch, message: 'این مهلت برای کامپیوتر دیگری صادر شده است.');
    }
    if (now < hwm - tol || now < stored.start! - tol) {
      return LicenseInfo(status: LicenseStatus.clockTamper, expiresAt: exp, message: _clockMsg);
    }
    if (now > exp) {
      return LicenseInfo(status: LicenseStatus.expired, expiresAt: exp, plan: 'grace', message: 'مهلت استفاده تمام شده است.');
    }
    return LicenseInfo(status: LicenseStatus.grace, expiresAt: exp, plan: 'grace', message: 'در دورهٔ مهلت هستید.');
  }

  if (token == null) {
    return const LicenseInfo(
        status: LicenseStatus.invalid, message: 'امضای لایسنس معتبر نیست. لایسنس را دوباره فعال کنید.');
  }
  final t = token;

  if (t.typ == 'revoke') {
    return LicenseInfo(status: LicenseStatus.revoked, token: t, message: 'این لایسنس توسط فروشنده مسدود شده است.');
  }
  if (t.typ != 'license' && t.typ != 'trial') {
    return const LicenseInfo(status: LicenseStatus.invalid, message: 'نوع لایسنس ناشناخته است.');
  }
  LicenseInfo base(LicenseStatus status, String msg) => LicenseInfo(
        status: status,
        token: t,
        expiresAt: t.exp,
        syncDeadline: t.chk,
        plan: t.plan,
        customer: t.customer,
        message: msg,
      );

  if (DeviceId.matchCount(device, t.dev) < 2) {
    return base(LicenseStatus.deviceMismatch, 'این لایسنس روی کامپیوتر دیگری فعال شده است.');
  }
  if (now < hwm - tol || now < t.iat - tol) {
    return base(LicenseStatus.clockTamper, _clockMsg);
  }
  if (t.exp != null && now > t.exp!) {
    return base(LicenseStatus.expired, 'اعتبار لایسنس به پایان رسیده است. برای تمدید با فروشنده تماس بگیرید.');
  }
  final chk = t.chk;
  if (chk != null) {
    final hard = chk + t.cg * 86400;
    if (now > hard) {
      return base(LicenseStatus.syncRequired, 'مهلت تأیید آنلاین لایسنس گذشته است. به اینترنت وصل شوید و «به‌روزرسانی لایسنس» را بزنید.');
    }
    if (now > chk - LicenseConfig.syncWarnDays * 86400) {
      return base(LicenseStatus.syncSoon, 'لازم است به‌زودی یک‌بار به اینترنت وصل شوید و لایسنس را به‌روزرسانی کنید.');
    }
  }
  return base(t.typ == 'trial' ? LicenseStatus.trial : LicenseStatus.active, t.typ == 'trial' ? 'دورهٔ آزمایشی' : 'لایسنس فعال است.');
}

const _clockMsg = 'ساعت کامپیوتر عقب‌تر از زمان‌های ثبت‌شده است. ساعت و تاریخ ویندوز را اصلاح کنید و سپس به اینترنت وصل شوید و «به‌روزرسانی لایسنس» را بزنید.';
