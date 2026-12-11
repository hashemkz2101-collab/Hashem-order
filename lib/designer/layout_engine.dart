// موتور چیدمان: از تنظیمات طراحی، فهرست نوارها و تصاویر قابل رسم (به سانتی‌متر) می‌سازد.
// منطق‌ها مطابق DecorationGeometry برنامهٔ قبلی (sleeveLayout، janTakLayout، pendol و ...).
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Path;

import 'asset_library.dart';
import 'design_models.dart';
import 'size_rules.dart';

typedef MetricsOf = ImageMetrics? Function(AssetKind kind, String code);

/// ارتفاع ردیفی که تصویرش پیدا نشد
const double missingRowHeightCm = 1;

/// نوار ابزار: تصویر در طول پاره‌خط a→b تکرار می‌شود و در سمت چپِ مسیر حرکت به ضخامت thickness پهن است
class Band {
  Band({
    required this.kind,
    required this.code,
    required this.a,
    required this.b,
    required this.thickness,
    this.repeatGapCm = 0,
    this.tag = '',
    this.reversed = false,
  });

  final AssetKind kind;
  final String code;
  final Offset a;
  final Offset b;
  final double thickness;
  final double repeatGapCm;
  final String tag;
  final bool reversed;

  double get length => (b - a).distance;
  double get angle => math.atan2(b.dy - a.dy, b.dx - a.dx);
}

/// یک تصویر منفرد (جان‌تک، ول، کودوک، ابزار وسط)
class Sprite {
  Sprite({required this.kind, required this.code, required this.rect, this.tag = ''});
  final AssetKind kind;
  final String code;
  final Rect rect;
  final String tag;
}

/// ناحیه‌ای که با تصویر پر می‌شود (تویی)
class Fill {
  Fill({required this.kind, required this.code, required this.rect, this.tag = ''});
  final AssetKind kind;
  final String code;
  final Rect rect;
  final String tag;
}

/// نتیجهٔ چیدمان یک بوم
class CanvasLayout {
  CanvasLayout({required this.widthCm, required this.heightCm, required this.title});
  final double widthCm;
  final double heightCm;
  final String title;
  final List<Band> bands = [];
  final List<Sprite> sprites = [];
  final List<Fill> fills = [];

  /// خطوط راهنما (لبهٔ جیگ، یقه، پندول) — فقط نمایش
  final List<Path> guides = [];

  /// دهانه‌ها (یقه) که سفید/خالی رسم می‌شوند
  final List<Path> cutouts = [];
  final List<String> warnings = [];

  bool get isEmpty => bands.isEmpty && sprites.isEmpty && fills.isEmpty;
}

class LayoutEngine {
  LayoutEngine(this.metricsOf);
  final MetricsOf metricsOf;

  double rowHeight(DecorationRow r) => metricsOf(r.kind, r.code)?.heightCm ?? missingRowHeightCm;

  ImageMetrics _m(AssetKind k, String code, [double fallback = 3]) =>
      metricsOf(k, code) ?? ImageMetrics(fallback, fallback);

  // ------------------------------------------------------------------ پشته (آستین، شلوار، تک، دامن)

  /// ردیف‌ها از پایین به بالا؛ هر ردیف با فاصلهٔ خودش از بالای ردیف قبلی. خروجی: y بالای آخرین ردیف
  double stackRows(
    CanvasLayout out,
    List<DecorationRow> rows, {
    required double left,
    required double right,
    required double bottom,
    double extraFirstGapMm = 0,
  }) {
    var y = bottom;
    var first = true;
    for (final r in rows) {
      if (!r.enabled) continue;
      var gap = r.gapMm.clamp(-1000, 1000) / 10;
      if (first) gap += extraFirstGapMm / 10;
      first = false;
      final rowBottom = y - gap;
      final h = rowHeight(r);
      if (r.code.trim().isNotEmpty) {
        out.bands.add(Band(
          kind: r.kind,
          code: r.code,
          a: Offset(left, rowBottom),
          b: Offset(right, rowBottom),
          thickness: h,
          repeatGapCm: r.repeatGapMm / 10,
          tag: r.id,
          reversed: r.reversed,
        ));
      }
      y = rowBottom - h;
    }
    return y;
  }

  // ------------------------------------------------------------------ جان‌تک

