import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'win_native.dart';

/// آنچه روی دیسک از لایسنس نگه می‌داریم: یا یک توکن امضاشده، یا یک «مهلت» مصرف‌شده
class StoredLicense {
  StoredLicense.token(this.token)
      : kind = 'token',
        gid = null,
        start = null,
        exp = null,
        dev = null;

  StoredLicense.grace({required String this.gid, required int this.start, required int this.exp, required List<String> this.dev})
      : kind = 'grace',
        token = null;

  final String kind;
  final String? token;
  final String? gid;
  final int? start;
  final int? exp;
  final List<String>? dev;

  Map<String, dynamic> toJson() => kind == 'token'
      ? {'kind': 'token', 'token': token}
      : {'kind': 'grace', 'gid': gid, 'start': start, 'exp': exp, 'dev': dev};

  static StoredLicense? fromJson(Object? j) {
    if (j is! Map) return null;
    if (j['kind'] == 'token' && j['token'] is String) return StoredLicense.token(j['token'] as String);
    if (j['kind'] == 'grace' && j['gid'] is String && j['start'] is num && j['exp'] is num && j['dev'] is List) {
      return StoredLicense.grace(
        gid: j['gid'] as String,
        start: (j['start'] as num).toInt(),
        exp: (j['exp'] as num).toInt(),
        dev: [for (final e in j['dev'] as List) '$e'],
      );
    }
    return null;
  }
}

/// «بالاترین زمان دیده‌شده» و وضعیت هم‌گام‌سازی (برای تشخیص عقب بردن ساعت)
class ClockData {
  ClockData({this.hwm = 0, this.lastSync = 0, Set<String>? usedGrace}) : usedGrace = usedGrace ?? <String>{};
  int hwm;
  int lastSync;
  final Set<String> usedGrace;

  Map<String, dynamic> toJson() => {'hwm': hwm, 'lastSync': lastSync, 'usedGrace': usedGrace.toList()};

  static ClockData? fromJson(Object? j) {
    if (j is! Map) return null;
    return ClockData(
      hwm: j['hwm'] is num ? (j['hwm'] as num).toInt() : 0,
      lastSync: j['lastSync'] is num ? (j['lastSync'] as num).toInt() : 0,
      usedGrace: {for (final e in (j['usedGrace'] as List? ?? const [])) '$e'},
    );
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

  /// اولین نسخهٔ سالم؛ null = ذخیره نشده یا خراب
  StoredLicense? readLicense() {
    for (final d in dirs) {
      final v = StoredLicense.fromJson(_readJson(_f(d, 'license.bin')));
      if (v != null) return v;
    }
    return null;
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

  ClockData readClock() {
    final out = ClockData();
    for (final d in dirs) {
      final c = ClockData.fromJson(_readJson(_f(d, 'clock.bin')));
      if (c == null) continue;
      if (c.hwm > out.hwm) out.hwm = c.hwm;
      if (c.lastSync > out.lastSync) out.lastSync = c.lastSync;
      out.usedGrace.addAll(c.usedGrace);
    }
    return out;
  }

  bool writeClock(ClockData c) {
    var any = false;
    for (final d in dirs) {
      any = _writeJson(d, 'clock.bin', c.toJson()) || any;
    }
    return any;
  }
}
