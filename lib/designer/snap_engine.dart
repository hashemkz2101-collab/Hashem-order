import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

/// موتور اتصال مغناطیسی کودوک (Snap Engine).
///
/// این فایل فقط هندسهٔ خالص است (بدون رسم و بدون وابستگی به بوم): گوشه‌های هندسی ابزارها با شناسهٔ
/// پایدار، قطعهٔ کودوک با چهار ضلع و چهار گوشه، و محاسبهٔ مسیر ابزار بعدی که دو ضلع آزاد کودوک را
/// دنبال می‌کند و بدون فاصله و بریدگی به مسیر اصلی (ابزار قرینه) برمی‌گردد.
/// همهٔ اتصال‌ها رابطه‌محورند: ورودی‌ها ابزار مرجع، شناسهٔ گوشه و اندازه‌اند و مختصات از آن‌ها
/// محاسبه می‌شود؛ با تغییر ضخامت ابزارها یا اندازهٔ کودوک همه‌چیز دوباره محاسبه می‌شود.

/// گوشه‌های هندسی هر ابزار کنار زیح (نیمهٔ راست؛ نیمهٔ چپ قرینه است).
/// هر ابزار یک حلقهٔ دور جیگ است و در هر گوشهٔ جیگ دو گوشهٔ هندسی دارد: لبهٔ بیرونی و لبهٔ داخلی.
enum ToolCorner {
  trOut('tr_out', 'بالا-راست، گوشهٔ بیرونی', false, true),
  trIn('tr_in', 'بالا-راست، گوشهٔ داخلی', false, false),
  brOut('br_out', 'پایین-راست، گوشهٔ بیرونی', true, true),
  brIn('br_in', 'پایین-راست، گوشهٔ داخلی', true, false);

  const ToolCorner(this.id, this.label, this.bottom, this.outer);

  /// شناسهٔ پایدار (در طرح ذخیره می‌شود)
  final String id;
  final String label;
  final bool bottom;
  final bool outer;

  static ToolCorner fromId(String id, ToolCorner fallback) {
    for (final c in values) {
      if (c.id == id) return c;
    }
    return fallback;
  }
}

/// فاصلهٔ لبهٔ بیرونی و داخلی یک ابزار از لبهٔ جیگ (سانتی‌متر)
class ToolInset {
  const ToolInset(this.outer, this.inner);
  final double outer;
  final double inner;
}

/// قطعهٔ کودوک: مربعی با چهار گوشه و چهار ضلع. گوشهٔ ۰ (لنگر) روی گوشهٔ انتخاب‌شدهٔ ابزار مرجع است.
/// ضلع i از گوشهٔ i تا گوشهٔ i+1 است. ضلع‌های ۰ و ۳ از لنگر می‌گذرند (کنار ابزار مرجع)،
/// ضلع‌های ۱ و ۲ ضلع‌های آزاد روبه‌روی داخل جیگ‌اند و در گوشهٔ ۲ به هم می‌رسند.
class KodokPiece {
  const KodokPiece({required this.anchor, required this.u, required this.v, required this.size});

  final Offset anchor;

  /// بردار یکهٔ جهت اول (راستای ضلع اول ابزار مرجع به سمت داخل)
  final Offset u;

  /// بردار یکهٔ جهت دوم (راستای ضلع دوم ابزار مرجع به سمت داخل)
  final Offset v;
  final double size;

  Offset corner(int i) {
    switch (i % 4) {
      case 0:
        return anchor;
      case 1:
        return anchor + u * size;
      case 2:
        return anchor + u * size + v * size;
      default:
        return anchor + v * size;
    }
  }

  List<Offset> get corners => [for (var i = 0; i < 4; i++) corner(i)];
  Offset sideStart(int i) => corner(i);
  Offset sideEnd(int i) => corner(i + 1);
  Rect get bounds => Rect.fromPoints(corner(0), corner(2));

  /// زاویهٔ ضلع اول نسبت به محور افقی (برای چرخش تپهٔ وسط)
  double get angle => math.atan2(u.dy, u.dx);

  /// قرینهٔ افقی نسبت به محور x = cx
  KodokPiece mirroredX(double cx) => KodokPiece(
        anchor: Offset(2 * cx - anchor.dx, anchor.dy),
        u: Offset(-u.dx, u.dy),
        v: Offset(-v.dx, v.dy),
        size: size,
      );
}

class SnapResult {
  const SnapResult(this.path, this.snapped, {this.entrySide = -1, this.rejoined = false});

  /// مسیر نهایی (ابزار از مسیر اصلی جدا می‌شود، دو ضلع آزاد کودوک را دنبال می‌کند و برمی‌گردد)
  final List<Offset> path;
  final bool snapped;

  /// ضلعی از کودوک که مسیر اول به آن رسید
  final int entrySide;

  /// آیا مسیر پس از کودوک دوباره به مسیر اصلی (ابزار قرینه) وصل شد
  final bool rejoined;
}

class SnapEngine {
  SnapEngine._();

  /// فاصلهٔ لبهٔ بیرونی/داخلی هر ابزار از لبهٔ جیگ، از روی فاصله‌ها و ضخامت‌ها
  static List<ToolInset> insets(List<double> gapsCm, List<double> heightsCm) {
    final out = <ToolInset>[];
    var d = 0.0;
    for (var i = 0; i < heightsCm.length; i++) {
      d += gapsCm[i];
      final o = d;
      d += heightsCm[i];
      out.add(ToolInset(o, d));
    }
    return out;
  }

