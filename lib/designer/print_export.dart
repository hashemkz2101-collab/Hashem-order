// ذخیرهٔ خروجی چاپ به PNG با اطلاعات ۹۶ DPI
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import 'asset_library.dart';
import 'design_models.dart';
import 'layout_engine.dart';
import 'layout_painter.dart';

/// گزارش پیشرفت خروجی: [fraction] بین ۰ و ۱ و [stage] شرح مرحلهٔ جاری
typedef ExportProgress = void Function(double fraction, String stage);

/// یک قطعهٔ خروجی: یک بوم، یا بخشی از آن (برای جیب که فقط ناحیهٔ خودش بریده می‌شود)
class ExportItem {
  const ExportItem(this.name, this.layout, {this.crop});
  final String name;
  final CanvasLayout layout;

  /// اگر null نباشد فقط همین ناحیه (به سانتی‌متر، در مختصات بوم) خروجی می‌شود
  final ui.Rect? crop;

  double get widthCm => crop?.width ?? layout.widthCm;
  double get heightCm => crop?.height ?? layout.heightCm;
}

/// نتیجهٔ چیدمان قطعه‌ها روی کاغذ رول
class RollArrangement {
  RollArrangement(this.placed, this.widthCm, this.heightCm);
  final List<(ExportItem, ui.Offset)> placed;
  final double widthCm;
  final double heightCm;
}

class PrintExport {
  /// چیدمان همهٔ بخش‌ها کنار هم در عرض کاغذ رول، با ۵ سانتی‌متر فاصله بین آن‌ها؛
  /// وقتی یک ردیف از عرض کاغذ پر شود، بخش بعدی به ردیف پایین‌تر می‌رود.
  /// خروجی یک فایل PNG واحد به طول رول است.
  static const double gapCm = 5;

  /// چیدمان ساده: کنار هم تا جا هست، بعد ردیف بعدی (مثل شکستن خط در متن)
  static RollArrangement arrange(List<ExportItem> items, double paperWidthCm) {
    final parts = items.where((l) => !l.layout.isEmpty && l.widthCm > 0 && l.heightCm > 0).toList();
    if (parts.isEmpty) throw Exception('هیچ بخش طراحی‌شده‌ای برای چاپ وجود ندارد.');
    if (paperWidthCm <= 0) throw Exception('عرض کاغذ رول را وارد کنید.');
    var x = 0.0, y = 0.0, rowH = 0.0;
    double totalW = 0;
    final placed = <(ExportItem, ui.Offset)>[];
    for (final part in parts) {
      if (x > 0 && x + part.widthCm > paperWidthCm) {
        x = 0;
        y += rowH + gapCm;
        rowH = 0;
      }
      placed.add((part, ui.Offset(x, y)));
      totalW = totalW > x + part.widthCm ? totalW : x + part.widthCm;
      rowH = rowH > part.heightCm ? rowH : part.heightCm;
      x += part.widthCm + gapCm;
    }
    return RollArrangement(placed, totalW < paperWidthCm ? totalW : paperWidthCm, y + rowH);
  }

  static Future<String> exportCombinedRoll({
    required List<ExportItem> items,
    required String garmentCode,
    required AssetLibrary assets,
    required String folder,
    required double paperWidthCm,
    ExportProgress? onProgress,
  }) async {
    onProgress?.call(0.02, 'آماده‌سازی چیدمان');
    final arr = arrange(items, paperWidthCm);
    final parts = [for (final (it, _) in arr.placed) it.layout];
    final placed = arr.placed;
    final totalH = arr.heightCm;

    // تصاویر کامل فقط برای ساخت همین خروجی بارگذاری می‌شوند
    final refs = <(AssetKind, String)>{
      for (final l in parts) ...[
        for (final b in l.bands) (b.kind, b.code),
        for (final e in l.sprites) (e.kind, e.code),
        for (final e in l.fills) (e.kind, e.code),
        for (final e in l.fillPaths) (e.kind, e.code),
      ]
    };
    onProgress?.call(0.05, 'بارگذاری تصاویر با کیفیت کامل');
    await assets.beginPrint(refs, onProgress: (f) => onProgress?.call(0.05 + 0.25 * f, 'بارگذاری تصاویر با کیفیت کامل'));
    try {
      return await _render(placed, assets, paperWidthCm, totalH, garmentCode, folder, onProgress);
    } finally {
      assets.endPrint();
    }
  }

