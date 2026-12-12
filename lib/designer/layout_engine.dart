// موتور چیدمان: از تنظیمات طراحی، فهرست نوارها و تصاویر قابل رسم (به سانتی‌متر) می‌سازد.
// منطق‌ها مطابق DecorationGeometry برنامهٔ قبلی (sleeveLayout، janTakLayout، pendol و ...).
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Path, Size;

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
    this.mirroredH = false,
    this.miterStart = false,
    this.miterEnd = false,
  });

  final AssetKind kind;
  final String code;
  final Offset a;
  final Offset b;
  final double thickness;
  final double repeatGapCm;
  final String tag;
  final bool reversed;

  /// آینهٔ افقی تصویر (چپ↔راست) در طول نوار
  final bool mirroredH;

  /// بریدگی ۴۵ درجه در ابتدا/انتهای نوار، برای اتصال با نوار عمود در گوشهٔ قاب
  /// (مثل گوشهٔ قاب عکس) — فقط وقتی دو نوار هم‌ضخامت در این گوشه به هم می‌رسند درست کار می‌کند.
  final bool miterStart;
  final bool miterEnd;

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
          mirroredH: r.mirroredH,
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
      final m = _m(r.kind, r.code);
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
              kind: r.kind,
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
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10, reversed: r.reversed));
        // راست (قرینه): حرکت رو به پایین ← نوار به سمت بیرون (راست)
        out.bands.add(Band(
            kind: r.kind, code: r.code, a: Offset(cx + inner, top), b: Offset(cx + inner, bottom),
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10, reversed: r.reversed));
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

  /// حلقهٔ ابزار دور سه ضلع یک مستطیل (باز در یک سمت)، با گوشه‌های ۴۵ درجه (مثل قاب عکس).
  /// openSide یکی از 'top','bottom','left','right' — آن ضلع کشیده نمی‌شود و گوشه‌های مجاورش بریده نمی‌شوند.
  double ringRows(CanvasLayout out, List<DecorationRow> rows, Rect rect, String openSide, {bool outward = false}) {
    var inset = 0.0;
    for (final row in rows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      final rr = outward ? rect.inflate(inset) : rect.deflate(inset);
      if (rr.width <= 0 || rr.height <= 0) {
        out.warnings.add('ابزارهای این بخش جا نمی‌شوند؛ فاصله‌ها را کم کنید.');
        break;
      }
      if (row.code.trim().isNotEmpty) {
        final top = openSide != 'top', bottom = openSide != 'bottom', left = openSide != 'left', right = openSide != 'right';
        void seg(Offset a, Offset b, bool mA, bool mB) => out.bands.add(Band(
            kind: row.kind, code: row.code, a: a, b: b, thickness: h, tag: row.id,
            reversed: row.reversed, mirroredH: row.mirroredH, miterStart: mA, miterEnd: mB));
        if (top) seg(rr.topLeft, rr.topRight, left, right);
        if (right) seg(rr.topRight, rr.bottomRight, top, bottom);
        if (bottom) seg(rr.bottomRight, rr.bottomLeft, right, left);
        if (left) seg(rr.bottomLeft, rr.topLeft, bottom, top);
      }
      inset += h;
    }
    return inset;
  }

  void jig(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final j = d.jig;
    final r = jigRect(s);
    out.guides.add(Path()..addRect(r));
    out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, s.collarWidthCm, s.collarLengthCm + SizeRules.jigTopMarginCm));

    // ابزارهای کنار زیح: حلقهٔ بیرونی دور کل جیگ، باز در بالا (کنار یقه)
    final edgeInset = ringRows(out, j.edgeRows, r, 'top');

    // تویی به دو نیمهٔ متقارن (چپ و راست) تقسیم می‌شود و یک نوار عمودی («ابزار وسط زیح»)
    // دقیقاً روی خط وسط بین آن‌ها قرار می‌گیرد (مطابق طرح مرجع).
    final cx = s.bodyWidthCm / 2;
    final tahiTop = r.top + j.tahiTopCm;
    final tahiBottom = r.bottom - j.tahiBottomGapMm / 10 - edgeInset;
    if (tahiBottom <= tahiTop) {
      out.warnings.add('برای تویی جای کافی در جیگ نیست؛ تعداد ابزار کنار زیح یا فاصله‌ها را کم کنید.');
      return;
    }
    final centerW = j.centerCode.trim().isEmpty ? 0.6 : _m(AssetKind.tools, j.centerCode, 0.6).widthCm;
    final halfOuter = s.collarWidthCm / 2; // نیم‌عرض کل تویی (هر دو نیمه با نوار وسط)
    final tahiHalfW = halfOuter - centerW / 2;
    if (tahiHalfW <= 0) {
      out.warnings.add('عرض یقه برای دو نیمهٔ تویی کافی نیست.');
      return;
    }
    final leftHalf = Rect.fromLTRB(cx - halfOuter, tahiTop, cx - centerW / 2, tahiBottom);
    final rightHalf = Rect.fromLTRB(cx + centerW / 2, tahiTop, cx + halfOuter, tahiBottom);
    for (final half in [(leftHalf, 'right', 'tahiL'), (rightHalf, 'left', 'tahiR')]) {
      final rect = half.$1;
      if (j.tahiCode.trim().isNotEmpty) {
        out.fills.add(Fill(kind: AssetKind.tappe, code: j.tahiCode, rect: rect, tag: half.$3));
      } else {
        out.guides.add(Path()..addRect(rect));
      }
      // ابزارهای کنار تویی: دور هر نیمه (بالا، بیرون، پایین)، باز در سمت داخلی (وسط)
      final outset = ringRows(out, j.tahiSideRows, rect, half.$2, outward: true);
      // ادامهٔ ضلع بیرونی به بالا، کنار یقه، تا بالای جیگ (مطابق تصویر مرجع: «کنار بالا»)
      _extendOuterSideUp(out, j.tahiSideRows, rect, half.$2, outset);
    }
    // نوار وسط زیح: از بالای تویی تا پایین آن، دقیقاً روی خط وسط
    if (j.centerCode.trim().isNotEmpty) {
      out.bands.add(Band(
          kind: AssetKind.tools, code: j.centerCode,
          a: Offset(cx, tahiTop), b: Offset(cx, tahiBottom), thickness: centerW, tag: 'jigCenter'));
    }
  }

  /// ادامهٔ ضلع بیرونیِ حلقهٔ کنار تویی به سمت بالا (کنار یقه)، با همان کدها،
  /// میتر شده در پایین (جایی که به حلقه می‌رسد) و باز در بالا.
  void _extendOuterSideUp(CanvasLayout out, List<DecorationRow> rows, Rect rect, String openSide, double ringThickness) {
    final outerIsLeft = openSide == 'right'; // نیمهٔ چپ: ضلع بیرونی = چپ. نیمهٔ راست: ضلع بیرونی = راست.
    final x0 = outerIsLeft ? rect.left : rect.right;
    final top = rect.top - 2; // کمی بالاتر از بالای حلقه شروع می‌شود تا با میتر آن یکی شود
    final upperStop = 0.5; // تا نزدیک لبهٔ بالای بوم
    var inset = 0.0;
    for (final row in rows) {
      if (!row.enabled || row.code.trim().isEmpty) {
        if (row.enabled) inset += row.gapMm / 10 + rowHeight(row);
        continue;
      }
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      final x = outerIsLeft ? x0 + inset : x0 - inset;
      out.bands.add(Band(
          kind: row.kind, code: row.code, a: Offset(x, top), b: Offset(x, upperStop), thickness: h,
          tag: '${row.id}-up', reversed: row.reversed, mirroredH: row.mirroredH, miterEnd: true));
      inset += h;
    }
  }

  // ------------------------------------------------------------------ پندول

  /// پندول: ابزارهای اول یک مربع (با گوشه‌های ۴۵ درجه) تشکیل می‌دهند؛
  /// مثلث جدا از این مربع، روی لبهٔ بالای آن می‌نشیند (یک شکل مستقل، نه ادامهٔ همان حلقه).
  void pendol(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final p = d.pendol;
    if (!p.enabled || s.pocketWidthCm <= 0 || s.pocketLengthCm <= 0) return;
    final cx = s.bodyWidthCm / 2;
    final bottom = s.bodyLengthCm - p.floorCm;
    final triH = p.triangleHeightCm.clamp(0, s.pocketLengthCm).toDouble();
    final squareH = s.pocketLengthCm - triH;
    final square = Rect.fromLTWH(cx - s.pocketWidthCm / 2, bottom - squareH, s.pocketWidthCm, squareH);
    out.guides.add(Path()..addRect(square));

    // حلقهٔ مربع: باز در بالا (جایی که مثلث روی آن می‌نشیند)
    final squareInset = ringRows(out, p.rows, square, 'top');
    final innerSquare = square.deflate(squareInset);

    // مثلث: یک شکل جدا، درست روی لبهٔ بالای مربع (قاعدهٔ مثلث = کل عرض جیب، نه مربعِ تورفته)
    final apex = Offset(cx, square.top - triH);
    final triangle = Path()
      ..moveTo(square.topLeft.dx, square.topLeft.dy)
      ..lineTo(square.topRight.dx, square.topRight.dy)
      ..lineTo(apex.dx, apex.dy)
      ..close();
    out.guides.add(triangle);
    if (p.triangleCode.trim().isNotEmpty) {
      // به شکل یک سه‌گوش رنگ/الگو پر می‌شود (یک قطعهٔ یکتا، نه ردیف ابزار)
      out.fills.add(Fill(kind: AssetKind.tappe, code: p.triangleCode, rect: square.topLeft & Size(square.width, triH), tag: 'pendolTriangle'));
    }

    // گروه کودوک: روی مرز مربع و مثلث (زیر قاعدهٔ مثلث)، داخل مربع
    if (p.kodokCode.trim().isNotEmpty && p.kodokCount > 0) {
      final m = _m(AssetKind.tools, p.kodokCode);
      var y = square.top + 0.2;
      for (var k = 0; k < p.kodokCount; k++) {
        if (y + m.heightCm > innerSquare.bottom) break;
        out.sprites.add(Sprite(
            kind: AssetKind.tools, code: p.kodokCode,
            rect: Rect.fromLTWH(cx - m.widthCm / 2, y, m.widthCm, m.heightCm), tag: 'kodok'));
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
    // ابزارهای کنار یقهٔ پشت: دور کادر یقه، باز در بالا (لبهٔ پارچه)
    final collarBox = Rect.fromLTWH(s.bodyWidthCm / 2 - s.collarWidthCm / 2, 0, s.collarWidthCm, d.backCollarDepthCm);
    ringRows(out, d.backCollarRows, collarBox, 'top', outward: true);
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
      r.addAll(s.vol.rows.map((e) => (e.kind, e.code)));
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
    r.add((AssetKind.tappe, d.pendol.triangleCode));
    rows(d.backCollarRows);
    r.add((d.backJanTak.kind, d.backJanTak.code));
    r.addAll(d.backVol.rows.map((e) => (e.kind, e.code)));
    r.add((AssetKind.tappe, d.tappe.code));
    return r;
  }
}
