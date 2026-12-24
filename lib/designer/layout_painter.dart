// رسم یک CanvasLayout روی بوم (نمایش) یا تصویر (خروجی چاپ)
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'asset_library.dart';
import 'design_models.dart';
import 'layout_engine.dart';

class LayoutPainter extends CustomPainter {
  LayoutPainter({
    required this.layout,
    required this.assets,
    required this.scale,
    this.selectedTag = '',
    this.forPrint = false,
    this.repaintKey = 0,
    this.dimOthers = false,
    this.activeLayer = '',
    this.selectedPng = '',
    this.liveStroke,
    this.base,
    this.layersOnly = false,
  });

  final CanvasLayout layout;
  final AssetLibrary assets;

  /// پیکسل در هر سانتی‌متر
  final double scale;
  final String selectedTag;
  final bool forPrint;
  final int repaintKey;

  /// «لایهٔ فعال»: همهٔ ردیف‌ها به‌جز ردیف انتخاب‌شده کم‌رنگ می‌شوند
  final bool dimOthers;

  /// لایهٔ فعال؛ در حالت dimOthers فقط همین لایه پررنگ می‌ماند
  final String activeLayer;

  /// شناسهٔ PNG انتخاب‌شده (کادر نارنجی)
  final String selectedPng;

  /// خط پاک‌کنِ در حال کشیدن (پیش‌نمایش قرمز؛ پس از رها کردن اعمال می‌شود)
  final EraseStroke? liveStroke;

  /// نمایش روی صفحه: تصویر از پیش‌رسم‌شدهٔ لایه‌ها (کاشی‌ها) با کیفیت صفحه؛ به‌جای رسم دوبارهٔ هزاران کاشی در هر فریم
  final ui.Image? base;

  /// فقط لایه‌ها (پس‌زمینه، تپه‌ها، ابزارها) رسم شود؛ برای ساخت [base]
  final bool layersOnly;

