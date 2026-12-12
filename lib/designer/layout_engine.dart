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
    this.mirroredH = false,
    this.farStartCut = 0,
    this.farEndCut = 0,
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

  /// بریدگی گوشه: لبهٔ دورِ نوار (سمت چپِ مسیر) از ابتدا/انتها به اندازهٔ این مقدار کوتاه می‌شود
  /// (مقدار منفی = بلندتر). برای گوشهٔ ۹۰ درجه برابر ضخامت = بریدگی ۴۵ درجه مثل قاب عکس.
  final double farStartCut;
  final double farEndCut;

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

/// ناحیهٔ غیرمستطیلی که با تصویر پر می‌شود
class FillPath {
  FillPath({required this.kind, required this.code, required this.path, this.tag = ''});
  final AssetKind kind;
  final String code;
  final Path path;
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
  final List<FillPath> fillPaths = [];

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

  /// حلقهٔ ابزار دور یک چندضلعی (راس‌ها ساعت‌گرد یا پادساعت‌گرد؛ فرقی ندارد).
  /// هر ردیف بین فاصلهٔ s و s+ضخامت از لبهٔ چندضلعی قرار می‌گیرد (داخل یا بیرون). گوشه‌ها با زاویهٔ
  /// واقعی بریده می‌شوند (۴۵ درجه برای ۹۰ درجه؛ برای سقف پندول زاویهٔ مناسب).
  /// [openEdges] شمارهٔ ضلع‌هایی که کشیده نمی‌شوند؛ گوشهٔ کنار آن‌ها بریده نمی‌شود.
  /// خروجی: مجموع ضخامت و فاصله‌ها.
  double ringPolygon(CanvasLayout out, List<DecorationRow> rows, List<Offset> poly,
      {Set<int> openEdges = const {}, bool outward = false}) {
    final n = poly.length;
    var area = 0.0;
    for (var i = 0; i < n; i++) {
      final p = poly[i], q = poly[(i + 1) % n];
      area += p.dx * q.dy - q.dx * p.dy;
    }
    final o = area >= 0 ? 1.0 : -1.0;
    Offset unit(Offset v) => v / v.distance;
    final u = [for (var i = 0; i < n; i++) unit(poly[(i + 1) % n] - poly[i])];
    // کتانژانت نیم‌زاویهٔ داخلی هر راس
    final cot = <double>[];
    for (var i = 0; i < n; i++) {
      final a = u[(i + n - 1) % n], b = u[i];
      final cross = a.dx * b.dy - a.dy * b.dx;
      final dot = a.dx * b.dx + a.dy * b.dy;
      final turn = math.atan2(cross, dot) * o; // مثبت = محدب
      final alpha = math.pi - turn;
      cot.add(math.cos(alpha / 2) / math.sin(alpha / 2));
    }
    final eps = outward ? -1.0 : 1.0;
    var inset = 0.0;
    for (final row in rows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      if (row.code.trim().isNotEmpty) {
        for (var i = 0; i < n; i++) {
          if (openEdges.contains(i)) continue;
          final j = (i + 1) % n;
          final prevOpen = openEdges.contains((i + n - 1) % n);
          final nextOpen = openEdges.contains(j);
          final nIn = Offset(-u[i].dy, u[i].dx) * o; // نرمال داخلی
          final m = outward ? -nIn : nIn; // جهت رشد نوار
          final s0 = prevOpen ? 0.0 : eps * inset * cot[i];
          final s1 = nextOpen ? 0.0 : eps * inset * cot[j];
          final f0 = prevOpen ? 0.0 : eps * h * cot[i];
          final f1 = nextOpen ? 0.0 : eps * h * cot[j];
          final near0 = poly[i] + m * inset + u[i] * s0;
          final near1 = poly[j] + m * inset - u[i] * s1;
          // مسیر باید طوری باشد که چپِ حرکت = جهت رشد نوار: چپ = (wy, -wx)
          final w = Offset(-m.dy, m.dx);
          final forward = (w - u[i]).distance < 1e-6;
          out.bands.add(Band(
            kind: row.kind,
            code: row.code,
            a: forward ? near0 : near1,
            b: forward ? near1 : near0,
            thickness: h,
            tag: row.id,
            reversed: row.reversed,
            mirroredH: row.mirroredH,
            farStartCut: forward ? f0 : f1,
            farEndCut: forward ? f1 : f0,
          ));
        }
      }
      inset += h;
    }
    return inset;
  }

  static const _sideIndex = {'top': 0, 'right': 1, 'bottom': 2, 'left': 3};

  /// حلقه دور مستطیل، باز در یک ضلع
  double ringRows(CanvasLayout out, List<DecorationRow> rows, Rect rect, String openSide, {bool outward = false}) {
    final poly = [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft];
    return ringPolygon(out, rows, poly, openEdges: {if (_sideIndex[openSide] != null) _sideIndex[openSide]!}, outward: outward);
  }