  void janTak(CanvasLayout out, JanTakConfig c, {required double centerX, required double baseY, String tag = 'jantak'}) {
    if (!c.enabled || c.code.trim().isEmpty) return;
    final m = _m(c.kind, c.code);
    final stepX = m.widthCm + c.horizontalGapMm / 10;
    final stepY = m.heightCm + c.verticalGapMm / 10;
    final cx = centerX + c.offsetXMm / 10;
    final y0 = baseY - c.initialGapMm / 10;
    final base = c.baseCount < 1 ? 1 : c.baseCount;
    final rowsN = c.rowCount < 1 ? 1 : c.rowCount;

    void row(int r, int count, [double shift = 0]) {
      final bottom = y0 - r * stepY;
      final total = count * m.widthCm + (count - 1) * (stepX - m.widthCm);
      var x = cx - total / 2 + shift;
      for (var i = 0; i < count; i++) {
        out.sprites.add(Sprite(
            kind: c.kind, code: c.code, rect: Rect.fromLTWH(x, bottom - m.heightCm, m.widthCm, m.heightCm), tag: tag));
        x += stepX;
      }
    }

    switch (c.arrangement) {
      case JanTakArrangement.triangle:
        // از تعداد پایه تا یک گل؛ مثلث فقط یک بار ساخته می‌شود
        for (var r = 0; r < base; r++) {
          row(r, base - r);
        }
      case JanTakArrangement.grid:
        for (var r = 0; r < rowsN; r++) {
          row(r, base);
        }
      case JanTakArrangement.staggered:
        for (var r = 0; r < rowsN; r++) {
          row(r, r.isEven ? base : math.max(1, base - 1));
        }
      case JanTakArrangement.zigzag:
        // هر ردیف یک گل؛ یکی در راست و یکی در چپ
        for (var r = 0; r < rowsN; r++) {
          row(r, 1, (r.isEven ? 1 : -1) * stepX / 2);
        }
    }
  }

  // ------------------------------------------------------------------ ول

  void vol(CanvasLayout out, VolConfig c, {required double centerX, required double baseY, String tag = 'vol'}) {
    if (!c.enabled) return;
    final y0 = baseY - c.capGapMm / 10;
    var outerHalf = 0.0; // فاصلهٔ لبهٔ بیرونی ردیف قبلی از وسط
    for (var i = 0; i < c.rows.length; i++) {
      final r = c.rows[i];
      if (r.code.trim().isEmpty) continue;
      final m = _m(AssetKind.vol, r.code);
      final List<double> centers;
      if (i == 0) {
        centers = [centerX];
        outerHalf = m.widthCm / 2;
      } else {
        final d = outerHalf + r.sideGapMm / 10 + m.widthCm / 2;
        centers = [centerX - d, centerX + d];
        outerHalf = d + m.widthCm / 2;
      }
      final reps = r.repeat < 1 ? 1 : r.repeat;
      for (final x in centers) {
        for (var k = 0; k < reps; k++) {
          final bottom = y0 - r.floorOffsetMm / 10 - k * (m.heightCm + r.repeatGapMm / 10);
          out.sprites.add(Sprite(
              kind: AssetKind.vol,
              code: r.code,
              rect: Rect.fromLTWH(x - m.widthCm / 2, bottom - m.heightCm, m.widthCm, m.heightCm),
              tag: '$tag:${r.id}'));
        }
      }
    }
  }

  // ------------------------------------------------------------------ بخش پشته‌ای

  CanvasLayout stackSection(StackSection s, String title) {
    final out = CanvasLayout(widthCm: s.widthCm, heightCm: s.heightCm, title: title);
    final top = stackRows(out, s.rows, left: 0, right: s.widthCm, bottom: s.heightCm);
    janTak(out, s.janTak, centerX: s.widthCm / 2, baseY: top);
    vol(out, s.vol, centerX: s.widthCm / 2, baseY: top);
    if (top < 0) out.warnings.add('ابزارها از بالای بوم بیرون زده‌اند.');
    return out;
  }

  // ------------------------------------------------------------------ دامن و رکب

