// موتور چیدمان: از تنظیمات طراحی، فهرست نوارها و تصاویر قابل رسم (به سانتی‌متر) می‌سازد.
// منطق‌ها مطابق DecorationGeometry برنامهٔ قبلی (sleeveLayout، janTakLayout، pendol و ...).
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect, Path, PathOperation;

import 'asset_library.dart';
import 'design_models.dart';
import 'snap_engine.dart';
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
    this.padGapCm = 0,
    this.padStartCut = 0,
    this.padEndCut = 0,
    this.centerMode = 0,
    this.noWhite = false,
    this.anchorEnd = false,
    this.hide,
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

  /// فاصلهٔ بین این ابزار و ابزار قبلی که با زمینهٔ سفید پر می‌شود (سمت مقابل رشد نوار)
  final double padGapCm;
  final double padStartCut;
  final double padEndCut;

  /// ۱ = یک کاشی دقیقاً در مرکز افقی نوار، ۲ = وسط فاصلهٔ بین دو کاشی در مرکز نوار
  final int centerMode;

  /// بدون زمینهٔ سفید (سفیدی تصویر روی چیزهای زیر نمی‌افتد)
  final bool noWhite;

  /// کاشی‌ها از انتهای (b) نوار شروع می‌شوند؛ برای نوار قرینه تا شروع نقش هر دو طرف یکسان تغییر کند
  final bool anchorEnd;

  /// ناحیه‌ای که این نوار در آن نمایش داده نمی‌شود (مثلاً داخل جیگ در جلو بدن)
  Rect? hide;

  /// شناسهٔ لایه (برای ترتیب رسم، لایهٔ فعال و پاک‌کن)
  String layer = '';

  double get length => (b - a).distance;
  double get angle => math.atan2(b.dy - a.dy, b.dx - a.dx);
}

/// یک تصویر منفرد (جان‌تک، ول، کودوک، ابزار وسط)
class Sprite {
  Sprite({required this.kind, required this.code, required this.rect, this.tag = '', this.clip, this.angle = 0});
  final AssetKind kind;
  final String code;
  final Rect rect;
  final String tag;

  /// اگر مقدار داشته باشد، بخشی از تصویر که بیرون این کادر است مخفی (ماسک) می‌شود
  final Path? clip;

  /// چرخش تصویر حول مرکز کادر (رادیان)
  final double angle;

  String layer = '';
}

/// ناحیه‌ای که با تصویر پر می‌شود (تویی)
class Fill {
  Fill({required this.kind, required this.code, required this.rect, this.tag = ''});
  final AssetKind kind;
  final String code;
  final Rect rect;
  final String tag;
  String layer = '';
}

/// ناحیهٔ غیرمستطیلی که با تصویر پر می‌شود
class FillPath {
  FillPath({required this.kind, required this.code, required this.path, this.tag = ''});
  final AssetKind kind;
  final String code;
  final Path path;
  final String tag;
  String layer = '';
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

  // ---- لایه‌ها: آیتم‌ها به ترتیب اضافه‌شدن به لایهٔ جاری برچسب می‌خورند (بدون لایهٔ جاری: بر اساس تگ ردیف)
  /// ترتیب رسم لایه‌ها (اولین ظهور)
  final List<String> layerOrder = [];

  /// جیگ در یک لایه ادغام شود (مرحلهٔ رکب)
  bool collapseJig = false;

  /// پاک‌کن‌ها و تصویرهای PNG بوم (از طرح اضافه می‌شوند)
  List<EraseStroke> erasures = const [];
  List<PngItem> pngs = const [];

  String? _cur;
  int _nb = 0, _ns = 0, _nf = 0, _np = 0;

  void setLayer(String? name) {
    _flush();
    _cur = name == null ? null : (collapseJig && name.startsWith('jig.') ? 'jig' : name);
  }

  /// لایهٔ [l] را در ترتیب رسم پشت لایهٔ [before] می‌برد (اگر هر دو وجود داشته باشند)
  void moveLayerBefore(String l, String before) {
    final i = layerOrder.indexOf(l), j = layerOrder.indexOf(before);
    if (i < 0 || j < 0 || i < j) return;
    layerOrder
      ..removeAt(i)
      ..insert(j, l);
  }

  /// پایان ساخت: برچسب لایهٔ باقی‌مانده‌ها
  void finish() {
    _flush();
    _cur = null;
  }

  static String layerOfTag(String tag) {
    if (tag.isEmpty) return 'misc';
    final i = tag.indexOf(':');
    return i > 0 ? tag.substring(0, i) : tag;
  }

  void _reg(String l) {
    if (!layerOrder.contains(l)) layerOrder.add(l);
  }

  void _flush() {
    for (; _nb < bands.length; _nb++) {
      final b = bands[_nb];
      b.layer = _cur ?? layerOfTag(b.tag);
      _reg(b.layer);
    }
    for (; _ns < sprites.length; _ns++) {
      final b = sprites[_ns];
      b.layer = _cur ?? layerOfTag(b.tag);
      _reg(b.layer);
    }
    for (; _nf < fills.length; _nf++) {
      final b = fills[_nf];
      b.layer = _cur ?? layerOfTag(b.tag);
      _reg(b.layer);
    }
    for (; _np < fillPaths.length; _np++) {
      final b = fillPaths[_np];
      b.layer = _cur ?? layerOfTag(b.tag);
      _reg(b.layer);
    }
  }
}

/// لایهٔ بالاترین آیتمی که نقطهٔ [p] روی آن افتاده (مثل [tagAt] ولی لایه را برمی‌گرداند)
String? layerAt(CanvasLayout l, Offset p) {
  final hit = _hitAt(l, p);
  return hit?.$2;
}

/// تشخیص این‌که نقطهٔ [p] (سانتی‌متر روی بوم) روی کدام ردیف/تصویر افتاده است؛ تگ بالاترین را برمی‌گرداند
String? tagAt(CanvasLayout l, Offset p) => _hitAt(l, p)?.$1;

