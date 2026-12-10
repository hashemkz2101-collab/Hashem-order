// رسم یک بخش لباس؛ هم برای نمایش روی صفحه و هم برای خروجی چاپ
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'asset_library.dart';
import 'design_models.dart';

/// رسم ابزارها و راهنماهای یک بخش با مقیاس داده‌شده (پیکسل در سانتی‌متر)
void paintPart(
  Canvas canvas,
  PartDesign part,
  AssetLibrary assets,
  double scale, {
  bool guides = true,
  Set<String> selected = const {},
  bool forPrint = false,
}) {
  final w = part.width * scale;
  final h = part.height * scale;

  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = Colors.white);

  if (guides) {
    final grid = Paint()
      ..color = const Color(0x11000000)
      ..strokeWidth = 1;
    for (double x = 0; x <= part.width; x += 5) {
      canvas.drawLine(Offset(x * scale, 0), Offset(x * scale, h), grid);
    }
    for (double y = 0; y <= part.height; y += 5) {
      canvas.drawLine(Offset(0, y * scale), Offset(w, y * scale), grid);
    }
    final center = Paint()
      ..color = const Color(0x55C9932B)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(w / 2, 0), Offset(w / 2, h), center);
  }

  final outline = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = forPrint ? 1 : 1.5
    ..color = forPrint ? Colors.black : const Color(0xFF7A1F3D);

  // دهانهٔ یقه: نیم‌بیضی وسط بالا
  if (part.hasNeck) {
    final nw = part.neckWidth * scale;
    final nd = part.neckDepth * scale;
    final rect = Rect.fromLTWH(w / 2 - nw / 2, -nd, nw, nd * 2);
    canvas.drawArc(rect, 0, math.pi, false, outline);
  }

  // پندول: مستطیل وسط پایین بدن جلو
  if (part.hasPendol && guides) {
    final pw = part.pendolWidth * scale;
    final ph = part.pendolHeight * scale;
    final pr = Rect.fromLTWH(w / 2 - pw / 2, h - ph, pw, ph);
    canvas.drawRect(
        pr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x997A1F3D));
  }

  // ابزارها
  for (final item in part.items) {
    final img = assets.cached(item.kind, item.code);
    final cx = item.x * scale;
    final cy = item.y * scale;
    final iw = item.widthCm * scale;
    canvas.save();
    canvas.translate(cx, cy);
    if (item.rotation != 0) canvas.rotate(item.rotation * math.pi / 180);
    if (item.flipX) canvas.scale(-1, 1);
    if (img != null) {
      final ih = iw * img.height / img.width;
      final dst = Rect.fromCenter(center: Offset.zero, width: iw, height: ih);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.medium,
      );
      if (selected.contains(item.id) && !forPrint) {
        canvas.drawRect(
            dst.inflate(2),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = Colors.blue);
      }
    } else if (!forPrint) {
      // تصویر پیدا نشد: کادر قرمز با کد
      final dst = Rect.fromCenter(center: Offset.zero, width: iw, height: iw);
      canvas.drawRect(
          dst,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = selected.contains(item.id) ? 2.5 : 1.5
            ..color = Colors.red);
      final tp = TextPainter(
        text: TextSpan(text: item.code, style: const TextStyle(color: Colors.red, fontSize: 11)),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(iw, 30));
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    }
    canvas.restore();
  }

  if (!forPrint) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), outline);
  }
}

/// اندازهٔ کادر یک ابزار روی بوم (سانتی‌متر)
Size itemSizeCm(PlacedItem item, AssetLibrary assets) {
  final img = assets.cached(item.kind, item.code);
  if (img == null) return Size(item.widthCm, item.widthCm);
  return Size(item.widthCm, item.widthCm * img.height / img.width);
}

/// ساخت تصویر چاپی یک بخش با ۹۶ DPI
Future<ui.Image> renderPartImage(PartDesign part, AssetLibrary assets, {bool withOutline = false}) async {
  await assets.preload(part.items);
  const scale = pxPerCmAt96Dpi;
  final w = (part.width * scale).ceil();
  final h = (part.height * scale).ceil();
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  // سیاه‌وسفید: تبدیل همهٔ رنگ‌ها به خاکستری
  canvas.saveLayer(
    Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
    Paint()
      ..colorFilter = const ColorFilter.matrix(<double>[
        0.299, 0.587, 0.114, 0, 0, //
        0.299, 0.587, 0.114, 0, 0, //
        0.299, 0.587, 0.114, 0, 0, //
        0, 0, 0, 1, 0,
      ]),
  );
  paintPart(canvas, part, assets, scale, guides: false, forPrint: true);
  if (withOutline) {
    canvas.drawRect(
        Rect.fromLTWH(0.5, 0.5, w - 1, h - 1),
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.black);
  }
  canvas.restore();
  return rec.endRecording().toImage(w, h);
}