  /// خروجی: y بالای دامن
  double trim(CanvasLayout out, BodyTrim t, {required double width, required double height, required double rekabInnerHalf, required double rekabTop}) {
    final damanTop = stackRows(out, t.daman, left: 0, right: width, bottom: height, extraFirstGapMm: t.damanFloorMm - _firstGap(t.daman));
    final rk = t.rekab;
    final bottom = damanTop - rk.capGapMm / 10;
    final top = rekabTop + rk.topOffsetMm / 10;
    if (rk.rows.isEmpty || bottom <= top) return damanTop;
    final cx = width / 2;
    var inner = rekabInnerHalf + rk.innerOffsetMm / 10; // فاصله از وسط
    for (final r in rk.rows) {
      if (!r.enabled) continue;
      final h = rowHeight(r);
      inner += r.gapMm / 10;
      if (r.code.trim().isNotEmpty) {
        // چپ: حرکت رو به بالا ← نوار به سمت بیرون (چپ)
        out.bands.add(Band(
            kind: r.kind, code: r.code, a: Offset(cx - inner, bottom), b: Offset(cx - inner, top),
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10));
        // راست (قرینه): حرکت رو به پایین ← نوار به سمت بیرون (راست)
        out.bands.add(Band(
            kind: r.kind, code: r.code, a: Offset(cx + inner, top), b: Offset(cx + inner, bottom),
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10));
      }
      inner += h;
    }
    final groupInner = rekabInnerHalf + rk.innerOffsetMm / 10;
    if (rk.capCode.trim().isNotEmpty) {
      final m = _m(AssetKind.tappe, rk.capCode);
      final gap = rk.capRepeatGapMm / 10;
      for (final side in [-1, 1]) {
        var x = groupInner;
        while (x + m.widthCm <= inner + 0.001 || x == groupInner) {
          final left = side < 0 ? cx - x - m.widthCm : cx + x;
          out.sprites.add(Sprite(
              kind: AssetKind.tappe, code: rk.capCode,
              rect: Rect.fromLTWH(left, bottom - m.heightCm, m.widthCm, m.heightCm), tag: 'rekabCap'));
          x += m.widthCm + gap;
          if (m.widthCm + gap <= 0) break;
        }
      }
    }
    return damanTop;
  }

  double _firstGap(List<DecorationRow> rows) => rows.where((r) => r.enabled).firstOrNull?.gapMm ?? 0;

  // ------------------------------------------------------------------ جیگ و یقه

  Rect jigRect(SizesStage s) => Rect.fromLTWH(
      (s.bodyWidthCm - s.jigWidthCm) / 2, SizeRules.jigTopMarginCm, s.jigWidthCm, s.jigLengthCm);

  Path collarPath(double centerX, double top, double width, double depth) {
    final half = width / 2;
    return Path()
      ..moveTo(centerX - half, top)
      ..cubicTo(centerX - half, top + depth * 0.75, centerX - half * 0.55, top + depth, centerX, top + depth)
      ..cubicTo(centerX + half * 0.55, top + depth, centerX + half, top + depth * 0.75, centerX + half, top)
      ..close();
  }