(String, String)? _hitAt(CanvasLayout l, Offset p) {
  for (final s in l.sprites.reversed) {
    if (s.tag.isNotEmpty && s.rect.contains(p)) return (s.tag, s.layer);
  }
  for (final b in l.bands.reversed) {
    if (b.tag.isEmpty || b.length <= 0 || b.thickness <= 0) continue;
    final d = p - b.a;
    final c = math.cos(b.angle), sn = math.sin(b.angle);
    final lx = d.dx * c + d.dy * sn;
    final ly = -d.dx * sn + d.dy * c;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(b.length, 0)
      ..lineTo(b.length - b.farEndCut, -b.thickness)
      ..lineTo(b.farStartCut, -b.thickness)
      ..close();
    if (path.contains(Offset(lx, ly))) return (b.tag, b.layer);
  }
  for (final f in l.fills.reversed) {
    if (f.tag.isNotEmpty && f.rect.contains(p)) return (f.tag, f.layer);
  }
  for (final f in l.fillPaths.reversed) {
    if (f.tag.isNotEmpty && f.path.contains(p)) return (f.tag, f.layer);
  }
  return null;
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
          centerMode: r.isCap ? r.centerMode : 0,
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
    out.finish();
    return out;
  }

  // ------------------------------------------------------------------ دامن و رکب

  /// خروجی: y بالای دامن
  double trim(CanvasLayout out, BodyTrim t, {required double width, required double height, required double rekabInnerHalf, required double rekabTop, Rect? hideRect, Rect? rekabHide}) {
    final firstBand = out.bands.length;
    out.setLayer('daman');
    final damanTop = stackRows(out, t.daman, left: 0, right: width, bottom: height, extraFirstGapMm: t.damanFloorMm - _firstGap(t.daman));
    for (var i = firstBand; i < out.bands.length; i++) {
      out.bands[i].hide = hideRect;
    }
    final rk = t.rekab;
    final bottom = damanTop - rk.capGapMm / 10;
    // شروع نقش با نوار کشویی جابه‌جا می‌شود؛ بخش بالاتر از لبهٔ پایین جیگ با [rekabHide] دیده نمی‌شود
    final top = rekabTop + rk.topOffsetMm / 10;
    if (rk.rows.isEmpty || bottom <= top) {
      out.setLayer(null);
      return damanTop;
    }
    out.setLayer('rekab');
    final cx = width / 2;
    // «فاصله افقی رکب» = فاصلهٔ دو نوار رکب از هم؛ هر کدام نصف آن از وسط بدن فاصله دارند
    var inner = math.max(0.0, rk.innerOffsetMm / 20);
    for (final r in rk.rows) {
      if (!r.enabled) continue;
      final h = rowHeight(r);
      inner += r.gapMm / 10;
      if (r.code.trim().isNotEmpty) {
        // چپ: حرکت رو به بالا ← نوار به سمت بیرون (چپ)
        out.bands.add(Band(
            kind: r.kind, code: r.code, a: Offset(cx - inner, bottom), b: Offset(cx - inner, top),
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10, reversed: r.reversed,
            noWhite: true, anchorEnd: true, hide: rekabHide));
        // راست (قرینه): حرکت رو به پایین ← نوار به سمت بیرون (راست)
        out.bands.add(Band(
            kind: r.kind, code: r.code, a: Offset(cx + inner, top), b: Offset(cx + inner, bottom),
            thickness: h, tag: r.id, repeatGapCm: r.repeatGapMm / 10, reversed: r.reversed,
            noWhite: true, hide: rekabHide));
      }
      inner += h;
    }
    out.setLayer(null);
    // رکب پشت دامن (و تپه‌های وسط آن) رسم می‌شود؛ زمینهٔ سفید رکب روی ابزارهای وسط نمی‌افتد
    out.moveLayerBefore('rekab', 'daman');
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
    var drawn = false;
    for (final row in rows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      final pad = drawn && row.gapMm > 0 ? row.gapMm / 10 : 0.0;
      if (row.code.trim().isNotEmpty) {
        drawn = true;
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
            padGapCm: pad,
            padStartCut: pad == 0 ? 0 : (forward ? f0 : f1) / h * pad,
            padEndCut: pad == 0 ? 0 : (forward ? f1 : f0) / h * pad,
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

  /// ابزارهای دور یک مسیر باز (چندخطی). ابزار سمت چپِ جهت حرکت قرار می‌گیرد؛ هر ردیف با
  /// فاصلهٔ خودش از ردیف قبلی. گوشه‌های میانی با زاویهٔ واقعی (۴۵ درجه برای ۹۰) بریده می‌شوند و
  /// دو سر مسیر صاف (عمود) تمام می‌شود. خروجی: مجموع ضخامت و فاصله‌ها.
  double ringPolyline(CanvasLayout out, List<DecorationRow> rows, List<Offset> pts, {bool padFirst = false}) {
    final n = pts.length - 1; // تعداد پاره‌خط
    if (n < 1) return 0;
    final u = [for (var i = 0; i < n; i++) (pts[i + 1] - pts[i]) / (pts[i + 1] - pts[i]).distance];
    // برای هر راس میانی: علامت و تانژانت نیم‌زاویهٔ چرخش
    final eps = List<double>.filled(n + 1, 0);
    final tn = List<double>.filled(n + 1, 0);
    for (var j = 1; j < n; j++) {
      final a = u[j - 1], b = u[j];
      final cross = a.dx * b.dy - a.dy * b.dx;
      final dot = a.dx * b.dx + a.dy * b.dy;
      final turn = math.atan2(cross, dot).abs();
      tn[j] = math.tan(turn / 2);
      eps[j] = cross > 0 ? -1 : 1; // چرخش به راست = ابزار سمت بیرونِ گوشه
      if (cross.abs() < 1e-9) tn[j] = 0;
    }
    var inset = 0.0;
    var drawn = padFirst; // ابزار اول گروه هم زمینهٔ سفید فاصله‌اش از ابزار قبلی را دارد
    for (final row in rows) {
      if (!row.enabled) continue;
      inset += row.gapMm / 10;
      final h = rowHeight(row);
      final pad = drawn && row.gapMm > 0 ? row.gapMm / 10 : 0.0;
      if (row.code.trim().isNotEmpty) {
        drawn = true;
        for (var i = 0; i < n; i++) {
          final m = Offset(u[i].dy, -u[i].dx); // چپِ حرکت
          final s0 = i == 0 ? 0.0 : eps[i] * inset * tn[i];
          final s1 = i == n - 1 ? 0.0 : eps[i + 1] * inset * tn[i + 1];
          final f0 = i == 0 ? 0.0 : eps[i] * h * tn[i];
          final f1 = i == n - 1 ? 0.0 : eps[i + 1] * h * tn[i + 1];
          out.bands.add(Band(
            kind: row.kind,
            code: row.code,
            a: pts[i] + m * inset + u[i] * s0,
            b: pts[i + 1] + m * inset - u[i] * s1,
            thickness: h,
            tag: row.id,
            reversed: row.reversed,
            mirroredH: row.mirroredH,
            farStartCut: f0,
            farEndCut: f1,
            padGapCm: pad,
            padStartCut: pad == 0 ? 0 : f0 / h * pad,
            padEndCut: pad == 0 ? 0 : f1 / h * pad,
          ));
        }
      }
      inset += h;
    }
    return inset;
  }

  double rowsThickness(List<DecorationRow> rows) {
    var t = 0.0;
    for (final r in rows) {
      if (r.enabled) t += r.gapMm / 10 + rowHeight(r);
    }
    return t;
  }

  /// کد تصویری که ممکن است در پوشهٔ ابزارها یا تپه‌ها باشد
  AssetKind kindOfCode(String code) =>
      metricsOf(AssetKind.tools, code) != null ? AssetKind.tools : AssetKind.tappe;

  /// جیگ (زیح) — نیمهٔ راست؛ نیمهٔ چپ قرینه است:
  ///  • تویی (آبی): نوار عمودی وسط، از ته یقه تا کف تویی
  ///  • ابزارهای کنار تویی (سبز، زرد…): از بالا کنار دهانهٔ یقه پایین می‌آیند، زیر ته یقه به سمت
  ///    تویی می‌پیچند، کنار تویی پایین می‌روند و در کف تویی به بیرون می‌روند
  ///  • ابزارهای کنار زیح (خاکستری، مشکی، صورتی…): دور جیگ از لبهٔ بیرونی به داخل، بدون محدودیت تعداد
  ///  • دل زیح (قرمز): فضای میان این‌ها با ابزار وسط (یا تپهٔ اصلی) پر می‌شود
  void jig(CanvasLayout out, GarmentDesign d) {
    final s = d.sizes;
    final j = d.jig;
    final r = jigRect(s);
    final cx = s.bodyWidthCm / 2;
    final nh = s.collarWidthCm / 2;
    final nb = s.collarLengthCm + SizeRules.jigTopMarginCm; // ته یقه
    out.guides.add(Path()..addRect(r));
    out.cutouts.add(Path()..addRect(Rect.fromLTRB(cx - nh, 0, cx + nh, nb)));

    final tahiThick = j.tahiCode.trim().isEmpty ? 0.0 : _m(kindOfCode(j.tahiCode), j.tahiCode, 3).heightCm;
    final th = tahiThick / 2;
    final tSide = rowsThickness(j.tahiSideRows);
    final nOuter = nh + tSide; // نیم‌عرض بیرونی ابزارهای کنار یقه

    // ابزارهای کنار زیح: حلقهٔ بسته دور جیگ؛ لبهٔ بالا در محل ابزارهای کنار یقه تمام می‌شود
    final outline = <Offset>[
      r.topLeft,
      Offset(cx - nOuter, r.top),
      Offset(cx - nOuter, r.top + 1),
      Offset(cx + nOuter, r.top + 1),
      Offset(cx + nOuter, r.top),
      r.topRight,
      r.bottomRight,
      r.bottomLeft,
    ];
    // ابزارهای کنار زیح (با کودوک‌های متصل به گوشهٔ ابزار مرجع، در صورت فعال بودن)
    out.setLayer('jig.edge');
    final edges = _jigEdges(out, d, outline, r, cx, nOuter);
    final te = edges.te;
    final kodokPieces = edges.pieces;

    final tahiTop = math.max(nb, r.top + j.tahiTopCm);
    final tahiBottom = r.bottom - j.tahiBottomGapMm / 10; // مبدا: ابتدای ابزار ۱ کنار زیح (لبهٔ جیگ)
    if (tahiBottom <= tahiTop + 1) {
      out.warnings.add('برای تویی جای کافی در جیگ نیست؛ تعداد ابزار کنار زیح یا فاصله‌ها را کم کنید.');
      return;
    }

    // پایین ابزارهای کنار تویی (مستقل از کف تویی) و طول خم
    final sideBottom = math.min(math.max(r.bottom - j.sideBottomGapMm / 10, nb + tSide + 1), r.bottom);
    final maxBend = math.max(1.0, (r.width / 2 - te) - th);
    final bendEnd = th + (j.sideBendCm > 0 ? math.min(math.max(j.sideBendCm, 0.5), maxBend) : maxBend);

    // تویی
    out.setLayer('jig.tahi');
    if (j.tahiCode.trim().isNotEmpty) {
      out.bands.add(Band(
          kind: kindOfCode(j.tahiCode), code: j.tahiCode,
          a: Offset(cx - th, tahiTop), b: Offset(cx - th, tahiBottom), thickness: tahiThick, tag: 'tahi'));
    }

    for (final side in [1.0, -1.0]) {
      double X(double dx) => cx + side * dx;
      // مسیر راست؛ برای چپ آینه و معکوس تا ابزار سمت چپ حرکت بماند
      var pts = <Offset>[
        Offset(X(nh), r.top),
        Offset(X(nh), nb),
        Offset(X(th), nb),
        Offset(X(th), sideBottom),
        Offset(X(bendEnd), sideBottom),
      ];
      if (side < 0) pts = pts.reversed.toList();
      out.setLayer('jig.tahiSide');
      ringPolyline(out, j.tahiSideRows, pts);

      // دل زیح: تپهٔ اصلی (وسط، فقط فاصلهٔ عمودی) و تپهٔ دوم (متحرک افقی/عمودی)
      final xi = side > 0 ? r.right - te : r.left + te;
      final x0 = X(th + tSide);
      // کل فضای وسط (دل زیح): از لبهٔ داخلی ابزارهای کنار زیح و کنار تویی/یقه، شامل بخش بالا کنار یقه
      final top0 = r.top + te;
      final botEdge = r.bottom - te; // لبهٔ داخلی ابزارهای کنار زیح: تپه‌ها هرگز از آن عبور نمی‌کنند
      final bot0 = math.min(sideBottom - tSide, botEdge);
      // اگر خم کوتاه‌تر از ابزارهای کنار زیح باشد، فضای کنار انتهای خم تا حلقهٔ بیرونی هم جزو دل زیح است
      final xb = X(bendEnd);
      final poly = Path()
        ..moveTo(X(nOuter), top0)
        ..lineTo(xi, top0)
        ..lineTo(xi, math.max(botEdge, bot0))
        ..lineTo(xb, math.max(botEdge, bot0))
        ..lineTo(xb, bot0)
        ..lineTo(x0, bot0)
        ..lineTo(x0, nb + tSide)
        ..lineTo(X(nOuter), nb + tSide)
        ..close();
      // کودوک: مسیر ابزارهای داخلی دور مربع‌ها می‌چرخد؛ پیش از ماسک ساخته می‌شود
      final kodokRects = <Rect>[];
      for (final kp in kodokPieces) {
        final b = kp.bounds;
        kodokRects.add(side > 0 ? b : Rect.fromLTRB(2 * cx - b.right, b.top, 2 * cx - b.left, b.bottom));
      }
      // تپه‌ها هرگز روی هیچ ابزاری (شکل واقعی نوارها و زمینهٔ سفید فاصله‌ها) نمی‌افتند
      // قاب تپه‌ها لبهٔ داخلی آخرین ابزار کنار زیح است؛ با کودوک، مسیر آن ابزار عوض می‌شود و ماسک هم همان را دنبال می‌کند
      var mask = poly;
      final inner = edges.inner;
      if (inner != null && inner.length >= 2) {
        Offset sx(Offset o) => side > 0 ? o : Offset(2 * cx - o.dx, o.dy);
        final fr = Path()..moveTo(sx(inner.first).dx, sx(inner.first).dy);
        for (final o in inner.skip(1)) {
          fr.lineTo(sx(o).dx, sx(o).dy);
        }
        fr
          ..lineTo(cx, inner.last.dy)
          ..lineTo(cx, inner.first.dy)
          ..close();
        mask = Path.combine(PathOperation.intersect, mask, fr);
      }
      for (final b in out.bands) {
        mask = Path.combine(PathOperation.difference, mask, _bandShape(b));
      }
      for (final k in kodokRects) {
        mask = Path.combine(PathOperation.difference, mask, Path()..addRect(k));
      }
      final region = Rect.fromLTRB(math.min(x0, xi), top0, math.max(x0, xi), bot0);
      if (region.width > 0 && region.height > 0) {
        final lowerCx = (x0 + xi) / 2; // محور تپه‌ها: وسط عرض بخش پایینی
        // ردیف وسط (تپهٔ اصلی) روی مبدا قفل است؛ دو ردیف تپهٔ دوم در هر طرف:
        //  ردیف ±۱ بین تپه‌های مرکزی (نیم‌گام جابه‌جا)، ردیف ±۲ هم‌تراز ردیف مرکزی.
        // همه عمودی با یک فاصله تکرار می‌شوند و بیرون کادر وسط زیح مخفی می‌شوند.
        final code1 = j.centerCode.trim().isNotEmpty ? j.centerCode : d.tappe.code;
        final code2 = j.tappe2Code.trim().isNotEmpty ? j.tappe2Code : code1;
        final gap = j.tappe1GapMm / 10;
        final cx0 = lowerCx;
        final dx = j.tappe2OffsetXMm.abs() / 10;
        // مرکز عمودی گل وسط: وسطِ فضای آزاد بین نزدیک‌ترین ابزارهای بالا و پایین آن (کنار تویی/کنار زیح/کودوک)،
        // نه وسط کل کادر. فضای آزاد روی عرض خود گل سنجیده می‌شود.
        var offY = 0.0;
        // نمونه‌ها داخل کادر می‌مانند (گل ممکن است به عرض کل کادر باشد و نمونهٔ لبه‌ای روی ابزار کناری بیفتد)
        final fw = math.min(_m(kindOfCode(code1), code1).widthCm / 2, region.width / 2) * 0.85;
        final span = _freeSpan(mask, [cx0 - fw, cx0 - fw / 2, cx0, cx0 + fw / 2, cx0 + fw], region.center.dy, region.top, region.bottom) ??
            _freeSpan(mask, [cx0], region.center.dy, region.top, region.bottom);
        if (span != null) offY = (span.$1 + span.$2) / 2 - region.center.dy;
        out.setLayer('jig.zih');
        _tileRow(out, code1, region, mask, cx0, gap, false, offY, 'jigTappe1');
        for (final dir in [-1.0, 1.0]) {
          _tileRow(out, code2, region, mask, cx0 + dir * dx, gap, true, offY, 'jigTappe2');
          _tileRow(out, code2, region, mask, cx0 + dir * 2 * dx, gap, false, offY, 'jigTappe2');
        }
      }
    }
  }
  /// ابزارهای کنار زیح همراه با کودوک‌ها (سیستم اتصال رابطه‌محور).
  /// ابزارهای تا ابزار مرجع حلقهٔ معمولی‌اند؛ هر کودوک روی گوشهٔ هندسی انتخاب‌شدهٔ ابزار مرجع می‌نشیند و
  /// [kodokWrapCount] ابزار بعدی با موتور اتصال دو ضلع آزاد آن را دنبال می‌کنند (خم خودکار، بدون فاصله) و به
  /// مسیر اصلی (ابزار قرینه) برمی‌گردند. ابزارهای باقی‌مانده لایه‌های هم‌مرکز داخل کودوک‌اند.
  ({double te, List<KodokPiece> pieces, bool lowerOn, List<Offset>? inner}) _jigEdges(
      CanvasLayout out, GarmentDesign d, List<Offset> outline, Rect r, double cx, double nOuter) {
    final j = d.jig;
    final rows = [for (final e in j.edgeRows) if (e.enabled) e];
    List<KodokPiece> none() => const <KodokPiece>[];
    if (!(j.kodokEnabled && (j.kodokLower || j.kodokUpper)) || rows.length < 2) {
      return (te: ringPolygon(out, j.edgeRows, outline, openEdges: {1, 2, 3}), pieces: none(), lowerOn: false, inner: null);
    }
    final te = rowsThickness(rows);
    final ins = SnapEngine.insets([for (final e in rows) e.gapMm / 10], [for (final e in rows) rowHeight(e)]);
    int refOf(String id) {
      final i = rows.indexWhere((e) => e.id == id);
      return i < 0 ? 0 : i;
    }

    final wc = math.max(1, j.kodokWrapCount);
    final specs = <({int ref, ToolCorner corner, double size, bool lower})>[];
    final code = j.kodokCode.trim();
    final pm = code.isEmpty ? null : _m(kindOfCode(code), code, 3);
    void add(bool on, String refId, String cornerId, double mm, bool lower) {
      if (!on) return;
      specs.add((
        ref: refOf(refId),
        corner: ToolCorner.fromId(cornerId, lower ? ToolCorner.brIn : ToolCorner.trIn),
        size: mm / 10,
        lower: lower
      ));
    }

    add(j.kodokUpper, j.kodokUpperRef, j.kodokUpperCorner, j.kodokUpperMm, false);
    add(j.kodokLower, j.kodokLowerRef, j.kodokLowerCorner, j.kodokLowerMm, true);

    final p = specs.map((e) => e.ref).reduce(math.min);
    final q = math.min(specs.map((e) => e.ref).reduce(math.max) + wc, rows.length - 1);
    final baseLayers = rows.sublist(q + 1);
    final toolCode = j.kodokToolCode.trim();
    final toolH = toolCode.isEmpty ? 0.0 : _m(AssetKind.tools, toolCode, 1).heightCm;
    // لایه‌های داخل کودوک: اگر ابزار کودوک انتخاب شده باشد، حلقه‌های هم‌مرکز همان ابزار (خودکار تا پر شدن
    // فضای کودوک، با کنار گذاشتن جای تپهٔ وسط)؛ وگرنه ابزارهای باقی‌ماندهٔ کنار زیح.
    List<DecorationRow> layersFor(double size) {
      if (toolCode.isEmpty || toolH <= 0.01) return baseLayers;
      var n = j.kodokToolCount;
      if (n <= 0) {
        if (j.kodokAuto && pm != null) {
          n = 1;
        } else {
          final free = pm == null ? size / 2 : (size - math.max(pm.widthCm, pm.heightCm)) / 2;
          n = math.max(0, (free / toolH + 1e-9).floor());
        }
      }
      n = math.min(n, (size / 2 / toolH + 1e-9).floor());
      return [for (var i = 0; i < n; i++) DecorationRow(code: toolCode, gapMm: 0)];
    }

    final pieces = <KodokPiece>[];
    final pieceLayers = <List<DecorationRow>>[];
    final pieceSpec = <int>[];
    final pieceGap = <double>[];
    for (var i = 0; i < specs.length; i++) {
      final sp = specs[i];
      var size = sp.size;
      if (j.kodokAuto && pm != null) size = math.max(pm.widthCm, pm.heightCm) + 2 * rowsThickness(layersFor(size));
      if (size <= 0.2) continue;
      // کودوک مثل ابزار بعدی از ابزار مرجع فاصله می‌گیرد: همان فاصله‌ای که برای ابزار بعد از مرجع تنظیم شده
      final g = !sp.corner.outer && sp.ref + 1 < rows.length ? math.max(0.0, rows[sp.ref + 1].gapMm / 10) : 0.0;
      final k = SnapEngine.pieceAt(r, ToolInset(ins[sp.ref].outer, ins[sp.ref].inner + g), sp.corner, size);
      if (!SnapEngine.fits(k, r)) {
        out.warnings.add('اندازهٔ کودوک با فضای باقی‌ماندهٔ زیح سازگار نیست؛ اندازهٔ کودوک یا تعداد ابزارها را کم کنید.');
        continue;
      }
      pieces.add(k);
      pieceGap.add(g);
      pieceSpec.add(i);
      pieceLayers.add(layersFor(size));
    }
    if (pieces.isEmpty) {
      return (te: ringPolygon(out, j.edgeRows, outline, openEdges: {1, 2, 3}), pieces: none(), lowerOn: false, inner: null);
    }

    Offset mir(Offset o) => Offset(2 * cx - o.dx, o.dy);

    // ابزار مرجعِ کودوک پایین (که کودوک روی گوشهٔ داخلی‌اش نشسته): از ابزار قبلی حلقه‌ای دور جیگ است ولی
    // مسیرش دور کودوک «بسته» می‌شود: پس از خم پایین-راست تا گوشهٔ پایین-چپ کودوک می‌رود و همان‌جا قطع می‌شود،
    // از آنجا ضلع چپ کودوک را بالا می‌رود، در انتهای ضلع چپ ۹۰ درجه به راست می‌پیچد و تا انتهای ضلع بالا
    // می‌رود و تمام می‌شود. مسیر از همان ابزار ساخته می‌شود (نه خط جدا) و با اندازهٔ کودوک دوباره محاسبه می‌شود.
    // ابزار مرجع کودوک پایین (گوشهٔ داخلی پایین-راست) و کودوک بالا (گوشهٔ داخلی بالا-راست) هر دو این حلقه را دارند؛
    // کودوک بالا قرینهٔ عمودیِ همان مدل است.
    final onRef = [for (var m = 0; m < pieces.length; m++) if (specs[pieceSpec[m]].ref == p) m];
    var detourL = -1, detourU = -1;
    var detourOk = rows[p].code.trim().isNotEmpty && onRef.isNotEmpty;
    for (final m in onRef) {
      final sp = specs[pieceSpec[m]];
      if (sp.lower && sp.corner == ToolCorner.brIn) {
        detourL = m;
      } else if (!sp.lower && sp.corner == ToolCorner.trIn) {
        detourU = m;
      } else {
        detourOk = false;
      }
    }
    if (!detourOk) {
      detourL = -1;
      detourU = -1;
    }
    final detours = {if (detourL >= 0) detourL, if (detourU >= 0) detourU};
    final loopT = rowHeight(rows[p]);

    // ابزارهای تا ابزار مرجع: حلقهٔ معمولی
    ringPolygon(out, rows.sublist(0, detours.isNotEmpty ? p : p + 1), outline, openEdges: {1, 2, 3});
    // مربعی که ابزار مرجع دورش می‌پیچد: کودوک با فاصلهٔ g از هر چهار ضلع (از گوشهٔ بدون فاصله، اندازه + ۲g)
    KodokPiece loopOf(int m) {
      final k = pieces[m];
      final g = pieceGap[m];
      return KodokPiece(anchor: k.anchor - k.u * g - k.v * g, u: k.u, v: k.v, size: k.size + 2 * g);
    }

    if (detours.isNotEmpty) {
      final inner = ins[p].inner;
      final path = <Offset>[];
      if (detourU >= 0) {
        final q0 = loopOf(detourU);
        path.addAll([q0.corner(3), q0.corner(2), q0.corner(1), q0.corner(0)]);
      } else {
        path.addAll([Offset(cx + nOuter, r.top + inner), Offset(r.right - inner, r.top + inner)]);
      }
      if (detourL >= 0) {
        final q1 = loopOf(detourL);
        path.addAll([q1.corner(0), q1.corner(1), q1.corner(2), q1.corner(3)]);
      } else {
        path.addAll([Offset(r.right - inner, r.bottom - inner), Offset(cx, r.bottom - inner)]);
      }
      // مسیر روی لبهٔ داخلی ابزار است و ابزار سمت چپِ حرکت (بیرونِ کودوک) قرار می‌گیرد؛ فاصلهٔ ردیف صفر می‌شود
      final loopRow = rows[p].clone(keepId: true)..gapMm = 0;
      ringPolyline(out, [loopRow], path, padFirst: true);
      ringPolyline(out, [loopRow], [for (final o in path.reversed) mir(o)], padFirst: true);
    }

    double anchorInset(int specIdx) {
      final sp = specs[specIdx];
      return sp.corner.outer ? ins[sp.ref].outer : ins[sp.ref].inner;
    }
    // گروه‌بندی ردیف‌های متوالی که کودوک‌های یکسانی را دور می‌زنند
    var a = p + 1;
    while (a <= q) {
      List<int> activeFor(int i) => [
            for (var m = 0; m < pieces.length; m++)
              if (specs[pieceSpec[m]].ref < i) m
          ];
      final act = activeFor(a);
      var b = a;
      while (b + 1 <= q && activeFor(b + 1).join(',') == act.join(',')) {
        b++;
      }
      final dBefore = rowsThickness(rows.sublist(0, a));
      final base = <Offset>[
        Offset(cx, r.bottom - dBefore),
        Offset(r.right - dBefore, r.bottom - dBefore),
        Offset(r.right - dBefore, r.top + dBefore),
        Offset(cx + nOuter, r.top + dBefore),
      ];
      final grown = [
        for (final m in act)
          KodokPiece(
              // از گوشهٔ بدون فاصله؛ اندازه شامل فاصلهٔ کودوک و (برای ابزار مرجع حلقه‌دار) فاصله و ضخامت حلقه است
              anchor: pieces[m].anchor - pieces[m].u * pieceGap[m] - pieces[m].v * pieceGap[m],
              u: pieces[m].u,
              v: pieces[m].v,
              size: math.max(
                  0.05,
                  pieces[m].size +
                      pieceGap[m] +
                      dBefore -
                      anchorInset(pieceSpec[m]) +
                      (detours.contains(m) ? pieceGap[m] + loopT : 0)))
      ];
      final path = SnapEngine.wrapAll(base, grown);
      final slice = rows.sublist(a, b + 1);
      ringPolyline(out, slice, path, padFirst: true);
      ringPolyline(out, slice, [for (final o in path.reversed) mir(o)], padFirst: true);
      a = b + 1;
    }

    // لایه‌های داخل کودوک و تپهٔ وسط (با اندازهٔ طبیعی خودش، بدون تغییر مقیاس)
    for (var pi = 0; pi < pieces.length; pi++) {
      final k = pieces[pi];
      final layers = pieceLayers[pi];
      final lt = rowsThickness(layers);
      for (final side in [1.0, -1.0]) {
        final cs = side > 0 ? k.corners : [for (final c in k.corners) mir(c)];
        if (layers.isNotEmpty) ringPolygon(out, layers, cs);
        final br = Rect.fromPoints(cs[0], cs[2]);
        final inside = br.deflate(lt);
        if (pm != null && inside.width > 0.05 && inside.height > 0.05) {
          out.sprites.add(Sprite(
            kind: kindOfCode(code),
            code: code,
            rect: Rect.fromCenter(center: inside.center, width: pm.widthCm, height: pm.heightCm),
            tag: 'jigKodok',
            clip: Path()..addRect(inside),
            angle: j.kodokRotated45 ? math.pi / 4 : 0,
          ));
        }
      }
    }
    // لبهٔ داخلی آخرین ابزار کنار زیح (نیمهٔ راست) با همان مسیر دور کودوک‌ها؛ قاب ماسک تپه‌های وسط زیح
    final innerBase = <Offset>[
      Offset(cx + nOuter, r.top + te),
      Offset(r.right - te, r.top + te),
      Offset(r.right - te, r.bottom - te),
      Offset(cx, r.bottom - te),
    ];
    final innerGrown = [
      for (var m = 0; m < pieces.length; m++)
        KodokPiece(
            anchor: pieces[m].anchor - pieces[m].u * pieceGap[m] - pieces[m].v * pieceGap[m],
            u: pieces[m].u,
            v: pieces[m].v,
            size: math.max(
                0.05,
                pieces[m].size +
                    pieceGap[m] +
                    te -
                    anchorInset(pieceSpec[m]) +
                    (detours.contains(m) ? pieceGap[m] + loopT : 0)))
    ];
    final inner = SnapEngine.wrapAll(innerBase, innerGrown);
    return (te: te, pieces: pieces, lowerOn: specs.any((e) => e.lower), inner: inner);
  }

  /// شکل واقعی یک نوار (ذوزنقهٔ گوشه‌دار + زمینهٔ سفید فاصله) در مختصات بوم
  Path _bandShape(Band b) {
    final c = math.cos(b.angle), sn = math.sin(b.angle);
    Offset w(double x, double y) => Offset(b.a.dx + x * c - y * sn, b.a.dy + x * sn + y * c);
    final len = b.length, t = b.thickness;
    final path = Path();
    void poly(List<Offset> pts) {
      path.moveTo(pts.first.dx, pts.first.dy);
      for (final p in pts.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
    }
    poly([w(0, 0), w(len, 0), w(len - b.farEndCut, -t), w(b.farStartCut, -t)]);
    if (b.padGapCm > 0) {
      poly([w(-b.padStartCut, b.padGapCm), w(len + b.padEndCut, b.padGapCm), w(len, 0), w(0, 0)]);
    }
    return path;
  }

  /// بازهٔ عمودی آزاد (داخل [mask]) که نقطهٔ [y0] یا نزدیک‌ترین نقطهٔ آزاد به آن را در همهٔ [xs] دربر دارد؛
  /// مرز بالا و پایین = برخورد به نزدیک‌ترین ابزار. اگر نقطهٔ آزادی نبود null.
  (double, double)? _freeSpan(Path mask, List<double> xs, double y0, double lo, double hi) {
    bool free(double y) => xs.every((x) => mask.contains(Offset(x, y)));
    const step = 0.1;
    double? seed;
    for (var d = 0.0; d <= hi - lo + step; d += step) {
      if (y0 + d <= hi && free(y0 + d)) {
        seed = y0 + d;
        break;
      }
      if (y0 - d >= lo && free(y0 - d)) {
        seed = y0 - d;
        break;
      }
    }
    if (seed == null) return null;
    double edge(double dir, double limit) {
      var y = seed!;
      while (true) {
        final n = y + dir * step;
        if ((dir > 0 && n >= limit) || (dir < 0 && n <= limit)) return limit;
        if (!free(n)) {
          var a = y, b = n;
          for (var i = 0; i < 8; i++) {
            final m = (a + b) / 2;
            if (free(m)) {
              a = m;
            } else {
              b = m;
            }
          }
          return a;
        }
        y = n;
      }
    }

    return (edge(-1, lo), edge(1, hi));
  }

  /// یک ردیف عمودی تپه با فاصلهٔ ثابت: یک تپه روی مرکز ناحیه (یا نیم‌گام جابه‌جا)، ادامه به بالا و پایین؛
  /// بخش بیرون از [region] مخفی می‌شود.
  void _tileRow(CanvasLayout out, String code, Rect region, Path mask, double cx, double gap, bool halfStep, double offY, String tag) {
    if (code.trim().isEmpty) return;
    final kind = kindOfCode(code);
    final m = _m(kind, code);
    if (m.heightCm <= 0 || m.widthCm <= 0) return;
    final step = m.heightCm + gap;
    if (step <= 0.01) return;
    final cy = region.center.dy + offY + (halfStep ? step / 2 : 0);
    final span = mask.getBounds();
    final k = (math.max(region.height, span.height) / step).ceil() + 2;
    for (var i = -k; i <= k; i++) {
      final top = cy + i * step - m.heightCm / 2;
      final rect = Rect.fromLTWH(cx - m.widthCm / 2, top, m.widthCm, m.heightCm);
      if (!rect.overlaps(span)) continue;
      out.sprites.add(Sprite(kind: kind, code: code, rect: rect, tag: tag, clip: mask));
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
    // مربع (مستطیل) جیب و مثلث جیب دو قطعهٔ جدا هستند؛ مثلث روی لبهٔ بالای مربع می‌نشیند.
    final square = <Offset>[
      Offset(cx - halfW, bottom),
      Offset(cx - halfW, eaveY),
      Offset(cx + halfW, eaveY),
      Offset(cx + halfW, bottom),
    ];
    final tri = <Offset>[
      Offset(cx - halfW, eaveY),
      Offset(cx, eaveY - triH),
      Offset(cx + halfW, eaveY),
    ];
    out.guides.add(Path()..addPolygon(square, true));
    if (triH > 0.01) out.guides.add(Path()..addPolygon(tri, true));
    // کودوک‌ها بعد از ابزار انتخاب‌شده ساخته می‌شوند: ابزارهای تا آن ابزار دور مربع (و سقف) می‌چرخند،
    // ابزارهای بعدی دور هر کودوک، و همان ابزار بین کودوک‌ها خط افقی جداکننده می‌شود.
    final all = p.rows;
    var after = all.indexWhere((r) => r.id == p.kodokAfterId);
    if (after < 0) after = all.length - 1;
    final kodoks = p.kodokCount.clamp(0, 20);
    final wantKodok = kodoks > 0 && all.isNotEmpty && !p.noKodok;
    final ringRows = wantKodok ? all.sublist(0, after + 1) : all;
    final innerRows = wantKodok ? all.sublist(after + 1) : const <DecorationRow>[];
    // مثلث اول رسم می‌شود تا زیر مربع باشد و مربع کامل دیده شود (ضلع پایین مثلث باز است)
    double triInset = 0;
    out.setLayer('pendol.triangle');
    if (triH > 0.01) triInset = ringPolygon(out, ringRows, tri, openEdges: {2});
    out.setLayer('pendol.square');
    // ابزارهای مربع از لبه به داخل؛ ضلع پایین هم مثل ضلع بالا کامل و پیوسته است
    final inset = ringPolygon(out, ringRows, square);

    if (wantKodok) {
      DecorationRow? sep;
      for (var i = after; i >= 0; i--) {
        if (all[i].enabled && all[i].code.trim().isNotEmpty) {
          sep = all[i];
          break;
        }
      }
      // فضای مستطیلی داخل ابزارها؛ بالای آن زیر سقفِ داخلی است
      final g = p.kodokGapMm / 10;
      // فاصلهٔ کودوک از ابزار قبل از خودش (بالا، چپ، راست و پایین) همان فاصلهٔ کودوک‌هاست
      final xl = cx - halfW + inset + g, xr = cx + halfW - inset - g;
      final yTop = eaveY + inset + g;
      final yBottom = bottom - inset - g;
      final sepH = sep == null ? 0.0 : rowHeight(sep);
      final between = sep == null ? g : sepH + 2 * g;
      final cellH = (yBottom - yTop - (kodoks - 1) * between) / kodoks;
      if (cellH < 0.5 || xr - xl < 0.5) {
        out.warnings.add('فضای داخل جیب برای کودوک‌ها کافی نیست؛ تعداد کودوک یا ابزارها را کم کنید.');
      } else {
        final toolCode = p.kodokToolCode.trim();
        final toolH = toolCode.isEmpty ? 0.0 : _m(AssetKind.tools, toolCode, 1).heightCm;
        final centerCode = p.kodokCode.trim();
        final cm = centerCode.isEmpty ? null : _m(kindOfCode(centerCode), centerCode, 3);
        for (var k = 0; k < kodoks; k++) {
          final top = yTop + k * (cellH + between);
          var rect = Rect.fromLTWH(xl, top, xr - xl, cellH);
          if (innerRows.isNotEmpty) {
            final poly4 = [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft];
            final used = ringPolygon(out, innerRows, poly4);
            rect = rect.deflate(math.min(used, math.min(rect.width, rect.height) / 2 - 0.01));
          }
          if (toolH > 0.01) {
            final side = math.min(rect.width, rect.height);
            var n = p.kodokToolCount;
            if (n <= 0) {
              final free = cm == null ? side / 2 : (side - math.max(cm.widthCm, cm.heightCm)) / 2;
              n = math.max(0, (free / toolH + 1e-9).floor());
            }
            n = math.min(n, (side / 2 / toolH + 1e-9).floor());
            if (n > 0) {
              final poly4 = [rect.topLeft, rect.topRight, rect.bottomRight, rect.bottomLeft];
              final ring = [for (var i = 0; i < n; i++) DecorationRow(id: 'pendolKodokTool', code: toolCode, gapMm: 0)];
              ringPolygon(out, ring, poly4);
              rect = rect.deflate(n * toolH);
            }
          }
          if (cm != null && rect.width > 0.1 && rect.height > 0.1) {
            // تپهٔ وسط با اندازهٔ واقعی خودش (بدون تغییر مقیاس) وسط کودوک می‌نشیند؛ اضافه‌اش ماسک می‌شود
            out.sprites.add(Sprite(
                kind: kindOfCode(centerCode),
                code: centerCode,
                rect: Rect.fromCenter(center: rect.center, width: cm.widthCm, height: cm.heightCm),
                tag: 'kodok',
                clip: Path()..addRect(rect)));
          }
          // خط افقی جداکنندهٔ این کودوک از کودوک بعدی: از ابتدا تا انتهای عرض کودوک
          if (sep != null && k < kodoks - 1) {
            final yb = top + cellH + g + sepH;
            out.bands.add(Band(
              kind: sep.kind,
              code: sep.code,
              // خط جداکننده به ابزار قبل از کودوک می‌چسبد (فاصله فقط برای خود کودوک است)
              a: Offset(xl - g, yb),
              b: Offset(xr + g, yb),
              thickness: sepH,
              tag: sep.id,
              reversed: sep.reversed,
              mirroredH: sep.mirroredH,
            ));
          }
        }
      }
    }
    if (p.triangleCode.trim().isNotEmpty && triH > 0.01) {
      // الگوی داخل مثلث (اختیاری): مثلثِ داخلِ ابزارهای مثلث با تصویر تپه پر می‌شود
      final t = triH / halfW;
      final k = math.sqrt(1 + t * t);
      final bx = triInset * k / t;
      if (bx < halfW && triInset * k < triH) {
        final inner = Path()
          ..moveTo(cx - halfW + bx, eaveY)
          ..lineTo(cx, eaveY - triH + triInset * k)
          ..lineTo(cx + halfW - bx, eaveY)
          ..close();
        out.setLayer('pendol.triangle');
        out.fillPaths.add(FillPath(kind: AssetKind.tappe, code: p.triangleCode, path: inner, tag: 'pendolTriangle'));
        out.setLayer(null);
      }
    }
  }

  // ------------------------------------------------------------------ بوم‌های بدن

  CanvasLayout front(GarmentDesign d, {bool withJig = true, bool withTrim = true, bool withPendol = true}) {
    final s = d.sizes;
    final out = CanvasLayout(widthCm: s.bodyWidthCm, heightCm: s.bodyLengthCm, title: 'جلو بدن')..collapseJig = withTrim;
    if (!s.hasBody) return out;
    final jr = jigRect(s);
    if (withTrim) {
      trim(out, d.frontTrim, width: s.bodyWidthCm, height: s.bodyLengthCm, rekabInnerHalf: jr.width / 2, rekabTop: jr.top, hideRect: jr,
          // رکب از جایی که به جیگ می‌رسد به بعد کاملاً افقی قطع می‌شود، حتی اگر کنار جیگ بیفتد
          rekabHide: Rect.fromLTRB(-1, -1, s.bodyWidthCm + 1, jr.bottom));
    }
    if (withPendol) pendol(out, d);
    if (withJig) {
      jig(out, d);
    } else {
      out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, s.collarWidthCm, s.collarLengthCm + SizeRules.jigTopMarginCm));
    }
    out.finish();
    return out;
  }

  CanvasLayout back(GarmentDesign d) {
    final s = d.sizes;
    final out = CanvasLayout(widthCm: s.bodyWidthCm, heightCm: s.bodyLengthCm, title: 'پشت بدن');
    if (!s.hasBody) return out;
    out.cutouts.add(collarPath(s.bodyWidthCm / 2, 0, d.backCollarWidthEff, d.backCollarDepthEff));
    // رکب و دامن اول رسم می‌شوند تا ابزارهای یقهٔ پشت روی رکب بیفتند
    final damanTop = trim(out, d.backTrim,
        width: s.bodyWidthCm, height: s.bodyLengthCm, rekabInnerHalf: s.jigWidthCm / 2, rekabTop: 0);
    // ابزارهای کنار یقهٔ پشت: دور کادر یقه، باز در بالا (لبهٔ پارچه)
    final collarBox = Rect.fromLTWH(s.bodyWidthCm / 2 - d.backCollarWidthEff / 2, 0, d.backCollarWidthEff, d.backCollarDepthEff);
    out.setLayer('back.collar');
    ringRows(out, d.backCollarRows, collarBox, 'top', outward: true);
    out.setLayer(null);
    janTak(out, d.backJanTak, centerX: s.bodyWidthCm / 2, baseY: damanTop);
    vol(out, d.backVol, centerX: s.bodyWidthCm / 2, baseY: damanTop);
    out.finish();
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
    r.add((AssetKind.tools, d.jig.tahiCode));
    r.add((AssetKind.tappe, d.jig.tahiCode));
    r.add((AssetKind.tools, d.jig.centerCode));
    r.add((AssetKind.tappe, d.jig.centerCode));
    r.add((AssetKind.tools, d.jig.tappe2Code));
    r.add((AssetKind.tappe, d.jig.tappe2Code));
    r.add((AssetKind.tools, d.jig.kodokCode));
    r.add((AssetKind.tappe, d.jig.kodokCode));
    r.add((AssetKind.tools, d.jig.kodokToolCode));
    for (final t in [d.frontTrim, d.backTrim]) {
      rows(t.daman);
      rows(t.rekab.rows);
    }
    rows(d.pendol.rows);
    r.add((AssetKind.tools, d.pendol.kodokCode));
    r.add((AssetKind.tappe, d.pendol.kodokCode));
    r.add((AssetKind.tools, d.pendol.kodokToolCode));
    r.add((AssetKind.tappe, d.pendol.triangleCode));
    rows(d.backCollarRows);
    r.add((d.backJanTak.kind, d.backJanTak.code));
    r.addAll(d.backVol.rows.map((e) => (e.kind, e.code)));
    r.add((AssetKind.tappe, d.tappe.code));
    return r;
  }
}
