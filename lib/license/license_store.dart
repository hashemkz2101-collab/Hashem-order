import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'win_native.dart';

/// «بالاترین زمان دیده‌شده» و وضعیت هم‌گام‌سازی (برای تشخیص عقب بردن ساعت).
/// نگه‌داری می‌شود و از نگارش ۲ به بعد، همراه خودِ لایسنس در یک فایل رمزشده
/// ذخیره می‌شود؛ جداکردنِ این دو (مثلاً حذف فقط فایل ساعت) دیگر وضعیت را
/// به عقب برنمی‌گرداند، چون این فایل دیگر وجود جداگانه ندارد.
class ClockData {
  ClockData({this.hwm = 0, this.lastSync = 0, Set<String>? usedGrace}) : usedGrace = usedGrace ?? <String>{};
  int hwm;
  int lastSync;
  final Set<String> usedGrace;

  Map<String, dynamic> toJson() => {'hwm': hwm, 'lastSync': lastSync, 'usedGrace': usedGrace.toList()};

  static ClockData fromJson(Object? j) {
    if (j is! Map) return ClockData();
    return ClockData(
      hwm: j['hwm'] is num ? (j['hwm'] as num).toInt() : 0,
      lastSync: j['lastSync'] is num ? (j['lastSync'] as num).toInt() : 0,
      usedGrace: {for (final e in (j['usedGrace'] as List? ?? const [])) '$e'},
    );
  }

  /// ادغام با نسخه‌ای دیگر از همین داده (مثلاً از مسیر دوم یا فایل قدیمی هم‌گام‌سازی):
  /// همیشه بیشینهٔ هر فیلد و اجتماع کدهای مصرف‌شده را نگه می‌دارد، هرگز عقب نمی‌رود.
  ClockData mergedWith(ClockData other) => ClockData(
        hwm: hwm > other.hwm ? hwm : other.hwm,
        lastSync: lastSync > other.lastSync ? lastSync : other.lastSync,
        usedGrace: {...usedGrace, ...other.usedGrace},
      );
}

/// آنچه روی دیسک از لایسنس نگه می‌داریم: یا یک توکن امضاشده، یا یک «مهلت» مصرف‌شده.
/// از نگارش ۲، اطلاعات ساعت/هم‌گام‌سازی (ClockData) هم همین‌جا، در همان بلاک
/// رمزشدهٔ DPAPI، ذخیره می‌شود — نه در فایل جداگانه‌ای که بشود فقط همان را حذف
/// کرد و «بالاترین زمان دیده‌شده» را به عقب برد.
class StoredLicense {
  StoredLicense.token(this.token, {ClockData? clock})
      : kind = 'token',
        gid = null,
        start = null,
        exp = null,
        dev = null,
        clock = clock ?? ClockData();

  StoredLicense.grace(
      {required String this.gid, required int this.start, required int this.exp, required List<String> this.dev, ClockData? clock})
      : kind = 'grace',
        token = null,
        clock = clock ?? ClockData();

  final String kind;
  final String? token;
  final String? gid;
  final int? start;
  final int? exp;
  final List<String>? dev;

  /// بالاترین زمان دیده‌شده، آخرین هم‌گام‌سازی و کدهای مهلتِ مصرف‌شده؛ بخشی از همین رکورد.
  final ClockData clock;

  /// کپی از همین رکورد با ClockData جدید (برای به‌روزرسانی hwm/usedGrace بدون دست‌زدن به توکن/مهلت)
  StoredLicense withClock(ClockData c) => kind == 'token'
      ? StoredLicense.token(token!, clock: c)
      : StoredLicense.grace(gid: gid!, start: start!, exp: exp!, dev: dev!, clock: c);

  Map<String, dynamic> toJson() => {
        'v': 2,
        ...clock.toJson(),
        ...(kind == 'token' ? {'kind': 'token', 'token': token} : {'kind': 'grace', 'gid': gid, 'start': start, 'exp': exp, 'dev': dev}),
      };

  static StoredLicense? fromJson(Object? j) {
    if (j is! Map) return null;
    final c = ClockData.fromJson(j);
    if (j['kind'] == 'token' && j['token'] is String) return StoredLicense.token(j['token'] as String, clock: c);
    if (j['kind'] == 'grace' && j['gid'] is String && j['start'] is num && j['exp'] is num && j['dev'] is List) {
      return StoredLicense.grace(
        gid: j['gid'] as String,
        start: (j['start'] as num).toInt(),
        exp: (j['exp'] as num).toInt(),
        dev: [for (final e in j['dev'] as List) '$e'],
        clock: c,
      );
    }
    return null;
  }
}

/// ذخیرهٔ رمزشده (DPAPI) بیرون از دیتابیس، در دو مسیر مستقل
class LicenseStore {
  LicenseStore({List<Directory>? dirs}) : dirs = dirs ?? _defaultDirs();
  final List<Directory> dirs;