  void jig(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final j = d.jig;
    final r = jigRect(s);
    out.guides.add(Path()..addRect(r));
    out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, s.collarWidthCm, s.collarLengthCm + SizeRules.jigTopMarginCm));

    // ابزارهای کنار زیح: از لبهٔ جیگ به داخل (چپ، پایین، راست)
    var inset = 0.0;
    for (final row in j.edgeRows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      if (row.code.trim().isNotEmpty) {
        final l = r.left + inset, rr = r.right - inset, b = r.bottom - inset, t = r.top;
        out.bands
          ..add(Band(kind: row.kind, code: row.code, a: Offset(l, t), b: Offset(l, b), thickness: h, tag: row.id))
          ..add(Band(kind: row.kind, code: row.code, a: Offset(l, b), b: Offset(rr, b), thickness: h, tag: row.id))
          ..add(Band(kind: row.kind, code: row.code, a: Offset(rr, b), b: Offset(rr, t), thickness: h, tag: row.id));
      }
      inset += h;
    }

    // تویی: از ۱۱ سانتی پایین‌تر از بالای جیگ تا فاصلهٔ تهی از کف جیگ
    final tahiTop = r.top + j.tahiTopCm;
    final tahiBottom = r.bottom - j.tahiBottomGapMm / 10 - inset;
    final tahiHalf = s.collarWidthCm / 2;
    final cx = s.bodyWidthCm / 2;
    if (tahiBottom <= tahiTop) {
      out.warnings.add('برای تویی جای کافی در جیگ نیست؛ تعداد ابزار کنار زیح یا فاصله‌ها را کم کنید.');
      return;
    }
    final tahi = Rect.fromLTRB(cx - tahiHalf, tahiTop, cx + tahiHalf, tahiBottom);
    if (j.tahiCode.trim().isNotEmpty) {
      out.fills.add(Fill(kind: AssetKind.tappe, code: j.tahiCode, rect: tahi, tag: 'tahi'));
    } else {
      out.guides.add(Path()..addRect(tahi));
    }
    // ابزارهای کنار تویی: از لبهٔ تویی به بیرون (چپ، پایین، راست)
    var outset = 0.0;
    for (final row in j.tahiSideRows) {
      if (!row.enabled) continue;
      outset += row.gapMm / 10;
      final h = rowHeight(row);
      if (row.code.trim().isNotEmpty) {
        final l = tahi.left - outset, rr = tahi.right + outset, b = tahi.bottom + outset, t = tahi.top;
        out.bands
          ..add(Band(kind: row.kind, code: row.code, a: Offset(l, b), b: Offset(l, t), thickness: h, tag: row.id))
          ..add(Band(kind: row.kind, code: row.code, a: Offset(rr, b), b: Offset(l, b), thickness: h, tag: row.id))
          ..add(Band(kind: row.kind, code: row.code, a: Offset(rr, t), b: Offset(rr, b), thickness: h, tag: row.id));
      }
      outset += h;
    }
    // ابزار وسط زیح: زیر تویی، وسط
    if (j.centerCode.trim().isNotEmpty) {
      final m = _m(AssetKind.tools, j.centerCode);
      final top = tahi.bottom + outset + 0.3;
      out.sprites.add(Sprite(
          kind: AssetKind.tools, code: j.centerCode,
          rect: Rect.fromLTWH(cx - m.widthCm / 2, top, m.widthCm, m.heightCm), tag: 'jigCenter'));
    }
  }

  // ------------------------------------------------------------------ پندول

  /// پنج‌ضلعی پندول (مستطیل + مثلث بالا) — PendolFrameLayout
  List<Offset> pendolPolygon(double cx, double bottom, double width, double totalHeight, double triangleHeight) {
    final half = width / 2;
    final tri = triangleHeight.clamp(0, totalHeight).toDouble();
    final rectTop = bottom - (totalHeight - tri);
    return [
      Offset(cx - half, bottom),
      Offset(cx + half, bottom),
      Offset(cx + half, rectTop),
      Offset(cx, bottom - totalHeight),
      Offset(cx - half, rectTop),
    ];
  }

  /// جابه‌جایی چندضلعی محدب به داخل (ترتیب رئوس پادساعتگرد در مختصات صفحه)
  static List<Offset>? insetPolygon(List<Offset> pts, double d) {
    if (d == 0) return pts;
    final n = pts.length;
    final lines = <(Offset, Offset)>[];
    for (var i = 0; i < n; i++) {
      final a = pts[i], b = pts[(i + 1) % n];
      final dir = b - a;
      final len = dir.distance;
      if (len == 0) return null;
      final nrm = Offset(dir.dy / len, -dir.dx / len); // سمت چپ حرکت = داخل
      lines.add((a + nrm * d, b + nrm * d));
    }
    final res = <Offset>[];
    for (var i = 0; i < n; i++) {
      final l1 = lines[(i - 1 + n) % n], l2 = lines[i];
      final p = _intersect(l1.$1, l1.$2, l2.$1, l2.$2);
      if (p == null) return null;
      res.add(p);
    }
    // اگر جهت عوض شد یعنی چندضلعی از بین رفته
    if (_area(res) * _area(pts) <= 0) return null;
    return res;
  }

  static double _area(List<Offset> p) {
    var s = 0.0;
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      s += a.dx * b.dy - b.dx * a.dy;
    }
    return s / 2;
  }

  static Offset? _intersect(Offset p1, Offset p2, Offset p3, Offset p4) {
    final d = (p1.dx - p2.dx) * (p3.dy - p4.dy) - (p1.dy - p2.dy) * (p3.dx - p4.dx);
    if (d.abs() < 1e-9) return null;
    final t = ((p1.dx - p3.dx) * (p3.dy - p4.dy) - (p1.dy - p3.dy) * (p3.dx - p4.dx)) / d;
    return Offset(p1.dx + t * (p2.dx - p1.dx), p1.dy + t * (p2.dy - p1.dy));
  }

  void pendol(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final p = d.pendol;
    if (!p.enabled || s.pocketWidthCm <= 0 || s.pocketLengthCm <= 0) return;
    final bottom = s.bodyLengthCm - p.floorCm;
    final poly = pendolPolygon(s.bodyWidthCm / 2, bottom, s.pocketWidthCm, s.pocketLengthCm, p.triangleHeightCm);
    out.guides.add(Path()..addPolygon(poly, true));
    var inset = 0.0;
    List<Offset>? inner = poly;
    for (final row in p.rows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      final pts = insetPolygon(poly, inset);
      if (pts == null) {
        out.warnings.add('ابزارهای پندول در اندازهٔ جیب جا نمی‌شوند.');
        break;
      }
      if (row.code.trim().isNotEmpty) {
        for (var i = 0; i < pts.length; i++) {
          out.bands.add(Band(kind: row.kind, code: row.code, a: pts[i], b: pts[(i + 1) % pts.length], thickness: h, tag: row.id));
        }
      }
      inset += h;
      inner = insetPolygon(poly, inset);
    }
    // گروه کودوک زیر رأس داخلی
    if (inner != null && p.kodokCode.trim().isNotEmpty && p.kodokCount > 0) {
      final apex = inner[3];
      final m = _m(AssetKind.tools, p.kodokCode);
      var y = apex.dy + 0.5;
      for (var k = 0; k < p.kodokCount; k++) {
        if (y + m.heightCm > inner[0].dy) break;
        out.sprites.add(Sprite(
            kind: AssetKind.tools, code: p.kodokCode,
            rect: Rect.fromLTWH(apex.dx - m.widthCm / 2, y, m.widthCm, m.heightCm), tag: 'kodok'));
        y += m.heightCm + p.kodokGapMm / 10;
      }
    }
  }

  // ------------------------------------------------------------------ بوم‌های بدن

  CanvasLayout front(GarmentDesign d, {bool withJig = true, bool withTrim = true, bool withPendol = true}) {
    final s = d.sizes;
    final out = CanvasLayout(widthCm: s.bodyWidthCm, heightCm: s.bodyLengthCm, title: 'جلو بدن');
    if (!s.hasBody) return out;
    final jr = jigRect(s);
    if (withTrim) {
      trim(out, d.frontTrim, width: s.bodyWidthCm, height: s.bodyLengthCm, rekabInnerHalf: jr.width / 2, rekabTop: jr.top);
    }
    if (withPendol) pendol(out, d);
    if (withJig) {
      jig(out, d);
    } else {
      out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, s.collarWidthCm, s.collarLengthCm + SizeRules.jigTopMarginCm));
    }
    return out;
  }

  CanvasLayout back(GarmentDesign d) {
    final s = d.sizes;
    final out = CanvasLayout(widthCm: s.bodyWidthCm, heightCm: s.bodyLengthCm, title: 'پشت بدن');
    if (!s.hasBody) return out;
    out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, s.collarWidthCm, d.backCollarDepthCm));
    final damanTop = trim(out, d.backTrim,
        width: s.bodyWidthCm, height: s.bodyLengthCm, rekabInnerHalf: s.jigWidthCm / 2, rekabTop: 0);
    janTak(out, d.backJanTak, centerX: s.bodyWidthCm / 2, baseY: damanTop);
    vol(out, d.backVol, centerX: s.bodyWidthCm / 2, baseY: damanTop);
    return out;
  }

  /// همهٔ کدهای استفاده‌شده (برای بارگذاری تصاویر)
  static List<(AssetKind, String)> refsOf(GarmentDesign d) {
    final r = <(AssetKind, String)>[];
    void rows(List<DecorationRow> l) => r.addAll(l.map((e) => (e.kind, e.code)));
    void stack(StackSection s) {
      rows(s.rows);
      r.add((s.janTak.kind, s.janTak.code));
      r.addAll(s.vol.rows.map((e) => (AssetKind.vol, e.code)));
    }

    stack(d.sleeve);
    stack(d.pants);
    stack(d.tak);
    rows(d.jig.edgeRows);
    rows(d.jig.tahiSideRows);
    r.add((AssetKind.tappe, d.jig.tahiCode));
    r.add((AssetKind.tools, d.jig.centerCode));
    for (final t in [d.frontTrim, d.backTrim]) {
      rows(t.daman);
      rows(t.rekab.rows);
      r.add((AssetKind.tappe, t.rekab.capCode));
    }
    rows(d.pendol.rows);
    r.add((AssetKind.tools, d.pendol.kodokCode));
    r.add((d.backJanTak.kind, d.backJanTak.code));
    r.addAll(d.backVol.rows.map((e) => (AssetKind.vol, e.code)));
    r.add((AssetKind.tappe, d.tappe.code));
    return r;
  }
}
