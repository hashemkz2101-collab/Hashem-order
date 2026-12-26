// پیدا کردن و بارگذاری تصاویر ابزار از پوشه‌های انتخاب‌شده، از روی کد
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:path/path.dart' as p;

import '../core/format.dart';
import '../data/database.dart';
import 'design_models.dart';

/// اندازهٔ واقعی یک تصویر روی پارچه (DecorationImageMetrics برنامهٔ قبلی)
class ImageMetrics {
  const ImageMetrics(this.widthCm, this.heightCm);
  final double widthCm;
  final double heightCm;

  /// پوشهٔ ابزارها مقیاس مخصوص دارد؛ بقیه ۹۶ DPI
  factory ImageMetrics.of(ui.Size px, AssetKind kind) {
    if (kind == AssetKind.tools) {
      return ImageMetrics(px.width * 0.1968 / 8, px.height * 2.199 / 84);
    }
    return ImageMetrics(px.width / pxPerCmAt96Dpi, px.height / pxPerCmAt96Dpi);
  }
}

class AssetLibrary {
  AssetLibrary(this.folders);

  final Map<String, String> folders;
  final Map<AssetKind, Map<String, String>> _index = {};
  /// نسخهٔ کوچک‌شدهٔ تصاویر برای نمایش روی صفحه (حافظهٔ کم‌تر و رسم سریع‌تر)
  final Map<String, ui.Image> _images = {};

  /// اندازهٔ واقعی (پیکسل) فایل اصلی؛ مقیاس‌ها از این حساب می‌شود نه از نسخهٔ کوچک‌شده
  final Map<String, ui.Size> _origSize = {};

  /// نسخهٔ کامل فقط هنگام ساخت خروجی چاپ
  final Map<String, ui.Image> _full = {};
  bool printMode = false;

  /// بلندترین ضلع نسخهٔ نمایشی
  static const screenMaxSide = 640;
  final Map<String, Future<ui.Image?>> _pending = {};

  static Future<AssetLibrary> load(LocalDatabase db) async {
    final lib = AssetLibrary(await db.workstationFolders());
    lib.rescan();
    return lib;
  }

  String? folder(AssetKind k) {
    final f = folders[k.key];
    return (f == null || f.isEmpty) ? null : f;
  }

  String? get printOutputFolder {
    final f = folders[printOutputFolderKey];
    return (f == null || f.isEmpty) ? null : f;
  }

