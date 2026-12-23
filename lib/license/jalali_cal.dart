// تقویم شمسی برای محاسبهٔ مهلت‌ها؛ همان الگوریتم سرور (jalaali) که با ۲۰هزار تاریخ آزموده شده است.

class JDate {
  const JDate(this.y, this.m, this.d);
  final int y, m, d;

  @override
  bool operator ==(Object other) => other is JDate && other.y == y && other.m == m && other.d == d;

  @override
  int get hashCode => Object.hash(y, m, d);

  @override
  String toString() => '${y.toString().padLeft(4, '0')}/${m.toString().padLeft(2, '0')}/${d.toString().padLeft(2, '0')}';
}

class JalaliCal {
  /// وقت تهران بدون ساعت تابستانی
  static const int tehranOffset = 12600;

  static const List<int> _breaks = [
    -61, 9, 38, 199, 426, 686, 756, 818, 1111, 1181, 1210, 1635, 2060, 2097, 2192, 2262, 2324, 2394, 2456, 3178,
  ];

  static int _floorMod(int a, int b) => a - b * (a / b).floor();

  /// [leap, gy, march]
  static List<int> _jalCal(int jy) {
    final bl = _breaks.length;
    final gy = jy + 621;
    var leapJ = -14;
    var jp = _breaks[0];
    var jump = 0;
    if (jy < jp || jy >= _breaks[bl - 1]) {
      throw ArgumentError('سال شمسی خارج از بازه');
    }
    for (var i = 1; i < bl; i++) {
      final jm = _breaks[i];
      jump = jm - jp;
      if (jy < jm) break;
      leapJ += (jump ~/ 33) * 8 + (_floorMod(jump, 33) ~/ 4);
      jp = jm;
    }
    var n = jy - jp;
    leapJ += (n ~/ 33) * 8 + ((_floorMod(n, 33) + 3) ~/ 4);
    if (_floorMod(jump, 33) == 4 && jump - n == 4) leapJ++;
    final leapG = (gy ~/ 4) - ((((gy ~/ 100) + 1) * 3) ~/ 4) - 150;
    final march = 20 + leapJ - leapG;
    if (jump - n < 6) {
      n = n - jump + ((jump + 4) ~/ 33) * 33;
    }
    final leap = _floorMod(_floorMod(n + 1, 33) - 1, 4);
    return [leap, gy, march];
  }

  static bool isLeap(int jy) => _jalCal(jy)[0] == 0;

  static int monthLength(int jy, int jm) {
    if (jm <= 6) return 31;
    if (jm <= 11) return 30;
    return isLeap(jy) ? 30 : 29;
  }

  static int _g2d(int gy, int gm, int gd) {
    final d = (((gy + ((gm - 8) ~/ 6) + 100100) * 1461) ~/ 4) + ((153 * _floorMod(gm + 9, 12) + 2) ~/ 5) + gd - 34840408;
    return d - ((((gy + 100100 + ((gm - 8) ~/ 6)) ~/ 100) * 3) ~/ 4) + 752;
  }

  static List<int> _d2g(int jdn) {
    var j = 4 * jdn + 139361631;
    j = j + (((4 * jdn + 183187720) ~/ 146097) * 3 ~/ 4) * 4 - 3908;
    final i = ((_floorMod(j, 1461)) ~/ 4) * 5 + 308;
    final gd = (_floorMod(i, 153) ~/ 5) + 1;
    final gm = _floorMod(i ~/ 153, 12) + 1;
    final gy = (j ~/ 1461) - 100100 + ((8 - gm) ~/ 6);
    return [gy, gm, gd];
  }

  static int _j2d(int jy, int jm, int jd) {
    final c = _jalCal(jy);
    return _g2d(c[1], 3, c[2]) + (jm - 1) * 31 - (jm ~/ 7) * (jm - 7) + jd - 1;
  }

  static JDate _d2j(int jdn) {
    final gy = _d2g(jdn)[0];
    var jy = gy - 621;
    final c = _jalCal(jy);
    final jdn1f = _g2d(gy, 3, c[2]);
    var k = jdn - jdn1f;
    if (k >= 0) {
      if (k <= 185) {
        return JDate(jy, 1 + (k ~/ 31), _floorMod(k, 31) + 1);
      }
      k -= 186;
    } else {
      jy -= 1;
      k += 179;
      if (c[0] == 1) k++;
    }
    return JDate(jy, 7 + (k ~/ 30), _floorMod(k, 30) + 1);
  }

  static JDate fromGregorian(int gy, int gm, int gd) => _d2j(_g2d(gy, gm, gd));

  static List<int> toGregorian(JDate j) => _d2g(_j2d(j.y, j.m, j.d));

  /// تاریخ شمسیِ روز تهرانِ یک لحظهٔ UTC (epoch ثانیه)
  static JDate fromEpoch(int ts) {
    final t = DateTime.fromMillisecondsSinceEpoch((ts + tehranOffset) * 1000, isUtc: true);
    return fromGregorian(t.year, t.month, t.day);
  }

  /// ۲۳:۵۹:۵۹ تهرانِ یک روز شمسی، epoch ثانیه
  static int endOfDay(JDate j) {
    final g = toGregorian(j);
    return DateTime.utc(g[0], g[1], g[2], 23, 59, 59).millisecondsSinceEpoch ~/ 1000 - tehranOffset;
  }

  /// افزودن ماه؛ اگر روز در ماه مقصد نبود، آخرین روز همان ماه
  static JDate addMonths(JDate j, int n) {
    final total = (j.m - 1) + n;
    final y = j.y + (total / 12).floor();
    final m = _floorMod(total, 12) + 1;
    final d = j.d < monthLength(y, m) ? j.d : monthLength(y, m);
    return JDate(y, m, d);
  }

  /// پایان اعتبار n ماه شمسی بعد از [fromTs] (انتهای روز هم‌تاریخ)
  static int expiryFrom(int fromTs, int months) => endOfDay(addMonths(fromEpoch(fromTs), months));

  static String format(int ts) => fromEpoch(ts).toString();
}
