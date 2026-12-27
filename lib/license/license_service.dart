import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'device_id.dart';
import 'jalali_cal.dart';
import 'license_config.dart';
import 'license_logic.dart';
import 'license_net.dart';
import 'license_store.dart';
import 'license_token.dart';

/// نتیجهٔ یک درخواست به سرور
class ApiResult {
  ApiResult({this.status = 0, this.body = const {}, this.networkError});
  final int status;
  final Map<String, dynamic> body;
  final String? networkError;
  bool get ok => networkError == null && body['ok'] == true;
  String get error => '${body['error'] ?? 'server_error'}';
}

class LicenseApi {
  Future<ApiResult> post(String path, Map<String, dynamic> body) async {
    final url = licenseUrl(LicenseConfig.serverUrl, path);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
    try {
      final req = await client.postUrl(Uri.parse(url));
      req.headers.contentType = ContentType.json;
      req.followRedirects = false;
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(seconds: 20));
      final text = await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 20));
      final o = classifyResponse(res.statusCode, text, url);
      return ApiResult(status: o.status, body: o.body, networkError: o.failure);
    } catch (e) {
      return ApiResult(networkError: describeNetworkError(e, url));
    } finally {
      client.close(force: true);
    }
  }
}

/// مدیریت لایسنس: بارگذاری، فعال‌سازی، هم‌گام‌سازی، مهلت و تشخیص دستکاری ساعت
class LicenseService extends ChangeNotifier {
  LicenseService({LicenseStore? store, DeviceId? device, LicenseApi? api, int Function()? clock, Uint8List? rootKey})
      : _store = store ?? LicenseStore(),
        _device = device ?? DeviceId.collect(),
        _api = api ?? LicenseApi(),
        _clock = clock ?? (() => DateTime.now().millisecondsSinceEpoch ~/ 1000),
        _rootKey = rootKey ?? Uint8List.fromList(base64.decode(LicenseConfig.rootPublicKeyB64));

  final LicenseStore _store;
  final DeviceId _device;
  final LicenseApi _api;
  final int Function() _clock;
  final Uint8List _rootKey;

  LicenseInfo info = const LicenseInfo(status: LicenseStatus.none);
  bool loaded = false;
  bool busy = false;

  StoredLicense? _stored;
  LicenseToken? _token;
  ClockData _clockData = ClockData();
  int _persistedHwm = 0;
  int? _lockAt; // قفل شدن در حین کار (مهلت ذخیرهٔ کار)
  Timer? _timer;
  bool _unreadable = false;

  String get deviceCode => _device.displayCode;
  int get now => _clock();

  Future<void> init() async {
    _stored = _store.readLicense();
    _unreadable = _store.licenseFileExistsButUnreadable;
    // از نگارش ۲، hwm/usedGrace بخشی از همان رکورد لایسنس است (نه فایل جداگانه‌ای
    // که با حذفش بشود «بالاترین زمان دیده‌شده» را پاک کرد)؛ فقط اگر رکوردی که همین
    // الان خواندیم هنوز هیچ تاریخچه‌ای ندارد (مثلاً نگارش خیلی قدیمی بدون این فیلدها)
    // از زمان صدور خودِ توکن شروع می‌کنیم.
    _clockData = _stored?.clock ?? ClockData();
    await _loadToken();
    if (_clockData.hwm == 0 && _token != null) _clockData.hwm = _token!.iat;
    _recompute(initial: true);
    loaded = true;
    notifyListeners();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _tick());
    unawaited(_autoSync());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadToken() async {
    _token = null;
    final s = _stored;
    if (s != null && s.kind == 'token') {
      _token = await TokenVerifier.verify(s.token!, _rootKey);
    }
  }

  // ---------------------------------------------------------------- وضعیت