  static String normalizeCode(String code) => enDigits(code)
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '')
      .replaceAll('ي', 'ی')
      .replaceAll('ك', 'ک');

  void rescan() {
    _index.clear();
    for (final k in AssetKind.values) {
      final dir = folder(k);
      final map = <String, String>{};
      if (dir != null && Directory(dir).existsSync()) {
        for (final e in Directory(dir).listSync(followLinks: false)) {
          if (e is! File) continue;
          final ext = p.extension(e.path).toLowerCase();
          if (ext != '.png' && ext != '.jpg' && ext != '.jpeg') continue;
          final code = normalizeCode(p.basenameWithoutExtension(e.path));
          map.putIfAbsent(code, () => e.path);
        }
      }
      _index[k] = map;
    }
  }

  int count(AssetKind k) => _index[k]?.length ?? 0;

  /// مسیر تصویر فقط در همان پوشهٔ خواسته‌شده و دقیقاً با همان کدی که وارد شده است
  /// (نام فایل بدون پسوند). اگر نبود null؛ هرگز از پوشهٔ دیگر برنمی‌دارد.
  String? pathFor(AssetKind k, String code) {
    final c = normalizeCode(code);
    if (c.isEmpty) return null;
    return _index[k]?[c];
  }

  /// پوشه‌ای که تصویر در آن پیدا شد (فقط خود پوشهٔ خواسته‌شده)
  AssetKind? kindFound(AssetKind k, String code) => pathFor(k, code) == null ? null : k;

  bool exists(AssetKind k, String code) => pathFor(k, code) != null;

  /// مسیر تصویرهایی که زمینهٔ شفاف دارند (برای نوارهای بدون زمینه مثل رکب)
  final Set<String> _alpha = {};

  /// آیا این تصویر زمینهٔ شفاف دارد؟ تصویر با زمینهٔ سفید/رنگی «زمینه دارد» حساب می‌شود
  bool hasAlpha(AssetKind k, String code) {
    final path = pathFor(k, code);
    return path != null && _alpha.contains(path);
  }

  /// بخش قابل‌توجهی از پیکسل‌ها (حداقل ۱۰٪) شفاف باشد
  static Future<bool> detectAlpha(ui.Image img) async {
    final bd = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    if (bd == null) return false;
    final n = img.width * img.height;
    if (n == 0) return false;
    var clear = 0;
    for (var i = 3; i < n * 4; i += 4) {
      if (bd.getUint8(i) < 128) clear++;
    }
    return clear >= n * 0.1;
  }

  ui.Image? cached(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return null;
    return printMode ? (_full[path] ?? _images[path]) : _images[path];
  }

  ImageMetrics? metrics(AssetKind k, String code) {
    final path = pathFor(k, code);
    final px = path == null ? null : _origSize[path];
    if (px == null) return null;
    return ImageMetrics.of(px, kindFound(k, code) ?? k);
  }

  Future<ui.Image?> image(AssetKind k, String code) {
    final path = pathFor(k, code);
    if (path == null) return Future.value(null);
    final hit = _images[path];
    if (hit != null) return Future.value(hit);
    return _pending.putIfAbsent(path, () async {
      try {
        final img = await _decode(path, maxSide: screenMaxSide);
        if (img == null) return null;
        _images[path] = img.$1;
        if (await detectAlpha(img.$1)) _alpha.add(path);
        _origSize[path] = img.$2;
        return img.$1;
      } catch (_) {
        return null;
      } finally {
        _pending.remove(path);
      }
    });
  }

  // ---- تصویرهای PNG واردشده توسط کاربر (کلید = شناسهٔ PngItem)
  final Map<String, ui.Image> _png = {};

  ui.Image? png(String id) => _png[id];
  final Map<String, ui.Size> _pngOrig = {};
  final Map<String, ui.Image> _pngWhite = {};
  final Map<String, double> _pngWhitePad = {};
  final Set<String> _pngWhiteBusy = {};

  /// اندازهٔ واقعی PNG روی بوم (سانتی‌متر)، مثل بقیهٔ تصویرها با ۹۶ DPI
  ui.Size? pngCm(String id) {
    final o = _pngOrig[id];
    return o == null ? null : ui.Size(o.width / pxPerCmAt96Dpi, o.height / pxPerCmAt96Dpi);
  }

  ui.Image? pngWhite(String id) => _pngWhite[id];
  double pngWhitePadCm(String id) => _pngWhitePad[id] ?? 0;

  /// زمینهٔ سفید PNG: سایهٔ (silhouette) نقش به‌اندازهٔ [offsetCm] بیرون می‌آید و درون آن (حفره‌ها) یکدست پر می‌شود.
  /// true = تازه ساخته شد.
  Future<bool> buildPngWhite(String id, {double offsetCm = 0.4}) async {
    if (_pngWhite.containsKey(id) || _pngWhiteBusy.contains(id)) return false;
    final img = _png[id];
    final cm = pngCm(id);
    if (img == null || cm == null || cm.width <= 0) return false;
    _pngWhiteBusy.add(id);
    try {
      final k = math.min(1.0, 700 / math.max(img.width, img.height));
      final ww = math.max(1, (img.width * k).round()), hh = math.max(1, (img.height * k).round());
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawImageRect(img, ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          ui.Rect.fromLTWH(0, 0, ww.toDouble(), hh.toDouble()), ui.Paint()..filterQuality = ui.FilterQuality.medium);
      final small = await rec.endRecording().toImage(ww, hh);
      final data = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
      small.dispose();
      if (data == null) return false;
      final px = data.buffer.asUint8List();
      final pxPerCm = ww / cm.width;
      final r = offsetCm * pxPerCm;
      final pad = r.ceil() + 2;
      final w = ww + 2 * pad, h = hh + 2 * pad;
      const inf = 1e9;
      final dist = Float32List(w * h)..fillRange(0, w * h, inf);
      for (var y = 0; y < hh; y++) {
        for (var x = 0; x < ww; x++) {
          if (px[(y * ww + x) * 4 + 3] > 24) dist[(y + pad) * w + x + pad] = 0;
        }
      }
      // فاصلهٔ تقریبی تا نزدیک‌ترین پیکسل نقش (chamfer)
      const d1 = 1.0, d2 = 1.4142;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final i = y * w + x;
          var v = dist[i];
          if (x > 0) v = math.min(v, dist[i - 1] + d1);
          if (y > 0) {
            v = math.min(v, dist[i - w] + d1);
            if (x > 0) v = math.min(v, dist[i - w - 1] + d2);
            if (x < w - 1) v = math.min(v, dist[i - w + 1] + d2);
          }
          dist[i] = v;
        }
      }
      for (var y = h - 1; y >= 0; y--) {
        for (var x = w - 1; x >= 0; x--) {
          final i = y * w + x;
          var v = dist[i];
          if (x < w - 1) v = math.min(v, dist[i + 1] + d1);
          if (y < h - 1) {
            v = math.min(v, dist[i + w] + d1);
            if (x < w - 1) v = math.min(v, dist[i + w + 1] + d2);
            if (x > 0) v = math.min(v, dist[i + w - 1] + d2);
          }
          dist[i] = v;
        }
      }
      // حفره‌های داخل کادر هم پر شوند: هر ناحیهٔ بیرون‌ازکادر که به لبهٔ تصویر نمی‌رسد درون حساب می‌شود
      final outside = Uint8List(w * h);
      final queue = Int32List(w * h);
      var qh = 0, qt = 0;
      void push(int x, int y) {
        final i = y * w + x;
        if (outside[i] == 1 || dist[i] <= r) return;
        outside[i] = 1;
        queue[qt++] = i;
      }

      for (var x = 0; x < w; x++) {
        push(x, 0);
        push(x, h - 1);
      }
      for (var y = 0; y < h; y++) {
        push(0, y);
        push(w - 1, y);
      }
      while (qh < qt) {
        final i = queue[qh++];
        final x = i % w, y = i ~/ w;
        if (x > 0) push(x - 1, y);
        if (x < w - 1) push(x + 1, y);
        if (y > 0) push(x, y - 1);
        if (y < h - 1) push(x, y + 1);
      }
      final out = Uint8List(w * h * 4);
      for (var i = 0; i < w * h; i++) {
        if (outside[i] == 0) {
          out[i * 4] = 255;
          out[i * 4 + 1] = 255;
          out[i * 4 + 2] = 255;
          out[i * 4 + 3] = 255;
        }
      }
      final c = Completer<ui.Image>();
      ui.decodeImageFromPixels(out, w, h, ui.PixelFormat.rgba8888, c.complete);
      _pngWhite[id] = await c.future;
      _pngWhitePad[id] = pad / pxPerCm;
      return true;
    } catch (_) {
      return false;
    } finally {
      _pngWhiteBusy.remove(id);
    }
  }

  ui.Size? pngSize(String id) {
    final i = _png[id];
    return i == null ? null : ui.Size(i.width.toDouble(), i.height.toDouble());
  }

  /// رمزگشایی PNG از بایت‌ها (بلندترین ضلع حداکثر [maxSide])؛ true = تازه بارگذاری شد
  Future<bool> loadPng(String id, Uint8List bytes, {int maxSide = 2400}) async {
    if (_png.containsKey(id)) return false;
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final desc = await ui.ImageDescriptor.encoded(buffer);
      try {
        final w = desc.width, h = desc.height;
        int? tw, th;
        if (w > maxSide || h > maxSide) {
          if (w >= h) {
            tw = maxSide;
          } else {
            th = maxSide;
          }
        }
        final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
        final frame = await codec.getNextFrame();
        _png[id] = frame.image;
        _pngOrig[id] = ui.Size(w.toDouble(), h.toDouble());
        return true;
      } finally {
        desc.dispose();
        buffer.dispose();
      }
    } catch (_) {
      return false;
    }
  }

  void dropPng(String id) {
    _png.remove(id)?.dispose();
    _pngOrig.remove(id);
    _pngWhite.remove(id)?.dispose();
    _pngWhitePad.remove(id);
  }

  /// رمزگشایی با کوچک‌سازی هنگام خواندن (بدون ساخت نسخهٔ کامل در حافظه)
  Future<(ui.Image, ui.Size)?> _decode(String path, {int? maxSide}) async {
    final bytes = await File(path).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final desc = await ui.ImageDescriptor.encoded(buffer);
    try {
      final w = desc.width, h = desc.height;
      final orig = ui.Size(w.toDouble(), h.toDouble());
      int? tw, th;
      if (maxSide != null && (w > maxSide || h > maxSide)) {
        if (w >= h) {
          tw = maxSide;
        } else {
          th = maxSide;
        }
      }
      final codec = await desc.instantiateCodec(targetWidth: tw, targetHeight: th);
      final frame = await codec.getNextFrame();
      return (frame.image, orig);
    } finally {
      desc.dispose();
      buffer.dispose();
    }
  }

  /// آماده‌سازی نسخهٔ کامل تصاویر برای خروجی چاپ (اندازهٔ واقعی)
  Future<void> beginPrint(Iterable<(AssetKind, String)> refs, {void Function(double fraction)? onProgress}) async {
    final list = refs.toList();
    await preload(list);
    onProgress?.call(0.1);
    for (var i = 0; i < list.length; i++) {
      final r = list[i];
      if (r.$2.trim().isEmpty) continue;
      final path = pathFor(r.$1, r.$2);
      if (path == null || _full.containsKey(path)) continue;
      final img = await _decode(path);
      if (img != null) _full[path] = img.$1;
      onProgress?.call(0.1 + 0.9 * (i + 1) / list.length);
    }
    onProgress?.call(1);
    printMode = true;
  }

  void endPrint() {
    printMode = false;
    for (final i in _full.values) {
      i.dispose();
    }
    _full.clear();
  }

  /// بارگذاری همهٔ کدهای لازم؛ فقط وقتی تصویر تازه‌ای واقعاً بارگذاری شد true برمی‌گرداند
  Future<bool> preload(Iterable<(AssetKind, String)> refs) async {
    final todo = <Future<ui.Image?>>[];
    for (final r in refs) {
      if (r.$2.trim().isEmpty) continue;
      final path = pathFor(r.$1, r.$2);
      if (path == null || _images.containsKey(path)) continue;
      todo.add(image(r.$1, r.$2));
    }
    if (todo.isEmpty) return false;
    final got = await Future.wait(todo);
    return got.any((e) => e != null);
  }
}
