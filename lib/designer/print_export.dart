// ذخیرهٔ خروجی چاپ به PNG با اطلاعات ۹۶ DPI
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import 'asset_library.dart';
import 'layout_engine.dart';
import 'layout_painter.dart';

class PrintExport {
  /// خروجی بوم‌های دارای ابزار؛ کلید = نام بخش در نام فایل
  static Future<List<String>> exportLayouts({
    required Map<String, CanvasLayout> layouts,
    required String garmentCode,
    required AssetLibrary assets,
    required String folder,
  }) async {
    final dir = Directory(folder);
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final files = <String>[];
    final safeCode = garmentCode.replaceAll(RegExp(r'[^0-9A-Za-z\-]'), '_');
    for (final e in layouts.entries) {
      if (e.value.isEmpty || e.value.widthCm <= 0 || e.value.heightCm <= 0) continue;
      final image = await renderLayoutImage(e.value, assets);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (data == null) continue;
      final png = withDpi(data.buffer.asUint8List(), 96);
      final path = p.join(folder, '$safeCode-${e.key}.png');
      await File(path).writeAsBytes(png, flush: true);
      files.add(path);
    }
    return files;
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