  void _recompute({bool initial = false}) {
    final t = now;
    final next = evaluateLicense(
      stored: _stored,
      token: _token,
      device: _device.hashes,
      now: t,
      hwm: _clockData.hwm,
      unreadableFile: _unreadable,
    );
    final wasUsable = info.allowUse && !initial;
    if (wasUsable && !next.allowUse && next.status != LicenseStatus.clockTamper) {
      // لایسنس در حین کار تمام شد: چند دقیقه مهلت برای ذخیرهٔ کار
      _lockAt ??= t + LicenseConfig.midSessionLockSec;
      if (t < _lockAt!) {
        info = LicenseInfo(
          status: LicenseStatus.syncSoon,
          token: info.token,
          expiresAt: info.expiresAt,
          plan: info.plan,
          customer: info.customer,
          message: 'لایسنس تمام شد؛ ${((_lockAt! - t) / 60).ceil()} دقیقهٔ دیگر برنامه قفل می‌شود. کار خود را ذخیره کنید.',
        );
        return;
      }
    }
    if (next.allowUse) _lockAt = null;
    info = next;
    if (next.status != LicenseStatus.clockTamper && t > _clockData.hwm) {
      _clockData.hwm = t;
    }
    if (_clockData.hwm - _persistedHwm >= 300 || (_persistedHwm == 0 && _clockData.hwm > 0)) {
      _persist();
    }
  }

  void _persist() {
    final s = _stored;
    if (s == null) return; // بدون لایسنس ذخیره‌شده، چیزی برای پیوست‌کردن ساعت نیست
    _stored = s.withClock(_clockData);
    _store.writeLicense(_stored!);
    _persistedHwm = _clockData.hwm;
  }

  void _tick() {
    final before = info.status;
    final beforeMsg = info.message;
    _recompute();
    if (info.status != before || info.message != beforeMsg) notifyListeners();
  }

  Future<void> _autoSync() async {
    final t = _token;
    if (t == null || t.typ != 'license' || busy) return;
    final chk = t.chk;
    if (chk == null) return;
    if (now >= chk - LicenseConfig.autoSyncDays * 86400) {
      await refresh(silent: true);
    }
  }

  // ---------------------------------------------------------------- عملیات آنلاین

  static const _errors = {
    'invalid_code': 'کد لایسنس نادرست است.',
    'blocked': 'این لایسنس مسدود شده است.',
    'expired': 'اعتبار این لایسنس تمام شده است؛ ابتدا تمدید شود.',
    'already_active_other_device': 'این لایسنس روی کامپیوتر دیگری فعال است. برای انتقال با فروشنده تماس بگیرید.',
    'device_not_active': 'این کامپیوتر دستگاه فعال این لایسنس نیست.',
    'trial_used': 'دورهٔ آزمایشی قبلاً روی این کامپیوتر استفاده شده است.',
    'rate_limited': 'تلاش‌های زیاد؛ چند دقیقه بعد دوباره امتحان کنید.',
    'not_found': 'لایسنس در سرور پیدا نشد.',
    'bad_request': 'درخواست نامعتبر بود.',
    'https_required': 'ارتباط امن (HTTPS) لازم است.',
    'server_error': 'خطای داخلی سرور لایسنس؛ error_log هاست را بررسی کنید.',
    'sodium_missing': 'افزونهٔ PHP «sodium» روی هاست فعال نیست؛ در cPanel فعال کنید.',
    'server_misconfigured': 'تنظیمات سرور لایسنس (کلید یا دیتابیس) کامل نیست.',
  };

  String _msg(ApiResult r) =>
      r.networkError ?? _errors[r.error] ?? 'خطای سرور لایسنس (کد: ${r.error}، HTTP ${r.status}).';

  /// null = موفق، وگرنه پیام خطا
  Future<String?> activate(String code) => _online('/v1/activate', {'code': code.trim()}, const {'license'});

  Future<String?> startTrial() => _online('/v1/trial', const {}, const {'trial'});

  /// هم‌گام‌سازی و دریافت تمدید
  Future<String?> refresh({bool silent = false}) async {
    final t = _token;
    if (t == null || (t.typ != 'license' && t.typ != 'revoke')) return 'لایسنسی برای به‌روزرسانی وجود ندارد.';
    return _online('/v1/refresh', {'lid': t.lid}, const {'license', 'revoke'}, silent: silent);
  }