  /// موقعیت گوشهٔ هندسی واقعی ابزار (نیمهٔ راست جیگ [jig])
  static Offset cornerPoint(Rect jig, ToolInset t, ToolCorner c) {
    final d = c.outer ? t.outer : t.inner;
    return Offset(jig.right - d, c.bottom ? jig.bottom - d : jig.top + d);
  }

  /// کودوکی به اندازهٔ [size] که لنگرش روی گوشهٔ [c] از ابزار با فاصلهٔ [t] است و به سمت داخل جیگ می‌رود
  static KodokPiece pieceAt(Rect jig, ToolInset t, ToolCorner c, double size) => KodokPiece(
        anchor: cornerPoint(jig, t, c),
        u: const Offset(-1, 0),
        v: Offset(0, c.bottom ? -1 : 1),
        size: size,
      );

  static double _cross(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;

  /// برخورد پاره‌خط p→q با پاره‌خط a→b: t روی pq و s روی ab (هر دو بین ۰ و ۱ داخل پاره‌خط)
  static ({double t, double s})? _intersect(Offset p, Offset q, Offset a, Offset b) {
    final r = q - p;
    final e = b - a;
    final denom = _cross(r, e);
    if (denom.abs() < 1e-12) return null;
    final ap = a - p;
    final t = _cross(ap, e) / denom;
    final s = _cross(ap, r) / denom;
    return (t: t, s: s);
  }

  static bool _inside(({double t, double s}) h) {
    const eps = 1e-6;
    return h.t >= -eps && h.t <= 1 + eps && h.s >= -eps && h.s <= 1 + eps;
  }

  /// مسیر ابزار بعدی ([path] در جهت حرکت) را به کودوک [k] می‌چسباند:
  ///  ۱) مسیر تا نخستین برخورد با یکی از دو ضلع آزاد ادامه دارد (ضلع اول)،
  ///  ۲) روی ضلع اول تا گوشهٔ مشترک دو ضلع آزاد می‌رود و همان‌جا ۹۰ درجه می‌پیچد،
  ///  ۳) ضلع دوم را دنبال می‌کند،
  ///  ۴) در نخستین برخورد با مسیر اصلی به آن برمی‌گردد و بقیهٔ مسیر (تا ابزار قرینه) ادامه می‌یابد.
  /// اگر مسیر به کودوک نرسد، بدون تغییر برگردانده می‌شود.
  static SnapResult wrapPath(List<Offset> path, KodokPiece k) {
    if (path.length < 2) return SnapResult(path, false);
    var ei = -1;
    var et = 0.0;
    var side = -1;
    for (var i = 0; i < path.length - 1 && ei < 0; i++) {
      var bestT = double.infinity;
      var bestSide = -1;
      for (final sd in const [1, 2]) {
        final h = _intersect(path[i], path[i + 1], k.sideStart(sd), k.sideEnd(sd));
        if (h == null || !_inside(h)) continue;
        if (h.t < bestT) {
          bestT = h.t;
          bestSide = sd;
        }
      }
      if (bestSide > 0) {
        ei = i;
        et = bestT.clamp(0.0, 1.0).toDouble();
        side = bestSide;
      }
    }
    if (ei < 0) return SnapResult(path, false);

    final entry = path[ei] + (path[ei + 1] - path[ei]) * et;
    final pts = <Offset>[...path.sublist(0, ei + 1), entry, k.corner(2)];
    final sideB = side == 1 ? 2 : 1;
    final far = side == 1 ? k.corner(3) : k.corner(1);

    var rejoined = false;
    for (var j = ei; j < path.length - 1; j++) {
      final s0 = j == ei ? entry : path[j];
      final h = _intersect(s0, path[j + 1], k.sideStart(sideB), k.sideEnd(sideB));
      if (h == null || !_inside(h)) continue;
      if (j == ei && h.t <= 1e-6) continue;
      final exit = s0 + (path[j + 1] - s0) * h.t.clamp(0.0, 1.0).toDouble();
      pts.add(exit);
      pts.addAll(path.sublist(j + 1));
      rejoined = true;
      break;
    }
    if (!rejoined) pts.add(far);

    final clean = <Offset>[];
    for (final p in pts) {
      if (clean.isEmpty || (p - clean.last).distance > 1e-9) clean.add(p);
    }
    return SnapResult(clean, true, entrySide: side, rejoined: rejoined);
  }

  /// اتصال پشت‌سرهم چند کودوک روی یک مسیر
  static List<Offset> wrapAll(List<Offset> path, List<KodokPiece> pieces) {
    var p = path;
    for (final k in pieces) {
      p = wrapPath(p, k).path;
    }
    return p;
  }

  /// آیا مربع کودوک کاملاً داخل ناحیهٔ [area] است
  static bool fits(KodokPiece k, Rect area) {
    final b = k.bounds;
    const e = 1e-6;
    return b.left >= area.left - e && b.right <= area.right + e && b.top >= area.top - e && b.bottom <= area.bottom + e;
  }
}