  static Future<String> _render(
    List<(ExportItem, ui.Offset)> placed,
    AssetLibrary assets,
    double paperWidthCm,
    double totalH,
    String garmentCode,
    String folder,
    ExportProgress? onProgress,
  ) async {
    const pxPerCm = 37.7953;
    final size = ui.Size(paperWidthCm * pxPerCm, totalH * pxPerCm);
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(ui.Offset.zero & size, ui.Paint()..color = const ui.Color(0xFFFFFFFF));
    var done = 0;
    for (final (part, offset) in placed) {
      onProgress?.call(0.30 + 0.35 * done / placed.length, 'رسم بخش ${done + 1} از ${placed.length}');
      // فرصت می‌دهد نوار پیشرفت روی صفحه به‌روز شود
      await Future<void>.delayed(const Duration(milliseconds: 16));
      canvas.save();
      canvas.translate(offset.dx * pxPerCm, offset.dy * pxPerCm);
      final crop = part.crop;
      if (crop != null) {
        canvas.clipRect(ui.Rect.fromLTWH(0, 0, crop.width * pxPerCm, crop.height * pxPerCm));
        canvas.translate(-crop.left * pxPerCm, -crop.top * pxPerCm);
      }
      LayoutPainter(layout: part.layout, assets: assets, scale: pxPerCm, forPrint: true)
          .paint(canvas, ui.Size(part.layout.widthCm * pxPerCm, part.layout.heightCm * pxPerCm));
      canvas.restore();
      done++;
    }
    onProgress?.call(0.66, 'ساخت تصویر نهایی');
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final pic = recorder.endRecording();
    final image = await pic.toImage(size.width.ceil().clamp(1, 60000), size.height.ceil().clamp(1, 60000));
    onProgress?.call(0.78, 'فشرده‌سازی PNG');
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (data == null) throw Exception('ساخت تصویر خروجی ممکن نشد.');
    onProgress?.call(0.92, 'ثبت اندازهٔ واقعی (۹۶ DPI)');
    await Future<void>.delayed(const Duration(milliseconds: 16));
    final png = withDpi(data.buffer.asUint8List(), 96);
    final dir = Directory(folder);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final safeCode = garmentCode.replaceAll(RegExp(r'[^0-9A-Za-z\-]'), '_');
    final path = p.join(folder, '$safeCode-roll.png');
    onProgress?.call(0.96, 'ذخیرهٔ فایل');
    await File(path).writeAsBytes(png, flush: true);
    onProgress?.call(1, 'پایان');
    return path;
  }

  /// افزودن بخش pHYs به PNG تا نرم‌افزار چاپ اندازهٔ واقعی را بداند
  static Uint8List withDpi(Uint8List png, int dpi) {
    if (png.length < 33) return png;
    final ppm = (dpi / 0.0254).round();
    final chunk = BytesBuilder();
    final body = BytesBuilder()
      ..add(const [0x70, 0x48, 0x59, 0x73]) // 'pHYs'
      ..add(_u32(ppm))
      ..add(_u32(ppm))
      ..addByte(1); // واحد: متر
    final b = body.toBytes();
    chunk
      ..add(_u32(9))
      ..add(b)
      ..add(_u32(_crc32(b)));
    // پس از IHDR (۸ بایت امضا + ۲۵ بایت IHDR)
    final out = BytesBuilder()
      ..add(png.sublist(0, 33))
      ..add(chunk.toBytes())
      ..add(png.sublist(33));
    return out.toBytes();
  }

  static List<int> _u32(int v) => [(v >> 24) & 0xff, (v >> 16) & 0xff, (v >> 8) & 0xff, v & 0xff];

  static final List<int> _table = List<int>.generate(256, (n) {
    var c = n;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
    }
    return c;
  });

  static int _crc32(List<int> bytes) {
    var c = 0xFFFFFFFF;
    for (final b in bytes) {
      c = _table[(c ^ b) & 0xff] ^ (c >> 8);
    }
    return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  }
}