  Future<String?> _online(String path, Map<String, dynamic> extra, Set<String> okTypes, {bool silent = false}) async {
    if (busy) return 'عملیات دیگری در حال انجام است.';
    busy = true;
    if (!silent) notifyListeners();
    try {
      final r = await _api.post(path, {...extra, 'dev': _device.hashes, 'appVer': LicenseConfig.appVersion});
      if (!r.ok) return _msg(r);
      final raw = r.body['token'];
      if (raw is! String) return 'پاسخ سرور نامعتبر است.';
      return await _acceptToken(raw, okTypes);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<String?> _acceptToken(String raw, Set<String> okTypes) async {
    final t = await TokenVerifier.verify(raw, _rootKey);
    if (t == null) return 'امضای لایسنس دریافتی معتبر نیست.';
    if (!okTypes.contains(t.typ)) return 'نوع لایسنس دریافتی انتظار نمی‌رفت.';
    if (t.typ != 'revoke' && DeviceId.matchCount(_device.hashes, t.dev) < 2) {
      return 'لایسنس دریافتی برای این کامپیوتر نیست.';
    }
    final n = now;
    final skew = (n - t.iat).abs();
    if (skew > 3600) {
      final mins = (skew / 60).round();
      return 'ساعت کامپیوتر با زمان سرور حدود $mins دقیقه اختلاف دارد. تاریخ و ساعت ویندوز را درست کنید و دوباره تلاش کنید.';
    }
    // کدهای مهلتِ قبلاً مصرف‌شده حتی بعد از فعال‌سازی/تمدید باید مسدود بمانند
    final newClock = ClockData(hwm: n, lastSync: n, usedGrace: _clockData.usedGrace);
    final newStored = StoredLicense.token(raw, clock: newClock);
    if (!_store.writeLicense(newStored)) {
      return 'ذخیرهٔ لایسنس روی این کامپیوتر ممکن نشد (دسترسی پوشه را بررسی کنید).';
    }
    _stored = newStored;
    _unreadable = false;
    _token = t;
    // زمان سرور با ساعت سیستم هم‌خوان است؛ نقطهٔ مرجع بازنشانی می‌شود
    _clockData = newClock;
    _persistedHwm = n;
    _lockAt = null;
    info = const LicenseInfo(status: LicenseStatus.none);
    _recompute(initial: true);
    return null;
  }

  // ---------------------------------------------------------------- کد مهلت (مشتریان فعلی)

  Future<String?> redeemGrace(String text) async {
    final g = await TokenVerifier.verify(text.replaceAll(RegExp(r'\s+'), ''), _rootKey);
    if (g == null || g.typ != 'grace') return 'کد مهلت معتبر نیست.';
    final dev = g.dev;
    if (DeviceId.matchCount(_device.hashes, dev) < 2) return 'این کد برای کامپیوتر دیگری صادر شده است.';
    final n = now;
    final rb = (g.p['rb'] as num?)?.toInt() ?? 0;
    if (n > rb) return 'مهلت استفاده از این کد گذشته است.';
    if (n < _clockData.hwm - LicenseConfig.clockToleranceSec || n < g.iat - LicenseConfig.clockToleranceSec) {
      return 'ساعت کامپیوتر درست نیست؛ ابتدا تاریخ و ساعت ویندوز را اصلاح کنید.';
    }
    final gid = '${g.p['gid'] ?? ''}';
    if (gid.isEmpty) return 'کد مهلت معتبر نیست.';
    if (_clockData.usedGrace.contains(gid)) return 'این کد قبلاً استفاده شده است.';
    if (info.status == LicenseStatus.active || info.status == LicenseStatus.syncSoon && _token?.typ == 'license') {
      return 'لایسنس فعال دارید؛ کد مهلت لازم نیست.';
    }
    final unit = '${g.p['du']}';
    final cnt = (g.p['dn'] as num?)?.toInt() ?? 0;
    if (cnt < 1 || (unit != 'd' && unit != 'm')) return 'کد مهلت معتبر نیست.';
    final exp = unit == 'd' ? n + cnt * 86400 : JalaliCal.expiryFrom(n, cnt);
    final newClock = ClockData(
      hwm: n > _clockData.hwm ? n : _clockData.hwm,
      lastSync: _clockData.lastSync,
      usedGrace: {..._clockData.usedGrace, gid},
    );
    final sl = StoredLicense.grace(gid: gid, start: n, exp: exp, dev: dev, clock: newClock);
    if (!_store.writeLicense(sl)) return 'ذخیرهٔ مهلت روی این کامپیوتر ممکن نشد.';
    _stored = sl;
    _token = null;
    _unreadable = false;
    _clockData = newClock;
    _persistedHwm = newClock.hwm;
    _lockAt = null;
    _recompute(initial: true);
    notifyListeners();
    return null;
  }
}