  static final _white = Paint()..color = Colors.white;
  // نمایش روی صفحه با کیفیت سبک (بدون ساخت mipmap)؛ چاپ با کیفیت کامل
  FilterQuality get _quality => forPrint ? FilterQuality.medium : FilterQuality.low;
  late final Paint _imgPaint = Paint()..filterQuality = _quality;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(scale);
    final w = layout.widthCm, h = layout.heightCm;
    final body = Rect.fromLTWH(0, 0, w, h);
    canvas.clipRect(body);
    if (base != null && !forPrint && !layersOnly) {
      canvas.drawImageRect(base!, Rect.fromLTWH(0, 0, base!.width.toDouble(), base!.height.toDouble()), body,
          Paint()..filterQuality = FilterQuality.low);
      _pngLayers(canvas, body);
      if (!dimOthers && selectedTag.isNotEmpty) {
        // برجسته‌سازی ردیف انتخاب‌شده روی تصویر از پیش‌رسم‌شده
        for (final b in layout.bands) {
          if (b.tag.startsWith(selectedTag)) _band(canvas, b);
        }
        for (final s in layout.sprites) {
          if (s.tag.startsWith(selectedTag)) _sprite(canvas, s);
        }
      }
    } else {
      if (!forPrint) canvas.drawRect(body, Paint()..color = const Color(0xFFF3F1EC));

      _layers(canvas, body);
    }
    if (layersOnly) {
      canvas.restore();
      return;
    }
    if (!forPrint && dimOthers && activeLayer.isNotEmpty) {
      canvas.drawRect(body, Paint()..color = const Color(0xB3FFFFFF));
      _drawLayer(canvas, body, activeLayer);
    }
    if (!forPrint && liveStroke != null) paintErase(canvas, liveStroke!, preview: const Color(0x66E53935), mirrorW: liveStroke!.mirror ? layout.widthCm : null);
    if (!forPrint && selectedPng.isNotEmpty) {
      for (final g in layout.pngs) {
        if (g.id == selectedPng) {
          canvas.save();
          _pngTransform(canvas, g);
          final r = _pngRect(g);
          canvas.drawRect(r, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2 / scale
            ..color = Colors.orange);
          canvas.restore();
        }
      }
    }
    for (final c in layout.cutouts) {
      canvas.drawPath(c, forPrint ? _white : (Paint()..color = const Color(0xFFDADADA)));
      if (!forPrint) {
        canvas.drawPath(c, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 / scale
          ..color = Colors.black54);
      }
    }
    if (!forPrint) {
      final g = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 / scale
        ..color = Colors.blueGrey;
      for (final p in layout.guides) {
        canvas.drawPath(p, g);
      }
      canvas.drawRect(body, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / scale
        ..color = Colors.black87);
    }
    canvas.restore();
  }

  // ---- لایه‌ها
  late final Map<String, List<Object>> _groups = () {
    final m = <String, List<Object>>{};
    for (final l in layout.layerOrder) {
      m[l] = [];
    }
    for (final f in layout.fills) {
      (m[f.layer] ??= []).add(f);
    }
    for (final f in layout.fillPaths) {
      (m[f.layer] ??= []).add(f);
    }
    for (final b in layout.bands) {
      (m[b.layer] ??= []).add(b);
    }
    for (final sp in layout.sprites) {
      (m[sp.layer] ??= []).add(sp);
    }
    return m;
  }();

  void _layers(Canvas canvas, Rect body) {
    for (final name in layout.layerOrder) {
      _drawLayer(canvas, body, name);
    }
    if (!layersOnly) _pngLayers(canvas, body);
  }

  void _pngLayers(Canvas canvas, Rect body) {
    for (final g in layout.pngs) {
      _drawLayer(canvas, body, g.layer);
    }
  }

  void _drawLayer(Canvas canvas, Rect body, String name) {
    final strokes = [for (final e in layout.erasures) if (e.layer == name) e];
    if (strokes.isNotEmpty) canvas.saveLayer(body.inflate(2), Paint());
    if (name.startsWith('png:')) {
      for (final g in layout.pngs) {
        if (g.layer == name) _png(canvas, g);
      }
    } else {
      for (final o in _groups[name] ?? const <Object>[]) {
        if (o is Fill) {
          _fill(canvas, o);
        } else if (o is FillPath) {
          _fillPath(canvas, o);
        } else if (o is Band) {
          _band(canvas, o);
        } else if (o is Sprite) {
          _sprite(canvas, o);
        }
      }
    }
    if (strokes.isNotEmpty) {
      for (final e in strokes) {
        paintErase(canvas, e, mirrorW: e.mirror ? layout.widthCm : null);
      }
      canvas.restore();
    }
  }

  /// خط پاک‌کن: روی لایهٔ ذخیره‌شده (saveLayer) با blend=clear
  static void paintErase(Canvas canvas, EraseStroke e, {Color? preview, double? mirrorW}) {
    final paint = Paint()..isAntiAlias = true;
    if (preview == null) {
      paint.blendMode = BlendMode.clear;
    } else {
      paint.color = preview;
    }
    final r = e.sizeCm / 2;
    void stamp1(Offset c) {
      if (e.round) {
        canvas.drawCircle(c, r, paint);
      } else {
        canvas.drawRect(Rect.fromCenter(center: c, width: e.sizeCm, height: e.sizeCm), paint);
      }
    }

    void stamp(Offset c) {
      stamp1(c);
      if (mirrorW != null) stamp1(Offset(mirrorW - c.dx, c.dy));
    }

    final step = (e.sizeCm / 4).clamp(0.05, 50).toDouble();
    stamp(e.pts.first);
    for (var i = 1; i < e.pts.length; i++) {
      final a = e.pts[i - 1], b = e.pts[i];
      final n = ((b - a).distance / step).ceil();
      for (var k = 1; k <= n; k++) {
        stamp(Offset.lerp(a, b, k / n)!);
      }
    }
  }

  Rect _pngRect(PngItem g) {
    final sz = assets.pngSize(g.id);
    final ar = (sz == null || sz.width <= 0) ? 1.0 : sz.height / sz.width;
    // اندازهٔ واقعی فایل (۹۶ DPI) و غیرقابل تغییر
    final real = assets.pngCm(g.id);
    final w = real?.width ?? g.widthCm;
    final h = real?.height ?? g.widthCm * ar;
    return Rect.fromCenter(center: Offset.zero, width: w, height: h);
  }

  void _pngTransform(Canvas canvas, PngItem g) {
    canvas.translate(g.x, g.y);
    canvas.rotate(g.rotationDeg * 3.141592653589793 / 180);
    canvas.scale(g.flipH ? -1 : 1, g.flipV ? -1 : 1);
  }

  void _png(Canvas canvas, PngItem g) {
    final img = assets.png(g.id);
    if (img == null) return;
    canvas.save();
    _pngTransform(canvas, g);
    final white = g.whiteBg ? assets.pngWhite(g.id) : null;
    if (white != null) {
      canvas.drawImageRect(white, Rect.fromLTWH(0, 0, white.width.toDouble(), white.height.toDouble()),
          _pngRect(g).inflate(assets.pngWhitePadCm(g.id)), _imgPaint);
    }
    canvas.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), _pngRect(g), _imgPaint);
    canvas.restore();
  }

  void _missing(Canvas canvas, Rect r, String code) {
    canvas.drawRect(r, Paint()..color = const Color(0x33FF5252));
    canvas.drawRect(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 / scale
      ..color = Colors.redAccent);
    if (forPrint) return;
    final tp = TextPainter(
      text: TextSpan(text: code, style: TextStyle(fontSize: 10 / scale, color: Colors.red.shade900)),
      textDirection: TextDirection.ltr,
    )..layout();
    if (tp.width < r.width && tp.height < r.height * 1.5) {
      tp.paint(canvas, Offset(r.left + 1 / scale, r.top));
    }
  }

  void _highlight(Canvas canvas, Rect r, String tag) {
    if (forPrint || selectedTag.isEmpty || !tag.startsWith(selectedTag)) return;
    canvas.drawRect(r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5 / scale
      ..color = Colors.orange);
  }

  /// مسیر ذوزنقه‌ای نوار: اگر ابتدا/انتها بریده(mitered) باشد، آن سر با ۴۵ درجه کوتاه می‌شود
  /// (دقیقاً مثل قاب عکس) تا با نوار عمود هم‌ضخامت در گوشه یکی شود.
  Path _bandPath(double len, double t, double farStart, double farEnd) {
    final sx = farStart;
    final ex = len - farEnd;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(len, 0)
      ..lineTo(ex, -t)
      ..lineTo(sx, -t)
      ..close();
  }

  void _band(Canvas canvas, Band b) {
    final len = b.length;
    if (len <= 0 || b.thickness <= 0) return;
    canvas.save();
    if (b.hide != null) {
      // بخشی از نوار که داخل ناحیهٔ پنهان است دیده نمی‌شود
      canvas.clipPath(Path.combine(ui.PathOperation.difference,
          Path()..addRect(Rect.fromLTWH(-1000, -1000, layout.widthCm + 2000, layout.heightCm + 2000)),
          Path()..addRect(b.hide!)));
    }
    canvas.translate(b.a.dx, b.a.dy);
    canvas.rotate(b.angle);
    if (b.padGapCm > 0) {
      // زمینهٔ سفید فاصلهٔ بین این ابزار و ابزار قبلی
      final g = b.padGapCm;
      canvas.drawPath(
          Path()
            ..moveTo(-b.padStartCut, g)
            ..lineTo(len + b.padEndCut, g)
            ..lineTo(len, 0)
            ..lineTo(0, 0)
            ..close(),
          _white);
    }
    final area = Rect.fromLTWH(0, -b.thickness, len, b.thickness);
    final path = _bandPath(len, b.thickness, b.farStartCut, b.farEndCut);
    canvas.clipPath(path);
    // نوار «بدون زمینه»: تصویر با زمینهٔ شفاف همان‌طور بدون زمینه؛ تصویری که خودش زمینه دارد با زمینهٔ سفید
    final bare = b.noWhite && assets.hasAlpha(b.kind, b.code);
    if (!bare) canvas.drawPath(path, _white); // زمینهٔ ابزارها سفید است
    // بدون زمینهٔ سفید: سفیدی تصویر شفاف می‌شود (شفافیت = ۱ − روشنایی) و رنگ ابزار سر جایش می‌ماند
    final imgPaint = _imgPaint;
    // بدون زمینهٔ سفید: کاشی‌ها نیم‌پیکسل روی هم می‌افتند تا درز بین کاشی‌ها دیده نشود
    final seam = bare ? 0.5 / scale : 0.0;
    final img = assets.cached(b.kind, b.code);
    final m = assets.metrics(b.kind, b.code);
    if (img == null || m == null || m.widthCm <= 0) {
      _missing(canvas, area, b.code);
    } else {
      final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      final step0 = m.widthCm + b.repeatGapCm;
      // گوشهٔ بیرونی: لبهٔ دور از طول نوار بیرون می‌زند؛ تصویر باید تا آنجا ادامه یابد
      final xMin = [0.0, b.farStartCut].reduce((p, q) => p < q ? p : q);
      final xMax = len - [0.0, b.farEndCut].reduce((p, q) => p < q ? p : q);
      final mitS = b.farStartCut != 0, mitE = b.farEndCut != 0;
      // مرز کاشی دقیقاً روی خط بریدگی (وسط ضخامت) تا گوشه‌ها تمیز بیایند؛
      // اگر هر دو سر بریده‌اند، طول کاشی کمی کش می‌آید تا تعداد صحیح جا شود.
      final xs = mitS ? b.farStartCut / 2 : 0.0;
      final xe = mitE ? len - b.farEndCut / 2 : len;
      var k = 1.0;
      var origin = 0.0;
      if (mitS && mitE && step0 > 0 && xe - xs >= step0) {
        final cnt = ((xe - xs) / step0).round().clamp(1, 100000);
        k = (xe - xs) / cnt / step0;
        origin = xs;
      } else if (mitE && !mitS && step0 > 0) {
        origin = xe;
      } else if (b.anchorEnd) {
        origin = len;
      } else if (b.centerMode == 1) {
        origin = len / 2 - m.widthCm / 2;
      } else if (b.centerMode == 2) {
        origin = len / 2 + b.repeatGapCm / 2;
      } else {
        origin = xs;
      }
      final step = step0 * k;
      final w = m.widthCm * k;
      void tiles(Paint paint) {
        if (step <= 0) return;
        var i = ((xMin - origin) / step).floor();
        var guard = 0;
        while (origin + i * step < xMax && guard++ < 5000) {
          final dst = Rect.fromLTWH(origin + i * step, -b.thickness, w + seam, b.thickness);
          if (b.reversed || b.mirroredH) {
            canvas.save();
            canvas.translate(dst.center.dx, dst.center.dy);
            canvas.scale(b.mirroredH ? -1 : 1, b.reversed ? -1 : 1);
            canvas.translate(-dst.center.dx, -dst.center.dy);
            canvas.drawImageRect(img, src, dst, paint);
            canvas.restore();
          } else {
            canvas.drawImageRect(img, src, dst, paint);
          }
          i++;
        }
      }

      tiles(imgPaint);
    }
    _highlight(canvas, area, b.tag);
    canvas.restore();
  }

  void _fillPath(Canvas canvas, FillPath f) {
    final img = assets.cached(f.kind, f.code);
    final m = assets.metrics(f.kind, f.code);
    final bounds = f.path.getBounds();
    canvas.save();
    canvas.clipPath(f.path);
    canvas.drawRect(bounds, _white);
    if (f.code.trim().isEmpty) {
      canvas.restore();
      return;
    }
    if (img != null && m != null && m.widthCm > 0 && m.heightCm > 0) {
      final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      final cols = (bounds.width / m.widthCm).ceil() + 2;
      final startX = bounds.center.dx - m.widthCm / 2 - (cols ~/ 2) * m.widthCm;
      for (var y = bounds.top; y < bounds.bottom; y += m.heightCm) {
        for (var i = 0; i < cols; i++) {
          canvas.drawImageRect(img, src, Rect.fromLTWH(startX + i * m.widthCm, y, m.widthCm, m.heightCm), _imgPaint);
        }
      }
    } else {
      _missing(canvas, bounds, f.code);
    }
    canvas.restore();
  }

  void _sprite(Canvas canvas, Sprite s) {
    final img = assets.cached(s.kind, s.code);
    // تپه‌های دل زیح بدون زمینه: سفیدی تصویر روی ابزارهای زیر نمی‌افتد
    final paint = Paint()
      ..filterQuality = _quality
      ..blendMode = s.tag.startsWith('jigTappe') ? BlendMode.multiply : BlendMode.srcOver;
    canvas.save();
    if (s.clip != null) canvas.clipPath(s.clip!);
    if (img == null) {
      _missing(canvas, s.rect, s.code);
    } else {
      // یک پیکسل حاشیه کنار می‌رود تا آخرین ردیف پیکسل تصویر کشیده/تکرار نشود
      final inset = s.tag.startsWith('jigTappe') ? 1.0 : 0.0;
      final src = Rect.fromLTWH(inset, inset, img.width - 2 * inset, img.height - 2 * inset);
      if (s.angle != 0) {
        canvas.translate(s.rect.center.dx, s.rect.center.dy);
        canvas.rotate(s.angle);
        canvas.translate(-s.rect.center.dx, -s.rect.center.dy);
      }
      canvas.drawImageRect(img, src, s.rect, paint);
    }
    canvas.restore();
    _highlight(canvas, s.rect, s.tag);
  }

  void _fill(Canvas canvas, Fill f) {
    final img = assets.cached(f.kind, f.code);
    final m = assets.metrics(f.kind, f.code);
    canvas.save();
    canvas.clipRect(f.rect);
    canvas.drawRect(f.rect, _white);
    if (img == null || m == null || m.widthCm <= 0 || m.heightCm <= 0) {
      _missing(canvas, f.rect, f.code);
    } else {
      final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      // کاشی از وسط بالا
      final cols = (f.rect.width / m.widthCm).ceil() + 2;
      final startX = f.rect.center.dx - m.widthCm / 2 - (cols ~/ 2) * m.widthCm;
      for (var y = f.rect.top; y < f.rect.bottom; y += m.heightCm) {
        for (var i = 0; i < cols; i++) {
          canvas.drawImageRect(img, src, Rect.fromLTWH(startX + i * m.widthCm, y, m.widthCm, m.heightCm), _imgPaint);
        }
      }
    }
    canvas.restore();
    _highlight(canvas, f.rect, f.tag);
  }

  @override
  bool shouldRepaint(LayoutPainter old) =>
      !identical(layout, old.layout) ||
      scale != old.scale ||
      selectedTag != old.selectedTag ||
      repaintKey != old.repaintKey ||
      dimOthers != old.dimOthers ||
      activeLayer != old.activeLayer ||
      selectedPng != old.selectedPng ||
      !identical(liveStroke, old.liveStroke) ||
      liveStroke?.mirror != old.liveStroke?.mirror ||
      liveStroke?.pts.length != old.liveStroke?.pts.length ||
      forPrint != old.forPrint ||
      !identical(base, old.base);
}

/// رندر تصویر با اندازهٔ واقعی (۹۶ DPI) برای چاپ
Future<ui.Image> renderLayoutImage(CanvasLayout layout, AssetLibrary assets, {double pxPerCm = 37.7953}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(layout.widthCm * pxPerCm, layout.heightCm * pxPerCm);
  canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
  LayoutPainter(layout: layout, assets: assets, scale: pxPerCm, forPrint: true).paint(canvas, size);
  final pic = recorder.endRecording();
  return pic.toImage(size.width.ceil().clamp(1, 20000), size.height.ceil().clamp(1, 20000));
}