  static List<Directory> _defaultDirs() {
    final env = Platform.environment;
    if (Platform.isWindows) {
      return [
        if (env['LOCALAPPDATA'] != null) Directory('${env['LOCALAPPDATA']}\\Kodel\\license'),
        if (env['PROGRAMDATA'] != null) Directory('${env['PROGRAMDATA']}\\Kodel\\license'),
      ];
    }
    return [Directory('${Directory.systemTemp.path}/kodel-license')];
  }

  Object? _readJson(File f) {
    try {
      if (!f.existsSync()) return null;
      final plain = WinNative.unprotect(f.readAsBytesSync());
      if (plain == null) return null;
      return jsonDecode(utf8.decode(plain));
    } catch (_) {
      return null;
    }
  }

  bool _writeJson(Directory d, String name, Object json) {
    try {
      d.createSync(recursive: true);
      final data = WinNative.protect(Uint8List.fromList(utf8.encode(jsonEncode(json))));
      final tmp = File('${d.path}${Platform.pathSeparator}$name.tmp');
      tmp.writeAsBytesSync(data, flush: true);
      tmp.renameSync('${d.path}${Platform.pathSeparator}$name');
      return true;
    } catch (_) {
      return false;
    }
  }

  File _f(Directory d, String name) => File('${d.path}${Platform.pathSeparator}$name');

  /// همهٔ نسخه‌های سالم لایسنس در هر دو مسیر (برای ادغام بیشینهٔ ساعت، نه فقط اولین یافته)
  List<StoredLicense> _allReadable() => [
        for (final d in dirs)
          if (StoredLicense.fromJson(_readJson(_f(d, 'license.bin'))) case final v?) v,
      ];

  /// ClockData باقی‌مانده از نگارش قدیمی‌تر (فایل جداگانهٔ clock.bin)؛ فقط برای مهاجرتِ
  /// یک‌بارهٔ نصب‌های قبلی خوانده می‌شود، هرگز منبع اصلی نیست و در نگارش جدید نوشته نمی‌شود.
  ClockData _legacyClock() {
    var out = ClockData();
    for (final d in dirs) {
      final j = _readJson(_f(d, 'clock.bin'));
      if (j != null) out = out.mergedWith(ClockData.fromJson(j));
    }
    return out;
  }

  /// شناسهٔ یکتای «همان لایسنس»: برای توکن، خودِ متن امضاشده (هر تفاوتی یعنی توکن دیگری
  /// است)؛ برای مهلت، شناسهٔ مهلت (gid). فقط رکوردهای با همین شناسه با هم ادغام می‌شوند؛
  /// هرگز ساعت/usedGrace دو لایسنسِ متفاوت با هم ترکیب نمی‌شود.
  static String _identity(StoredLicense s) => s.kind == 'token' ? 'tok:${s.token}' : 'grace:${s.gid}';

  static StoredLicense _mergeSameIdentity(List<StoredLicense> group) {
    var clock = group.first.clock;
    for (final v in group.skip(1)) {
      clock = clock.mergedWith(v.clock);
    }
    return group.first.withClock(clock);
  }

  /// نسخهٔ سالم با بیشینهٔ hwm/lastSync و اجتماع usedGrace از بین **همهٔ** نسخه‌های
  /// سالم هر دو مسیر که همان لایسنس را حمل می‌کنند (نه فقط انتخاب یک رکورد برنده)،
  /// به‌علاوهٔ مهاجرتِ یک‌بارهٔ clock.bin قدیمی در صورت وجود. اگر یک مسیر خراب/غایب
  /// باشد، اطلاعات معتبر مسیر دیگر کامل حفظ می‌شود. اگر دو مسیر لایسنس‌های متفاوتی
  /// داشته باشند (مثلاً یکی از قلم افتاده و نسخهٔ قدیمی‌تری مانده)، فقط لایسنسِ با
  /// بیشینهٔ hwm برنده می‌شود و ساعتش با لایسنس دیگر ترکیب نمی‌شود.
  /// null = هیچ‌جا ذخیره نشده یا خراب است.
  StoredLicense? readLicense() {
    final all = _allReadable();
    if (all.isEmpty) return null;

    final groups = <String, List<StoredLicense>>{};
    for (final v in all) {
      groups.putIfAbsent(_identity(v), () => []).add(v);
    }
    final merged = [for (final g in groups.values) _mergeSameIdentity(g)];

    var best = merged.first;
    for (final v in merged.skip(1)) {
      if (v.clock.hwm > best.clock.hwm) best = v;
    }
    final legacy = _legacyClock();
    if (legacy.hwm > 0 || legacy.usedGrace.isNotEmpty) {
      best = best.withClock(best.clock.mergedWith(legacy));
    }
    return best;
  }

  /// آیا فایلی وجود دارد ولی خوانده نمی‌شود (دستکاری/کپی از دستگاه دیگر)؟
  bool get licenseFileExistsButUnreadable {
    if (readLicense() != null) return false;
    return dirs.any((d) => _f(d, 'license.bin').existsSync());
  }

  bool writeLicense(StoredLicense l) {
    var any = false;
    for (final d in dirs) {
      any = _writeJson(d, 'license.bin', l.toJson()) || any;
    }
    return any;
  }
}