  void jig(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final j = d.jig;
    final r = jigRect(s);
    final cx = s.bodyWidthCm / 2;
    final notchDepth = s.collarLengthCm + SizeRules.jigTopMarginCm;
    final notch = Rect.fromLTWH(cx - s.collarWidthCm / 2, 0, s.collarWidthCm, notchDepth);
    out.guides.add(Path()..addRect(r));
    out.cutouts.add(collarPath(cx, 0, s.collarWidthCm, notchDepth));

    // قاب بیرونی زیح: دور کل جیگ و دور دهانهٔ یقه (U شکل) با گوشه‌های ۴۵ درجه
    final outline = <Offset>[
      r.topLeft,
      Offset(notch.left, r.top),
      Offset(notch.left, notch.bottom),
      Offset(notch.right, notch.bottom),
      Offset(notch.right, r.top),
      r.topRight,
      r.bottomRight,
      r.bottomLeft,
    ];
    final edgeInset = ringPolygon(out, j.edgeRows, outline);

    // تویی: دو نیمهٔ متقارن و نوار وسط روی خط وسط
    final tahiTop = math.max(r.top + j.tahiTopCm, notch.bottom + edgeInset);
    final tahiBottom = r.bottom - j.tahiBottomGapMm / 10 - edgeInset;
    if (tahiBottom <= tahiTop) {
      out.warnings.add('برای تویی جای کافی در جیگ نیست؛ تعداد ابزار کنار زیح یا فاصله‌ها را کم کنید.');
      return;
    }
    final centerW = j.centerCode.trim().isEmpty ? 0.6 : _m(AssetKind.tools, j.centerCode, 0.6).widthCm;
    final halfOuter = s.collarWidthCm / 2;
    if (halfOuter - centerW / 2 <= 0) {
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
      // ابزارهای کنار تویی: بالا، بیرون و پایین هر نیمه؛ باز در سمت وسط
      ringRows(out, j.tahiSideRows, rect, half.$2, outward: true);
    }
    if (j.centerCode.trim().isNotEmpty) {
      out.bands.add(Band(
          kind: AssetKind.tools, code: j.centerCode,
          a: Offset(cx, tahiTop), b: Offset(cx, tahiBottom), thickness: centerW, tag: 'jigCenter'));
    }
  }

  // ------------------------------------------------------------------ پندول

  /// پندول: یک قاب «خانه‌ای» واحد (مستطیل + سقف مثلثی). ابزارها دور کل این قاب می‌چرخند و
  /// در گوشه‌ها (از جمله گوشهٔ سقف) با زاویهٔ واقعی بریده می‌شوند. ضلع پایین باز است.
  /// داخل قاب، کودوک‌ها زیر هم چیده می‌شوند.
  void pendol(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final p = d.pendol;
    if (!p.enabled || s.pocketWidthCm <= 0 || s.pocketLengthCm <= 0) return;
    final cx = s.bodyWidthCm / 2;
    final bottom = s.bodyLengthCm - p.floorCm;
    final triH = p.triangleHeightCm.clamp(0, s.pocketLengthCm - 1).toDouble();
    final eaveY = bottom - (s.pocketLengthCm - triH);
    final halfW = s.pocketWidthCm / 2;
    final poly = <Offset>[
      Offset(cx - halfW, bottom),
      Offset(cx - halfW, eaveY),
      Offset(cx, eaveY - triH),
      Offset(cx + halfW, eaveY),
      Offset(cx + halfW, bottom),
    ];
    out.guides.add(Path()..addPolygon(poly, true));
    final inset = ringPolygon(out, p.rows, poly, openEdges: {4});

    // فضای داخلی: کودوک‌ها وسط قاب، از لبهٔ پایین مثلثِ داخلی به پایین
    if (p.kodokCode.trim().isNotEmpty && p.kodokCount > 0) {
      final m = _m(AssetKind.tools, p.kodokCode);
      final innerBottom = bottom;
      var y = eaveY + 0.2;
      for (var k = 0; k < p.kodokCount; k++) {
        if (y + m.heightCm > innerBottom) break;
        out.sprites.add(Sprite(
            kind: AssetKind.tools, code: p.kodokCode,
            rect: Rect.fromLTWH(cx - m.widthCm / 2, y, m.widthCm, m.heightCm), tag: 'kodok'));
        y += m.heightCm + p.kodokGapMm / 10;
      }
    }
    if (p.triangleCode.trim().isNotEmpty) {
      // الگوی داخل سقف (اختیاری): پر کردن مثلث داخلی با تصویر تپه
      final tri = Path()
        ..moveTo(cx - halfW + inset, eaveY)
        ..lineTo(cx, eaveY - triH + inset * 1.4)
        ..lineTo(cx + halfW - inset, eaveY)
        ..close();
      out.fillPaths.add(FillPath(kind: AssetKind.tappe, code: p.triangleCode, path: tri, tag: 'pendolTriangle'));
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
